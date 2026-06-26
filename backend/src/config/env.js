require('dotenv').config();

const toBool = (value, fallback) => {
  if (value === undefined) return fallback;
  return ['1', 'true', 'yes', 'on'].includes(String(value).toLowerCase());
};

const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT || 4000),
  jwtSecret: process.env.JWT_SECRET || 'rfc12.lkhgg450dfegjhj',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '30m',
  uploadDir: process.env.UPLOAD_DIR || 'uploads',
  db: (() => {
    const trustedConnection = toBool(process.env.DB_TRUSTED_CONNECTION, false);
    const instanceName = process.env.DB_INSTANCE || null;
    const options = {
      encrypt: toBool(process.env.DB_ENCRYPT, false),
      trustServerCertificate: toBool(process.env.DB_TRUST_SERVER_CERTIFICATE, true),
      enableArithAbort: true
    };

    if (instanceName) {
      options.instanceName = instanceName;
    }

    const baseConfig = {
      server: process.env.DB_SERVER || 'localhost',
      database: process.env.DB_NAME || 'QUALITEAGENCEBD',
      options,
      pool: {
        max: 10,
        min: 0,
        idleTimeoutMillis: 30000
      }
    };

    if (trustedConnection) {
      return {
        ...baseConfig,
        driver: 'msnodesqlv8',
        options: {
          ...options,
          trustedConnection: true
        }
      };
    }

    return {
      ...baseConfig,
    user: process.env.DB_USER || 'sa',
    password: process.env.DB_PASSWORD || '',
      ...(instanceName ? {} : { port: Number(process.env.DB_PORT || 1433) })
    };
  })()
};

module.exports = { env };