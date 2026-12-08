'use strict';

const express = require('express');
const helmet = require('helmet');
const pinoHttp = require('pino-http');
const { createTaskStore } = require('./taskStore');
const { createMetrics } = require('./metrics');
const { logger } = require('./logger');
const pkg = require('../package.json');

function createApp(store = createTaskStore()) {
  const app = express();
  const metrics = createMetrics();

  app.disable('x-powered-by');
  app.use(helmet()); // cabeçalhos de segurança (CSP, HSTS, nosniff...)
  app.use(express.json({ limit: '10kb' })); // evita payloads gigantes
  app.use(
    pinoHttp({
      logger,
      autoLogging: { ignore: (req) => req.url === '/health' || req.url === '/metrics' },
      // Loga só o essencial (sem cabeçalhos), para logs enxutos e sem dados sensíveis
      serializers: {
        req: (req) => ({ id: req.id, method: req.method, url: req.url }),
        res: (res) => ({ statusCode: res.statusCode }),
      },
    }),
  );
  app.use(metrics.middleware);

  // Health check usado pelo Kubernetes (probes), Docker e smoke tests
  app.get('/health', (req, res) => {
    res.json({
      status: 'ok',
      version: process.env.APP_VERSION || pkg.version,
      env: process.env.APP_ENV || 'local',
      uptime: process.uptime(),
    });
  });

  // Métricas para o Prometheus
  app.get('/metrics', async (req, res) => {
    metrics.tasksTotal.set(store.list().length);
    res.set('Content-Type', metrics.register.contentType);
    res.send(await metrics.register.metrics());
  });

  app.get('/tasks', (req, res) => {
    res.json(store.list(req.query.status));
  });

  app.get('/tasks/:id', (req, res) => {
    const task = store.get(Number(req.params.id));
    if (!task) return res.status(404).json({ error: 'Tarefa não encontrada' });
    return res.json(task);
  });

  app.post('/tasks', (req, res) => {
    const { task, errors } = store.create(req.body || {});
    if (errors) return res.status(400).json({ errors });
    req.log.info({ taskId: task.id }, 'tarefa criada');
    return res.status(201).json(task);
  });

  app.put('/tasks/:id', (req, res) => {
    const result = store.update(Number(req.params.id), req.body || {});
    if (result.notFound) return res.status(404).json({ error: 'Tarefa não encontrada' });
    if (result.errors) return res.status(400).json({ errors: result.errors });
    return res.json(result.task);
  });

  app.delete('/tasks/:id', (req, res) => {
    const removed = store.remove(Number(req.params.id));
    if (!removed) return res.status(404).json({ error: 'Tarefa não encontrada' });
    req.log.info({ taskId: Number(req.params.id) }, 'tarefa removida');
    return res.status(204).send();
  });

  app.use((req, res) => res.status(404).json({ error: 'Rota não encontrada' }));

  // Tratamento centralizado de erros: JSON inválido vira 400, o resto vira 500 com log
  app.use((err, req, res, next) => {
    if (err.type === 'entity.parse.failed') {
      return res.status(400).json({ error: 'JSON inválido' });
    }
    if (err.type === 'entity.too.large') {
      return res.status(413).json({ error: 'Payload muito grande' });
    }
    req.log.error({ err }, 'erro não tratado');
    return res.status(500).json({ error: 'Erro interno' });
  });

  return app;
}

module.exports = { createApp };
