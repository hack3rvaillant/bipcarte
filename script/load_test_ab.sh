#!/usr/bin/env bash
# Test de charge léger (ApacheBench) — repli quand k6 n'est pas installé.
# Cible les pages lues du parcours client (carte, suivi, santé) et vérifie
# qu'aucune requête n'échoue et que le temps moyen reste sous le seuil.
#
# Usage :
#   BASE_URL=https://staging.bipcarte.fr SLUG=bipcarte TABLE_TOKEN=... \
#   [BASIC_AUTH_USER=staging BASIC_AUTH_PASSWORD=...] [REQUESTS=200] [CONCURRENCY=10] \
#   script/load_test_ab.sh
#
# Le scénario de création de commande (POST, idempotence, rate-limit 1/5 s/table)
# est couvert par script/load_test_k6.js lorsque F06 est en ligne.

set -euo pipefail

BASE_URL="${BASE_URL:-https://staging.bipcarte.fr}"
BASE_URL="${BASE_URL%/}"
SLUG="${SLUG:-bipcarte}"
TABLE_TOKEN="${TABLE_TOKEN:-table-1-demo}"
ORDER_ID="${ORDER_ID:-1}"
REQUESTS="${REQUESTS:-200}"
CONCURRENCY="${CONCURRENCY:-10}"
MAX_AVG_MS="${MAX_AVG_MS:-500}"

if ! command -v ab >/dev/null 2>&1; then
  echo "ab (ApacheBench) introuvable : installer apache2-utils ou lancer script/load_test_k6.js avec k6." >&2
  exit 1
fi

AB_AUTH=()
if [[ -n "${BASIC_AUTH_USER:-}" ]]; then
  AB_AUTH=(-A "${BASIC_AUTH_USER}:${BASIC_AUTH_PASSWORD:-}")
fi

failures=0

run_ab() {
  local label="$1" url="$2" output avg failed

  # bash 3.2 (macOS) + set -u : développer un tableau vide est une erreur,
  # d'où la garde `${arr[@]+...}`.
  output="$(ab -q ${AB_AUTH[@]+"${AB_AUTH[@]}"} -n "$REQUESTS" -c "$CONCURRENCY" "$url" 2>&1)"
  avg="$(echo "$output" | awk '/^Time per request/ {print $4; exit}')"
  failed="$(echo "$output" | awk '/^Failed requests/ {print $3; exit}')"

  if [[ -z "$avg" || -z "$failed" ]]; then
    echo "ÉCHEC ${label} : réponse inattendue d'ab (${url})" >&2
    echo "$output" >&2
    failures=$((failures + 1))
    return
  fi

  local avg_int failed_int
  avg_int="${avg%%.*}"
  failed_int="${failed%%.*}"

  if [[ "$failed_int" -ne 0 ]]; then
    echo "ÉCHEC ${label} : ${failed_int} requêtes en erreur sur ${REQUESTS}" >&2
    failures=$((failures + 1))
  elif [[ "$avg_int" -ge "$MAX_AVG_MS" ]]; then
    echo "ÉCHEC ${label} : temps moyen ${avg} ms >= ${MAX_AVG_MS} ms" >&2
    failures=$((failures + 1))
  else
    echo "OK ${label} : ${REQUESTS} requêtes, ${CONCURRENCY} en parallèle, ${failed_int} échec, moyenne ${avg} ms"
  fi
}

run_ab "sante /up" "${BASE_URL}/up"
run_ab "carte client" "${BASE_URL}/r/${SLUG}/t/${TABLE_TOKEN}"
run_ab "suivi client" "${BASE_URL}/r/${SLUG}/o/${ORDER_ID}"

if [[ "$failures" -ne 0 ]]; then
  echo "Test de charge en échec (${failures} contrôle(s))." >&2
  exit 1
fi

echo "Test de charge OK (seuil moyen < ${MAX_AVG_MS} ms, 0 échec)."
