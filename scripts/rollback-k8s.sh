#!/usr/bin/env bash
# Volta o deployment para a revisão anterior (ou para uma revisão específica).
# Uso: ./scripts/rollback-k8s.sh <staging|production> [revisao]
set -euo pipefail

NAMESPACE="taskflow-${1:?informe o ambiente: staging ou production}"
REVISION="${2:-}"

echo "==> Histórico de versões em ${NAMESPACE}"
kubectl -n "${NAMESPACE}" rollout history deployment/taskflow-api

if [ -n "${REVISION}" ]; then
  kubectl -n "${NAMESPACE}" rollout undo deployment/taskflow-api --to-revision="${REVISION}"
else
  kubectl -n "${NAMESPACE}" rollout undo deployment/taskflow-api
fi
kubectl -n "${NAMESPACE}" rollout status deployment/taskflow-api --timeout=120s
echo "==> Rollback concluído"
