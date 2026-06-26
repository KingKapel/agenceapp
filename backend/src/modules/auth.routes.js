const express = require('express');
const bcrypt = require('bcryptjs');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { authenticate, loadSecurityContext, signSession } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { HttpError } = require('../utils/http-error');
const { writeAudit, auditFromRequest } = require('../utils/audit');

const router = express.Router();

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1)
});

const publicUser = (securityContext) => ({
  ...securityContext.user,
  roles: securityContext.roles,
  permissions: securityContext.permissions
});

router.post('/login', validate(loginSchema), asyncHandler(async (req, res) => {
  const { email, password } = req.body;
  const pool = await getPool();
  const result = await pool.request()
    .input('email', sql.NVarChar(255), email)
    .query(`
      SELECT utilisateur_id AS id, password_hash
      FROM [UTILISATEUR]
      WHERE email = @email AND est_actif = 1
    `);

  const user = result.recordset[0];
  if (!user || !(await bcrypt.compare(password, user.password_hash))) {
    await writeAudit({ action: 'AUTH_LOGIN_FAILED', details: { email }, ip: req.ip });
    throw new HttpError(401, 'Email ou mot de passe incorrect');
  }

  const securityContext = await loadSecurityContext(user.id);
  if (!securityContext || securityContext.roles.length === 0) {
    throw new HttpError(403, 'Aucun role actif pour cet utilisateur');
  }

  await writeAudit({ userId: user.id, action: 'AUTH_LOGIN', details: { email }, ip: req.ip });

  res.json({
    token: signSession(securityContext),
    user: publicUser(securityContext)
  });
}));

router.get('/me', authenticate, asyncHandler(async (req, res) => {
  res.json({ user: publicUser(req.security) });
}));

router.post('/logout', authenticate, asyncHandler(async (req, res) => {
  await auditFromRequest(req, 'AUTH_LOGOUT', {});
  res.status(204).send();
}));

module.exports = router;