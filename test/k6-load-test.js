import http from "k6/http";
import { check, sleep } from "k6";
import { Trend, Rate, Counter } from "k6/metrics";
import { uuidv4 } from "https://jslib.k6.io/k6-utils/1.4.0/index.js";

const BASE_URL = __ENV.BASE_URL || "http://localhost:8089";
const AGENT_ID = __ENV.AGENT_ID || "";
const AGENT_SECRET = __ENV.AGENT_SECRET || "";
const JWT_TOKEN = __ENV.JWT_TOKEN || "";
const EVENTS_PER_SEC = parseInt(__ENV.EVENTS_PER_SEC) || 10;
const DURATION = __ENV.DURATION || "60s";
const SCENARIO = __ENV.SCENARIO || "baseline";

const ingestLatency = new Trend("ingest_latency", true);
const listLatency = new Trend("list_latency", true);
const errorRate = new Rate("ingest_errors");
const ingestThroughput = new Counter("ingest_throughput");
const listThroughput = new Counter("list_throughput");

const SEVERITIES = ["INFO", "LOW", "MEDIUM", "HIGH", "CRITICAL"];
const CATEGORIES = ["authentication", "network", "system", "application", "database"];
const EVENT_TYPES = [
  "login_failed",
  "login_success",
  "ssh_invalid_user",
  "sudo_failed",
  "sudo_used",
  "privilege_escalation",
  "port_scan_detected",
  "process_exec_suspicious",
  "service_installed",
  "service_started",
  "user_created",
  "file_integrity_changed",
  "web_401",
  "web_403",
  "web_500",
  "web_login_failed",
  "web_login_success",
  "web_probe_admin_path",
];
const EVENT_TYPE_MESSAGES = {
  login_failed: "Failed password for invalid user root",
  login_success: "Accepted password for user",
  ssh_invalid_user: "Invalid user admin from 10.0.0.1",
  sudo_failed: "sudo: authentication failure; logname=user",
  sudo_used: "sudo: session opened for user root",
  privilege_escalation: "privilege escalation attempt detected",
  port_scan_detected: "possible port scan detected",
  process_exec_suspicious: "suspicious process execution detected",
  service_installed: "apt install nginx completed",
  service_started: "systemd started nginx",
  user_created: "useradd new user created",
  file_integrity_changed: "file integrity violation detected",
  web_401: "GET /admin 401 Unauthorized",
  web_403: "GET /admin 403 Forbidden",
  web_500: "GET /api 500 Server Error",
  web_login_failed: "web login failed for user",
  web_login_success: "web login success for user",
  web_probe_admin_path: "GET /admin.php 404 Not Found",
};
const HOSTNAMES = [
  "web-server-01",
  "web-server-02",
  "db-primary",
  "db-replica",
  "auth-server",
  "api-gateway",
  "monitoring-node",
];

function pick(arr) {
  return arr[Math.floor(Math.random() * arr.length)];
}

function randomIP() {
  return `10.${Math.floor(Math.random() * 256)}.${Math.floor(Math.random() * 256)}.${Math.floor(Math.random() * 256)}`;
}

function generateEvent() {
  const eventType = pick(EVENT_TYPES);
  const messageSeed = EVENT_TYPE_MESSAGES[eventType] || "Test event";
  return {
    event_time: new Date().toISOString(),
    hostname: pick(HOSTNAMES),
    source_ip: randomIP(),
    input_type: "syslog",
    facility: pick(["auth", "daemon", "kern", "mail", "user"]),
    severity: pick(SEVERITIES),
    category: pick(CATEGORIES),
    message: `${messageSeed} at ${new Date().toISOString()}`,
    raw: `${messageSeed} | raw ${Math.random().toString(36).substring(7)}`,
    normalized: {
      event_type: eventType,
      action: pick(["login", "logout", "read", "write", "delete"]),
      user: pick(["root", "admin", "operator", "service"]),
      source: randomIP(),
    },
  };
}

function generateBatch(batchSize) {
  const events = [];
  for (let i = 0; i < batchSize; i++) {
    events.push(generateEvent());
  }
  return events;
}

const BATCH_SIZE = EVENTS_PER_SEC <= 50 ? 10 : EVENTS_PER_SEC <= 200 ? 50 : 100;

export const options = {
  scenarios: {
    ingest_scenario: {
      executor: "constant-arrival-rate",
      rate: Math.ceil(EVENTS_PER_SEC / BATCH_SIZE),
      timeUnit: "1s",
      duration: DURATION,
      preAllocatedVUs: Math.min(50, Math.ceil((EVENTS_PER_SEC / BATCH_SIZE) * 2)),
      maxVUs: 100,
      exec: "ingestEvents",
    },
    list_events_scenario: {
      executor: "constant-arrival-rate",
      rate: 2,
      timeUnit: "1s",
      duration: DURATION,
      preAllocatedVUs: 5,
      maxVUs: 10,
      exec: "listEvents",
      startTime: "5s",
    },
    list_alerts_scenario: {
      executor: "constant-arrival-rate",
      rate: 1,
      timeUnit: "1s",
      duration: DURATION,
      preAllocatedVUs: 3,
      maxVUs: 5,
      exec: "listAlerts",
      startTime: "10s",
    },
    list_agents_scenario: {
      executor: "constant-arrival-rate",
      rate: 1,
      timeUnit: "1s",
      duration: DURATION,
      preAllocatedVUs: 3,
      maxVUs: 5,
      exec: "listAgents",
      startTime: "15s",
    },
  },
  thresholds: {},
};

if (SCENARIO === "stress") {
  options.thresholds = {};
} else {
  options.thresholds = {
    http_req_duration: ["p(95)<5000"],
    ingest_errors: ["rate<0.1"],
  };
}

export function ingestEvents() {
  if (!AGENT_SECRET || !AGENT_ID) {
    throw new Error("AGENT_SECRET and AGENT_ID must be set");
  }

  const batch = generateBatch(BATCH_SIZE);
  const payload = JSON.stringify({
    agent_id: AGENT_ID,
    events: batch,
  });

  const params = {
    headers: {
      "Content-Type": "application/json",
      "X-Agent-Secret": AGENT_SECRET,
    },
    tags: { name: "ingest_events" },
  };

  const start = Date.now();
  const res = http.post(`${BASE_URL}/api/v1/events`, payload, params);
  const duration = Date.now() - start;

  ingestLatency.add(duration);
  ingestThroughput.add(batch.length);

  const ok = check(res, {
    "ingest status 202": (r) => r.status === 202,
    "ingest response has accepted": (r) => {
      try {
        const body = JSON.parse(r.body);
        return typeof body.accepted === "number";
      } catch {
        return false;
      }
    },
  });

  if (!ok) {
    errorRate.add(1);
    console.error(
      `Ingest failed: status=${res.status} body=${(res.body || "").substring(0, 200)}`
    );
  }
}

export function listEvents() {
  if (!JWT_TOKEN) return;

  const params = {
    headers: {
      Authorization: `Bearer ${JWT_TOKEN}`,
    },
    tags: { name: "list_events" },
  };

  const res = http.get(
    `${BASE_URL}/api/v1/events?limit=50&sort_by=received_at&order=desc`,
    params
  );

  listLatency.add(res.timings.duration);
  listThroughput.add(1);

  check(res, {
    "list events status 200": (r) => r.status === 200,
  });
}

export function listAlerts() {
  if (!JWT_TOKEN) return;

  const params = {
    headers: {
      Authorization: `Bearer ${JWT_TOKEN}`,
    },
    tags: { name: "list_alerts" },
  };

  const res = http.get(
    `${BASE_URL}/api/v1/alerts?limit=50&sort_by=created_at&order=desc`,
    params
  );

  listLatency.add(res.timings.duration);
  listThroughput.add(1);

  check(res, {
    "list alerts status 200": (r) => r.status === 200,
  });
}

export function listAgents() {
  if (!JWT_TOKEN) return;

  const params = {
    headers: {
      Authorization: `Bearer ${JWT_TOKEN}`,
    },
    tags: { name: "list_agents" },
  };

  const res = http.get(
    `${BASE_URL}/api/v1/agents?limit=50`,
    params
  );

  listLatency.add(res.timings.duration);
  listThroughput.add(1);

  check(res, {
    "list agents status 200": (r) => r.status === 200,
  });
}
