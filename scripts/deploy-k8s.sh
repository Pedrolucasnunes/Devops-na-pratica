#!/usr/bin/env bash
# Deploy da TaskFlow API no Kubernetes com rollback automático.
# Uso: ./scripts/deploy-k8s.sh <staging|production> <imagem:tag> [versao]
# Exemplo: ./scripts/deploy-k8s.sh staging ghcr.io/pedrolucasnunes/taskflow-api:sha-abc1234 2.0.0
set -euo pipefail

ENVIRONMENT="${1:?informe o ambiente: staging ou production}"
IMAGE="${2:?informe a imagem, ex.: ghcr.io/pedrolucasnunes/taskflow-api:sha-abc1234}"
VERSION="${3:-}"
NAMESPACE="taskflow-${ENVIRONMENT}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OVERLAY="${SCRIPT_DIR}/../k8s/overlays/${ENVIRONMENT}"

[ -d "${OVERLAY}" ] || { echo "Ambiente inválido: ${ENVIRONMENT}" >&2; exit 1; }

echo "==> Deploy de ${IMAGE} em ${NAMESPACE}"

# 1. Renderiza os manifestos do ambiente (kustomize), troca imagem e versão
#    e aplica tudo de uma vez: namespace, configmap, deployment, service, hpa e pdb
kubectl kustomize "${OVERLAY}" \
  | sed -e "s#image: ghcr.io/pedrolucasnunes/taskflow-api:latest#image: ${IMAGE}#" \
        -e "s#value: \"\{0,1\}0\.0\.0-dev\"\{0,1\}#value: \"${VERSION:-0.0.0-dev}\"#" \
  | kubectl apply -f -

# 2. Registra o motivo da mudança no histórico de rollout (usado no rollback)
kubectl -n "${NAMESPACE}" annotate deployment/taskflow-api \
  kubernetes.io/change-cause="deploy ${IMAGE} versao ${VERSION:-n/a}" --overwrite

# 3. Espera o rolling update terminar; se falhar, volta para a versão anterior
if ! kubectl -n "${NAMESPACE}" rollout status deployment/taskflow-api --timeout=180s; then
  echo "ERRO: rollout falhou, executando rollback" >&2
  kubectl -n "${NAMESPACE}" describe deployment/taskflow-api | tail -20 >&2 || true
  kubectl -n "${NAMESPACE}" rollout undo deployment/taskflow-api
  kubectl -n "${NAMESPACE}" rollout status deployment/taskflow-api --timeout=120s || true
  exit 1
fi

# 4. Smoke test pelo Service (port-forward temporário)
kubectl -n "${NAMESPACE}" port-forward svc/taskflow-api 8080:80 >/tmp/port-forward.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} 2>/dev/null || true' EXIT
sleep 3

if ! "${SCRIPT_DIR}/smoke-test.sh" http://localhost:8080 "${VERSION}"; then
  echo "ERRO: smoke test falhou, executando rollback" >&2
  kubectl -n "${NAMESPACE}" rollout undo deployment/taskflow-api
  exit 1
fi

kubectl -n "${NAMESPACE}" get deploy,pods,svc -o wide
echo "==> Deploy concluído em ${NAMESPACE}"
