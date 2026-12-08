'use strict';

const client = require('prom-client');

/**
 * Métricas no formato Prometheus, expostas em GET /metrics.
 * Cada app recebe o próprio registry para não misturar métricas entre testes.
 */
function createMetrics() {
  const register = new client.Registry();
  register.setDefaultLabels({ service: 'taskflow-api' });
  client.collectDefaultMetrics({ register });

  const httpRequests = new client.Counter({
    name: 'http_requests_total',
    help: 'Total de requisições HTTP',
    labelNames: ['method', 'route', 'status'],
    registers: [register],
  });

  const httpDuration = new client.Histogram({
    name: 'http_request_duration_seconds',
    help: 'Duração das requisições HTTP em segundos',
    labelNames: ['method', 'route', 'status'],
    buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2],
    registers: [register],
  });

  const tasksTotal = new client.Gauge({
    name: 'taskflow_tasks',
    help: 'Quantidade atual de tarefas cadastradas',
    registers: [register],
  });

  function middleware(req, res, next) {
    const end = httpDuration.startTimer();
    res.on('finish', () => {
      // Usa o padrão da rota (/tasks/:id) e não a URL real, para não explodir a cardinalidade
      const route = req.route ? req.baseUrl + req.route.path : 'nao_encontrada';
      const labels = { method: req.method, route, status: String(res.statusCode) };
      httpRequests.inc(labels);
      end(labels);
    });
    next();
  }

  return { register, middleware, tasksTotal };
}

module.exports = { createMetrics };
