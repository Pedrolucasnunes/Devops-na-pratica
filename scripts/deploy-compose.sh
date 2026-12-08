#!/usr/bin/env bash
# Sobe/derruba o ambiente local completo (API + Prometheus + Grafana) com Docker Compose.
# Uso:
#   ./scripts/deploy-compose.sh up                 # build local e sobe tudo
#   IMAGE=ghcr.io/pedrolucasnunes/taskflow-api:latest ./scripts/deploy-compose.sh up
#   ./scripts/deploy-compose.sh logs | down | status
set -euo pipefail

cd "$(dirname "$0")/.."
ACTION="${1:-up}"

case "${ACTION}" in
  up)
    if [ -n "${IMAGE:-}" ]; then
      docker compose pull api
      docker compose up -d --no-build
    else
      docker compose up -d --build
    fi
    ./scripts/smoke-test.sh http://localhost:3000
    echo
    echo "API:        http://localhost:3000/health"
    echo "Prometheus: http://localhost:9090"
    echo "Grafana:    http://localhost:3001 (dashboard TaskFlow API)"
    ;;
  down)   docker compose down ;;
  logs)   docker compose logs -f api ;;
  status) docker compose ps ;;
  *) echo "Uso: $0 {up|down|logs|status}" >&2; exit 1 ;;
esac
