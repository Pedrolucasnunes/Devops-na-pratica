# TaskFlow API: DevOps na Prática (PUCRS)

![CI](https://github.com/Pedrolucasnunes/Devops-na-pratica/actions/workflows/ci.yml/badge.svg)
![CD](https://github.com/Pedrolucasnunes/Devops-na-pratica/actions/workflows/cd.yml/badge.svg)

Projeto da disciplina **DevOps na Prática**.
Autor: **Pedro Lucas Fonseca Nunes**

A TaskFlow é uma API REST de gerenciamento de tarefas (Node.js + Express), usada como
base para aplicar Integração Contínua, Entrega Contínua, Infraestrutura como Código,
containers, orquestração, monitoramento e segurança.

| Fase | Conteúdo |
|------|----------|
| 1. Configuração e Automação Inicial | API, testes, pipeline de CI (GitHub Actions) e Terraform (AWS) |
| 2. Entrega Contínua, Monitoramento e Segurança | Pipeline de CD, Docker, Kubernetes, scripts de deploy, logs, métricas, Prometheus/Grafana e scans de segurança |

## Estrutura

```
.
├── .github/
│   ├── workflows/ci.yml        # CI: lint, segurança, testes, build, validação k8s e Terraform
│   ├── workflows/cd.yml        # CD: publica imagem, deploy em staging e produção
│   └── dependabot.yml          # atualização automática de dependências
├── src/                        # código da API (logs JSON, métricas, helmet)
├── tests/                      # 20 testes (Jest + Supertest)
├── Dockerfile                  # imagem multi-stage, usuário sem privilégios
├── docker-compose.yml          # API + Prometheus + Grafana
├── k8s/
│   ├── base/                   # Deployment, Service, ConfigMap, HPA, PDB
│   └── overlays/               # staging e production (kustomize)
├── scripts/                    # deploy-k8s, rollback-k8s, deploy-compose, smoke-test
├── monitoring/                 # Prometheus, regras de alerta e dashboard do Grafana
└── infra/terraform/            # infraestrutura AWS como código
```

## Rodando localmente

```bash
npm install
npm start              # http://localhost:3000/health
npm run lint
npm test
npm run test:coverage  # exige cobertura mínima de 80%
npm run audit          # falha com vulnerabilidade alta ou crítica
```

### Endpoints

| Método | Rota          | Descrição                                      |
|--------|---------------|------------------------------------------------|
| GET    | /health       | Health check (status, versão e ambiente)       |
| GET    | /metrics      | Métricas no formato Prometheus                 |
| GET    | /tasks        | Lista tarefas (filtro opcional `?status=`)     |
| GET    | /tasks/:id    | Busca uma tarefa                               |
| POST   | /tasks        | Cria tarefa (`title`, `description`, `status`) |
| PUT    | /tasks/:id    | Atualiza tarefa                                |
| DELETE | /tasks/:id    | Remove tarefa                                  |

Status válidos: `pendente`, `em_andamento`, `concluida`.

## Containers

```bash
# Só a API
docker build -t taskflow-api:local .
docker run -p 3000:3000 taskflow-api:local

# Ambiente completo com monitoramento
./scripts/deploy-compose.sh up     # API :3000, Prometheus :9090, Grafana :3001
./scripts/deploy-compose.sh down
```

## Kubernetes

```bash
./scripts/deploy-k8s.sh staging ghcr.io/pedrolucasnunes/taskflow-api:edge 2.0.0
./scripts/rollback-k8s.sh staging
```

O `deploy-k8s.sh` aplica os manifestos do ambiente, faz rolling update sem indisponibilidade,
roda o smoke test e volta para a versão anterior automaticamente se algo falhar.

## Pipelines

**CI** (pull requests e branch `develop`):
Lint, auditoria de dependências, testes em Node 22 e 24 (cobertura mínima de 80%),
build da imagem com smoke test e scan de vulnerabilidades (Grype),
validação dos manifestos Kubernetes (kubeconform) e do Terraform.

**CD** (todo merge na `main`):

1. Roda o CI completo
2. Gera a imagem uma única vez, faz scan de segurança e SBOM, publica no GHCR (`sha-xxxxxxx` e `edge`)
3. Deploy automático em **staging** (cluster Kubernetes) com smoke test e rollback automático
4. Deploy em **produção** após aprovação manual, com a mesma imagem testada em staging
5. Promove a imagem (`stable` e `vX.Y.Z-N`) e cria uma release no GitHub

## Monitoramento e logs

- Logs estruturados em JSON (pino), sem cabeçalhos sensíveis
- Métricas em `/metrics`: requisições por rota e status, latência (histograma), tarefas cadastradas e métricas do Node.js
- Prometheus com alertas: API fora do ar, taxa de erro 5xx acima de 5% e latência p95 acima de 500 ms
- Dashboard pronto no Grafana (provisionado automaticamente)

## Infraestrutura como Código (Terraform / AWS)

Em `infra/terraform`: VPC, subnets, Security Group, EC2 (sobe a imagem `stable` do GHCR),
ECR, IAM e CloudWatch.

```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars   # ajuste seu IP
terraform init && terraform plan && terraform apply
terraform destroy   # para não gerar custos
```
