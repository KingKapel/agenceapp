const jwt = require('jsonwebtoken');
const { getPool, sql } = require('../config/db');
const { env } = require('../config/env');
const { HttpError } = require('../utils/http-error');

const loadSecurityContext = async (userId) => {
  const pool = await getPool();
  const userResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
          SELECT id, nom, postnom, prenom, contact, email, role,
            sessionVersion AS session_version, estActif AS est_actif,
            createdAt AS created_at, updatedAt AS updated_at
          FROM dbo.vw_UserSummary
          WHERE id = @id AND estActif = 1
    `);

  const user = userResult.recordset[0];
  if (!user) return null;

  const rolesResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
      SELECT id, code, nom, attributionId, dateDebut, dateFin
      FROM dbo.vw_ActiveUserRole
      WHERE utilisateurId = @id
      ORDER BY nom
    `);

  const permissionsResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
      SELECT id, nom, ressource, action
      FROM dbo.vw_UserPermission
      WHERE utilisateurId = @id
      ORDER BY ressource, action
    `);

  const roles = rolesResult.recordset;
  const permissions = permissionsResult.recordset.map((permission) => ({
    ...permission,
    key: `${permission.ressource}:${permission.action}`
  }));

  return {
    user,
    roles,
    permissions,
    roleCodes: new Set(roles.map((role) => role.code)),
    permissionKeys: new Set(permissions.map((permission) => permission.key))
  };
};

const signSession = (securityContext) => jwt.sign(
  { sub: securityContext.user.id, sv: securityContext.user.session_version },
  env.jwtSecret,
  { expiresIn: env.jwtExpiresIn }
);

const authenticate = async (req, res, next) => {
  try {
    const header = req.headers.authorization || '';
    const [scheme, token] = header.split(' ');

    if (scheme !== 'Bearer' || !token) {
      throw new HttpError(401, 'Authentification requise');
    }

    const payload = jwt.verify(token, env.jwtSecret);
    const securityContext = await loadSecurityContext(Number(payload.sub));

    if (!securityContext || payload.sv !== securityContext.user.session_version) {
      throw new HttpError(401, 'Session expiree, veuillez vous reconnecter');
    }

    req.user = securityContext.user;
    req.security = securityContext;
    return next();
  } catch (error) {
    if (error instanceof HttpError) return next(error);
    return next(new HttpError(401, 'Session invalide ou expiree'));
  }
};

const isAdmin = (req) => req.security?.roleCodes?.has('admin_systeme');

const requireAnyRole = (...roleCodes) => (req, res, next) => {
  if (isAdmin(req) || roleCodes.some((role) => req.security.roleCodes.has(role))) {
    return next();
  }

  return next(new HttpError(403, 'Role insuffisant'));
};

const requireRole = (...roleCodes) => (req, res, next) => {
  if (roleCodes.some((role) => req.security?.roleCodes?.has(role))) {
    return next();
  }

  return next(new HttpError(403, 'Role insuffisant'));
};

const requirePermission = (ressource, action) => (req, res, next) => {
  if (isAdmin(req) || req.security.permissionKeys.has(`${ressource}:${action}`)) {
    return next();
  }

  return next(new HttpError(403, 'Permission insuffisante'));
};

module.exports = {
  authenticate,
  loadSecurityContext,
  requireAnyRole,
  requireRole,
  requirePermission,
  signSession
};