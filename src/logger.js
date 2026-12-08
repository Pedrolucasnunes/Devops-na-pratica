'use strict';

const pino = require('pino');

// Logs estruturados em JSON (um evento por linha), prontos para serem
// coletados por qualquer agregador (CloudWatch, Loki, ELK...).
const logger = pino({
  level: process.env.LOG_LEVEL || (process.env.NODE_ENV === 'test' ? 'silent' : 'info'),
  base: { service: 'taskflow-api', env: process.env.APP_ENV || 'local' },
  timestamp: pino.stdTimeFunctions.isoTime,
  redact: ['req.headers.authorization', 'req.headers.cookie'],
});

module.exports = { logger };
