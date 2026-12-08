#!/usr/bin/env bash
# Testes de fumaça pós-deploy: confirma que a API publicada responde de verdade.
# Uso: ./scripts/smoke-test.sh http://localhost:3000 [versao-esperada]
set -euo pipefail

BASE_URL="${1:-http://localhost:3000}"
EXPECTED_VERSION="${2:-}"

echo "==> Smoke test em ${BASE_URL}"

# 1. Aguarda o /health responder (até 60 s)
for i in $(seq 1 30); do
  if HEALTH=$(curl -fsS "${BASE_URL}/health" 2>/dev/null); then
    echo "    /health OK: ${HEALTH}"
    break
  fi
  if [ "$i" -eq 30 ]; then
    echo "ERRO: /health não respondeu em 60 s" >&2
    exit 1
  fi
  sleep 2
done

# 2. Confere a versão publicada
if [ -n "${EXPECTED_VERSION}" ] && ! grep -q "\"version\":\"${EXPECTED_VERSION}\"" <<<"${HEALTH}"; then
  echo "ERRO: versão esperada ${EXPECTED_VERSION}, recebida: ${HEALTH}" >&2
  exit 1
fi

# 3. Fluxo funcional mínimo: cria, consulta e remove uma tarefa
ID=$(curl -fsS -X POST "${BASE_URL}/tasks" -H 'Content-Type: application/json' \
  -d '{"title":"Smoke test do deploy"}' | sed -E 's/.*"id":([0-9]+).*/\1/')
curl -fsS "${BASE_URL}/tasks/${ID}" >/dev/null
curl -fsS -X DELETE "${BASE_URL}/tasks/${ID}" -o /dev/null
echo "    CRUD OK (tarefa ${ID} criada e removida)"

# 4. Métricas expostas para o Prometheus
curl -fsS "${BASE_URL}/metrics" | grep -q '^http_requests_total' \
  && echo "    /metrics OK"

echo "==> Smoke test aprovado"
