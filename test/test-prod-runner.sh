#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
INFRA_DIR="${INFRA_DIR:-$PROJECT_DIR/infrastructure}"
RESULT_DIR="$SCRIPT_DIR/results/prod_$(date +%Y%m%d_%H%M%S)"

RUNS="${RUNS:-5}"
K6_BIN="${K6_BIN:-k6}"

APP_SERVER_IP="${APP_SERVER_IP:-}"
AGENT_PUBLIC_IPS="${AGENT_PUBLIC_IPS:-}"
APP_SERVER_SSH_USER="${APP_SERVER_SSH_USER:-root}"
AGENT_SSH_USER="${AGENT_SSH_USER:-root}"
SSH_KEY_PATH="${SSH_KEY_PATH:-}"

MANAGER_BASE_URL="${MANAGER_BASE_URL:-}"
MANAGER_ENDPOINT_FOR_AGENT="${MANAGER_ENDPOINT_FOR_AGENT:-}"

MANAGER_USER="${MANAGER_USER:-}"
MANAGER_PASS="${MANAGER_PASS:-}"

EVENTS_PER_SEC_BASELINE="${EVENTS_PER_SEC_BASELINE:-10}"
EVENTS_PER_SEC_MEDIUM="${EVENTS_PER_SEC_MEDIUM:-50}"
EVENTS_PER_SEC_HIGH="${EVENTS_PER_SEC_HIGH:-200}"
EVENTS_PER_SEC_STRESS="${EVENTS_PER_SEC_STRESS:-500}"

DURATION_BASELINE="${DURATION_BASELINE:-60s}"
DURATION_MEDIUM="${DURATION_MEDIUM:-60s}"
DURATION_HIGH="${DURATION_HIGH:-60s}"
DURATION_STRESS="${DURATION_STRESS:-30s}"

COOLDOWN_SECS="${COOLDOWN_SECS:-15}"

red()    { echo -e "\033[31m$*\033[0m"; }
green()  { echo -e "\033[32m$*\033[0m"; }
yellow() { echo -e "\033[33m$*\033[0m"; }
cyan()   { echo -e "\033[36m$*\033[0m"; }

step() { echo -e "\n$(cyan "==>") $*" >&2; }
ok()   { echo "    $(green "[OK]") $*" >&2; }
warn() { echo "    $(yellow "[WARN]") $*" >&2; }
fail() { echo "    $(red "[ERR]") $*" >&2; exit 1; }

cooldown() {
  local secs="${1:-$COOLDOWN_SECS}"
  step "Cooldown: waiting ${secs}s for resources to stabilize"
  for i in $(seq "$secs" -1 1); do
    printf "    %ds remaining...\r" "$i" >&2
    sleep 1
  done
  echo "    $(green "[OK]") Cooldown done" >&2
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "Command not found: $1"
}

ssh_opts() {
  if [[ -n "$SSH_KEY_PATH" ]]; then
    printf -- "-i %q -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10" "$SSH_KEY_PATH"
  else
    printf -- "-o StrictHostKeyChecking=accept-new -o ConnectTimeout=10"
  fi
}

ssh_run() {
  local host="$1"
  shift
  # shellcheck disable=SC2086
  ssh $(ssh_opts) "$host" "$@"
}

discover_from_terraform_output() {
  local json=""
  if command -v tofu >/dev/null 2>&1; then
    json=$(tofu output -json 2>/dev/null || true)
  fi
  if [[ -z "$json" ]] && command -v terraform >/dev/null 2>&1; then
    json=$(terraform output -json 2>/dev/null || true)
  fi
  if [[ -n "$json" ]]; then
    if [[ -z "$APP_SERVER_IP" ]]; then
      APP_SERVER_IP=$(printf '%s' "$json" | jq -r '.app_server_public_ip.value // empty')
    fi
    if [[ -z "$AGENT_PUBLIC_IPS" ]]; then
      AGENT_PUBLIC_IPS=$(printf '%s' "$json" | jq -r '(.agent_public_ips.value // []) | join(",")')
    fi
  fi
}

discover_from_output_file() {
  local file="$INFRA_DIR/output.infra"
  [[ -f "$file" ]] || return 0

  if [[ -z "$APP_SERVER_IP" ]]; then
    APP_SERVER_IP=$(awk -F'"' '/app_server_public_ip/ {print $2}' "$file" | head -n1)
  fi

  if [[ -z "$AGENT_PUBLIC_IPS" ]]; then
    AGENT_PUBLIC_IPS=$(awk -F'"' '/agent_public_ips/{flag=1;next}/]/{flag=0}flag{if($2!="")print $2}' "$file" | paste -sd, -)
  fi
}

discover_ips() {
  step "Resolving app/agent IPs (flexible, auto-discovery)"

  if [[ -d "$INFRA_DIR" ]]; then
    pushd "$INFRA_DIR" >/dev/null
    discover_from_terraform_output
    popd >/dev/null
    discover_from_output_file
  fi

  [[ -n "$APP_SERVER_IP" ]] || fail "APP_SERVER_IP not set and could not be discovered from Terraform outputs"

  if [[ -z "$MANAGER_BASE_URL" ]]; then
    MANAGER_BASE_URL="http://$APP_SERVER_IP:8089"
  fi
  if [[ -z "$MANAGER_ENDPOINT_FOR_AGENT" ]]; then
    MANAGER_ENDPOINT_FOR_AGENT="$MANAGER_BASE_URL"
  fi

  ok "App server IP: $APP_SERVER_IP"
  if [[ -n "$AGENT_PUBLIC_IPS" && "$AGENT_PUBLIC_IPS" != "none" ]]; then
    ok "Agent IPs: $AGENT_PUBLIC_IPS"
  else
    warn "No agent IPs detected (still fine for API-side load test)"
  fi
  ok "Manager base URL: $MANAGER_BASE_URL"
}

check_prereqs() {
  step "Checking local prerequisites"
  require_cmd curl
  require_cmd jq
  require_cmd "$K6_BIN"
  require_cmd ssh
  require_cmd scp
  ok "Local prerequisites ready"
}

check_remote_health() {
  step "Checking remote connectivity and manager health"
  local app_host="$APP_SERVER_SSH_USER@$APP_SERVER_IP"
  ssh_run "$app_host" "echo remote-ok" >/dev/null || fail "SSH to app server failed: $app_host"

  curl -fsS "$MANAGER_BASE_URL/api/health" >/dev/null || fail "Manager health check failed at $MANAGER_BASE_URL/api/health"
  ok "Manager healthy"
}

login() {
  [[ -n "$MANAGER_USER" ]] || fail "Set MANAGER_USER"
  [[ -n "$MANAGER_PASS" ]] || fail "Set MANAGER_PASS"

  step "Logging in to manager API"
  local resp
  resp=$(curl -sS -X POST "$MANAGER_BASE_URL/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"$MANAGER_USER\",\"password\":\"$MANAGER_PASS\"}")

  local jwt
  jwt=$(printf '%s' "$resp" | jq -r '.data.access_token // empty')
  [[ -n "$jwt" ]] || fail "Login failed. Response: $resp"
  printf '%s' "$jwt"
}

create_enrollment_token() {
  local jwt="$1"
  local resp
  resp=$(curl -sS -X POST "$MANAGER_BASE_URL/api/v1/admin/enrollment-tokens" \
    -H "Authorization: Bearer $jwt" \
    -H "Content-Type: application/json")

  local token
  token=$(printf '%s' "$resp" | jq -r '.enrollment_token // empty')
  [[ -n "$token" ]] || fail "Failed creating enrollment token: $resp"
  printf '%s' "$token"
}

register_test_agent() {
  local enroll_token="$1"
  local name="$2"
  local host="$3"

  local resp
  resp=$(curl -sS -X POST "$MANAGER_BASE_URL/api/v1/agents/register" \
    -H "X-Enrollment-Token: $enroll_token" \
    -H "Content-Type: application/json" \
    -d "{\"name\":\"$name\",\"hostname\":\"$host\",\"ip\":\"127.0.0.1\",\"os\":\"linux\",\"version\":\"prod-test\"}")

  local id secret
  id=$(printf '%s' "$resp" | jq -r '.agent_id // empty')
  secret=$(printf '%s' "$resp" | jq -r '.agent_secret // empty')
  [[ -n "$id" && -n "$secret" ]] || fail "Register test agent failed: $resp"

  printf '%s %s' "$id" "$secret"
}

collect_remote_metrics() {
  local tag="$1"
  local app_host="$APP_SERVER_SSH_USER@$APP_SERVER_IP"

  ssh_run "$app_host" "docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}'" > "$RESULT_DIR/remote_docker_${tag}.txt" || true
  ssh_run "$app_host" "docker ps --format '{{.Names}}'" > "$RESULT_DIR/remote_containers_${tag}.txt" || true
  ssh_run "$app_host" "free -m" > "$RESULT_DIR/remote_mem_${tag}.txt" || true
  ssh_run "$app_host" "df -h /" > "$RESULT_DIR/remote_disk_${tag}.txt" || true

  if [[ -n "$AGENT_PUBLIC_IPS" && "$AGENT_PUBLIC_IPS" != "none" ]]; then
    IFS=',' read -r -a agent_ips <<< "$AGENT_PUBLIC_IPS"
    for ip in "${agent_ips[@]}"; do
      [[ -n "$ip" ]] || continue
      local host="$AGENT_SSH_USER@$ip"
      ssh_run "$host" "ps -o pid,%cpu,%mem,comm -C xemarify-agent --no-headers || true" > "$RESULT_DIR/agent_proc_${ip//./_}_${tag}.txt" || true
      ssh_run "$host" "systemctl is-active xemarify-agent || true" > "$RESULT_DIR/agent_status_${ip//./_}_${tag}.txt" || true
    done
  fi
}

run_k6() {
  local scenario="$1"
  local run="$2"
  local agent_id="$3"
  local agent_secret="$4"
  local jwt="$5"
  local eps="$6"
  local duration="$7"

  local tag="${scenario}_run${run}"

  AGENT_ID="$agent_id" \
  AGENT_SECRET="$agent_secret" \
  JWT_TOKEN="$jwt" \
  BASE_URL="$MANAGER_BASE_URL" \
  EVENTS_PER_SEC="$eps" \
  DURATION="$duration" \
  SCENARIO="$scenario" \
    "$K6_BIN" run --quiet --out json="$RESULT_DIR/k6_${tag}.json" "$SCRIPT_DIR/k6-load-test.js" \
    > "$RESULT_DIR/k6_${tag}.log"

  ok "K6 done: $tag"
}

main() {
  mkdir -p "$RESULT_DIR"
  check_prereqs
  discover_ips
  check_remote_health

  local jwt
  jwt=$(login)
  ok "JWT acquired"

  local enroll_token
  enroll_token=$(create_enrollment_token "$jwt")
  ok "Enrollment token created"

  local agent_id agent_secret
  read -r agent_id agent_secret <<< "$(register_test_agent "$enroll_token" "prod-load-agent" "prod-load-host")"
  ok "Synthetic load agent registered: $agent_id"

  collect_remote_metrics "before"

  for i in $(seq 1 "$RUNS"); do
    run_k6 baseline "$i" "$agent_id" "$agent_secret" "$jwt" "$EVENTS_PER_SEC_BASELINE" "$DURATION_BASELINE"
  done
  collect_remote_metrics "after_baseline"
  cooldown

  for i in $(seq 1 "$RUNS"); do
    run_k6 medium "$i" "$agent_id" "$agent_secret" "$jwt" "$EVENTS_PER_SEC_MEDIUM" "$DURATION_MEDIUM"
  done
  collect_remote_metrics "after_medium"
  cooldown

  for i in $(seq 1 "$RUNS"); do
    run_k6 high "$i" "$agent_id" "$agent_secret" "$jwt" "$EVENTS_PER_SEC_HIGH" "$DURATION_HIGH"
  done
  collect_remote_metrics "after_high"
  cooldown

  for i in $(seq 1 "$RUNS"); do
    run_k6 stress "$i" "$agent_id" "$agent_secret" "$jwt" "$EVENTS_PER_SEC_STRESS" "$DURATION_STRESS"
  done
  collect_remote_metrics "after_stress"

  {
    echo "scenario,run,events_per_sec"
    for s in baseline medium high stress; do
      for i in $(seq 1 "$RUNS"); do
        var_name="EVENTS_PER_SEC_$(echo "$s" | tr '[:lower:]' '[:upper:]')"
        echo "$s,$i,${!var_name}"
      done
    done
  } > "$RESULT_DIR/summary.csv"

  echo
  ok "Production performance run complete"
  echo "Results: $RESULT_DIR"
}

main "$@"
