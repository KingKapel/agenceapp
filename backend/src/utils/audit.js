const { getPool, sql } = require('../config/db');

const serializeDetails = (details) => {
  if (details === undefined || details === null) return null;
  if (typeof details === 'string') return details;
  return JSON.stringify(details);
};

const writeAudit = async ({ userId, roleId, action, details, ip }) => {
  try {
    const pool = await getPool();
    await pool.request()
      .input('user_id', sql.Int, userId || null)
      .input('role_id', sql.Int, roleId || null)
      .input('action', sql.NVarChar(255), action)
      .input('details', sql.NVarChar(sql.MAX), serializeDetails(details))
      .input('ip', sql.VarChar(45), ip || null)
      .execute('dbo.usp_AuditWrite');
  } catch (error) {
    console.error('Audit log failed:', error.message);
  }
};

const auditFromRequest = async (req, action, details) => {
  await writeAudit({
    userId: req.user?.id,
    roleId: req.security?.roles?.[0]?.id,
    action,
    details,
    ip: req.ip
  });
};

module.exports = { auditFromRequest, writeAudit };