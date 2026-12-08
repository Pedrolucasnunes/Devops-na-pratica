#!/bin/bash
# Bootstrap da instância: instala Docker e sobe a API a partir da imagem
# publicada pelo pipeline de CD no GitHub Container Registry (tag stable =
# última versão aprovada em produção).
set -euxo pipefail

dnf update -y
dnf install -y docker
systemctl enable --now docker

docker run -d --restart unless-stopped --name taskflow-api \
  --read-only --security-opt no-new-privileges:true \
  -p 80:${app_port} -e PORT=${app_port} -e APP_ENV=production \
  ghcr.io/pedrolucasnunes/taskflow-api:stable
