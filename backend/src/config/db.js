const { env } = require('./env');

const sql = env.db.driver === 'msnodesqlv8'
  ? require('mssql/msnodesqlv8')
  : require('mssql');

let poolPromise;

const getPool = async () => {
  if (!poolPromise) {
    poolPromise = sql.connect(env.db);
  }

  return poolPromise;
};

const closePool = async () => {
  if (poolPromise) {
    const pool = await poolPromise;
    await pool.close();
    poolPromise = undefined;
  }
};

module.exports = { sql, getPool, closePool };