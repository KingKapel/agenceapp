const jwt = require('jsonwebtoken');
const { getPool, sql } = require('../config/db');
const { env } = require('../config/env');
const { HttpError } = require('../utils/http-error');

const activeRolePredicate = `
  ar.est_actif = 1
  AND ar.date_debut <= SYSUTCDATETIME()
  AND (ar.date_fin IS NULL OR ar.date_fin >= SYSUTCDATETIME())
`;

const loadSecurityContext = async (userId) => {
  const pool = await getPool();
  const userResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
      SELECT utilisateur_id AS id, nom, postnom, prenom, contact, email, role,
             session_version, est_actif, created_at, updated_at
      FROM [UTILISATEUR]
      WHERE utilisateur_id = @id AND est_actif = 1
    `);

  const user = userResult.recordset[0];
  if (!user) return null;

  const rolesResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
      SELECT r.role_id AS id, r.code, r.nom, ar.attribution_role_id AS attributionId,
             ar.date_debut AS dateDebut, ar.date_fin AS dateFin
      FROM [ATTRIBUTION_ROLE] ar
      INNER JOIN [ROLE] r ON r.role_id = ar.role_id
      WHERE ar.utilisateur_id = @id AND ${activeRolePredicate}
      ORDER BY r.nom
    `);

  const permissionsResult = await pool.request()
    .input('id', sql.Int, userId)
    .query(`
      SELECT DISTINCT p.permission_id AS id, p.nom, p.ressource, p.action
      FROM [PERMISSION] p
      INNER JOIN [ROLE] r ON r.role_id = p.role_id
      INNER JOIN [ATTRIBUTION_ROLE] ar ON ar.role_id = r.role_id
      WHERE ar.utilisateur_id = @id AND ${activeRolePredicate}
      ORDER BY p.ressource, p.action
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
  requirePermission,
  signSession
};