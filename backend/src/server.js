const { app } = require('./app');
const { env } = require('./config/env');
const { closePool } = require('./config/db');

const server = app.listen(env.port, () => {
  console.log(`API Qualite Agence disponible sur http://localhost:${env.port}`);
});

const shutdown = async () => {
  server.close(async () => {
    await closePool();
    process.exit(0);
  });
};

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);