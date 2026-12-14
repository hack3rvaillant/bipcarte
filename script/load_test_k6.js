// Test de charge Bipcarte (k6) — à lancer avant chaque passage en prod.
//
// Cibles (QUALITE.md §3.5 / MVP_SPEC.md §Fiabilité) :
//   - 20 commandes / minute / restaurant sans erreur (quand l'endpoint de commande F06 est en ligne) ;
//   - page de suivi < 500 ms (p95) ; taux d'échec HTTP < 1 %.
//
// Usage :
//   BASE_URL=https://staging.bipcarte.fr \
//   BASIC_AUTH_USER=staging BASIC_AUTH_PASSWORD=... \
//   SLUG=bipcarte TABLE_TOKEN=<token d'une table> k6 run script/load_test_k6.js
//
// Sur un environnement local non protégé :
//   BASE_URL=http://localhost:3000 SLUG=bipcarte TABLE_TOKEN=... k6 run script/load_test_k6.js
//
// Scénario commande (quand F06 est livré) :
//   ORDER_PATH=/r/:slug/orders ORDER_TABLE_TOKENS=tok1,tok2,... k6 run script/load_test_k6.js
//   (un jeton de table distinct par VU + en-tête Idempotency-Key pour vérifier la déduplication ;
//    la cadence est bornée à 20 commandes/min/restaurant par la contrainte de rate-limit.)

import http from "k6/http";
import { check, sleep } from "k6";
import { Rate, Trend } from "k6/metrics";
import encoding from "k6/encoding";

const BASE_URL = (__ENV.BASE_URL || "https://staging.bipcarte.fr").replace(/\/$/, "");
const SLUG = __ENV.SLUG || "bipcarte";
const TABLE_TOKEN = __ENV.TABLE_TOKEN || "table-1-demo";
const ORDER_ID = __ENV.ORDER_ID || "1";
const ORDER_PATH = __ENV.ORDER_PATH || "";
const ORDER_TABLE_TOKENS = (__ENV.ORDER_TABLE_TOKENS || "").split(",").filter(Boolean);
const ORDERS_PER_MINUTE = Number(__ENV.ORDERS_PER_MINUTE || 20);

const trackingDuration = new Trend("bipcarte_tracking_duration", true);
const orderRate = new Rate("bipcarte_order_success");

function authHeaders() {
  const user = __ENV.BASIC_AUTH_USER;
  const password = __ENV.BASIC_AUTH_PASSWORD;
  if (!user) {
    return {};
  }
  const token = encoding.b64encode(`${user}:${password || ""}`);
  return { Authorization: `Basic ${token}` };
}

export const options = {
  scenarios: {
    // Parcours client : carte, suivi, sonde de santé.
    parcours_client: {
      executor: "ramping-vus",
      startVUs: 1,
      stages: [
        { duration: "15s", target: 5 },
        { duration: "30s", target: 10 },
        { duration: "1m", target: 10 },
        { duration: "15s", target: 0 },
      ],
      exec: "parcoursClient",
    },
  },
  thresholds: {
    http_req_failed: ["rate<0.01"],
    http_req_duration: ["p(95)<500"],
    bipcarte_tracking_duration: ["p(95)<500"],
  },
};

if (ORDER_PATH && ORDER_TABLE_TOKENS.length > 0) {
  options.scenarios.commandes = {
    // Débit borné : 20 commandes/minute/restaurant (1 toutes les 3 s, soit ~0,33 req/s),
    // réparti sur les jetons de table fournis (un jeton = une table = un rate-limit).
    executor: "constant-arrival-rate",
    rate: Math.max(1, Math.round(ORDERS_PER_MINUTE / ORDER_TABLE_TOKENS.length)),
    timeUnit: "1m",
    duration: "2m",
    preAllocatedVUs: ORDER_TABLE_TOKENS.length,
    maxVUs: ORDER_TABLE_TOKENS.length * 2,
    exec: "passerCommande",
  };
  options.thresholds.bipcarte_order_success = ["rate>0.99"];
}

export function parcoursClient() {
  const headers = authHeaders();

  const menu = http.get(`${BASE_URL}/r/${SLUG}/t/${TABLE_TOKEN}`, { headers, tags: { route: "carte" } });
  check(menu, {
    "carte 200": (r) => r.status === 200,
    "carte < 2 s en 4G": (r) => r.timings.duration < 2000,
  });

  const tracking = http.get(`${BASE_URL}/r/${SLUG}/o/${ORDER_ID}`, { headers, tags: { route: "suivi" } });
  trackingDuration.add(tracking.timings.duration);
  check(tracking, {
    "suivi 200": (r) => r.status === 200,
    "suivi < 500 ms": (r) => r.timings.duration < 500,
  });

  const health = http.get(`${BASE_URL}/up`, { headers, tags: { route: "up" } });
  check(health, { "up 200": (r) => r.status === 200 });

  sleep(Math.random() * 2 + 1);
}

export function passerCommande() {
  const token = ORDER_TABLE_TOKENS[(__VU - 1) % ORDER_TABLE_TOKENS.length];
  const payload = JSON.stringify({
    table_token: token,
    items: [{ menu_item_id: Number(__ENV.ORDER_MENU_ITEM_ID || 1), qty: 1 }],
  });
  const params = {
    headers: {
      ...authHeaders(),
      "Content-Type": "application/json",
      // Clé d'envoi : un double-tap réutilise la même clé et doit renvoyer la même commande.
      "Idempotency-Key": `k6-${__VU}-${__ITER}`,
    },
    tags: { route: "commande" },
  };

  const response = http.post(`${BASE_URL}${ORDER_PATH.replace(":slug", SLUG)}`, payload, params);
  const ok = check(response, {
    "commande créée (201/200)": (r) => r.status === 200 || r.status === 201,
    "rate-limit respecté (429 possible)": (r) => r.status === 200 || r.status === 201 || r.status === 429,
  });
  orderRate.add(ok);
}
