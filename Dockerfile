# syntax=docker/dockerfile:1
# Imagem de produção da TaskFlow API (multi-stage, sem ferramentas de build no final)

# Estágio 1: instala só as dependências de produção
FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

# Estágio 2: imagem final enxuta
FROM node:22-alpine AS runtime
ARG APP_VERSION=dev
ARG GIT_SHA=local
LABEL org.opencontainers.image.title="taskflow-api" \
      org.opencontainers.image.description="API REST de tarefas - DevOps na Prática (PUCRS)" \
      org.opencontainers.image.source="https://github.com/Pedrolucasnunes/Devops-na-pratica" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${GIT_SHA}"

ENV NODE_ENV=production \
    PORT=3000 \
    APP_VERSION=${APP_VERSION}

WORKDIR /app
# Remove o npm da imagem final: a aplicação não precisa dele e ele traz CVEs
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
COPY --from=deps --chown=node:node /app/node_modules ./node_modules
COPY --chown=node:node package.json ./
COPY --chown=node:node src ./src

# Roda como usuário sem privilégios
USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1
CMD ["node", "src/server.js"]
