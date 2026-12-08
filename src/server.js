'use strict';

const { createApp } = require('./app');
const { logger } = require('./logger');

const PORT = process.env.PORT || 3000;

const server = createApp().listen(PORT, () => {
  logger.info({ port: PORT }, 'TaskFlow API iniciada');
});

// Desligamento gracioso: o Kubernetes/Docker manda SIGTERM antes de matar o container
function shutdown(signal) {
  logger.info({ signal }, 'encerrando servidor');
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(1), 10000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
