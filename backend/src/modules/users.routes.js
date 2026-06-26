const express = require('express');
const bcrypt = require('bcryptjs');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requireAnyRole, requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { auditFromRequest } = require('../utils/audit');

const router = express.Router();

const idParams = z.object({ id: z.coerce.number().int().positive() });
const revokeParams = z.object({
  id: z.coerce.number().int().positive(),
  attributionId: z.coerce.number().int().positive()
});
const createUserSchema = z.object({
  nom: z.string().min(2).max(100),
  postnom: z.string().min(2).max(100),
  prenom: z.string().min(2).max(100),
  contact: z.string().min(3).max(50),
  email: z.string().email(),
  password: z.string().min(6),
  role: z.string().min(2).max(50).default('visualiseur'),
  roleIds: z.array(z.coerce.number().int().positive()).optional().default([])
});
const assignRoleSchema = z.object({
  roleId: z.coerce.number().int().positive(),
  dateDebut: z.coerce.date().optional(),
  dateFin: z.coerce.date().optional().nullable(),
  motif: z.string().max(1000).optional().nullable()
});

router.get('/roles', requirePermission('Utilisateur', 'manage'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT role_id AS id, code, nom, description
    FROM [ROLE]
    ORDER BY nom ASC
  `);
  res.json({ data: result.recordset });
}));

router.get('/', requirePermission('Utilisateur', 'manage'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT u.utilisateur_id AS id, u.nom, u.postnom, u.prenom, u.contact, u.email,
           u.role, u.est_actif AS estActif, u.created_at AS createdAt,
           STRING_AGG(r.nom, ', ') AS rolesActifs
    FROM [UTILISATEUR] u
    LEFT JOIN [ATTRIBUTION_ROLE] ar ON ar.utilisateur_id = u.utilisateur_id
      AND ar.est_actif = 1
      AND ar.date_debut <= SYSUTCDATETIME()
      AND (ar.date_fin IS NULL OR ar.date_fin >= SYSUTCDATETIME())
    LEFT JOIN [ROLE] r ON r.role_id = ar.role_id
    GROUP BY u.utilisateur_id, u.nom, u.postnom, u.prenom, u.contact, u.email, u.role, u.est_actif, u.created_at
    ORDER BY u.nom ASC, u.prenom ASC
  `);
  res.json({ data: result.recordset });
}));

router.post('/', requirePermission('Utilisateur', 'manage'), validate(createUserSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const passwordHash = await bcrypt.hash(req.body.password, 10);
  const roleIds = req.body.roleIds;
  const result = await pool.request()
    .input('nom', sql.NVarChar(100), req.body.nom)
    .input('postnom', sql.NVarChar(100), req.body.postnom)
    .input('prenom', sql.NVarChar(100), req.body.prenom)
    .input('contact', sql.VarChar(50), req.body.contact)
    .input('email', sql.NVarChar(255), req.body.email)
    .input('passwordHash', sql.NVarChar(255), passwordHash)
    .input('role', sql.VarChar(50), req.body.role)
    .query(`
      INSERT INTO [UTILISATEUR] (nom, postnom, prenom, contact, email, password_hash, role)
      OUTPUT inserted.utilisateur_id AS id, inserted.nom, inserted.postnom, inserted.prenom, inserted.email, inserted.role
      VALUES (@nom, @postnom, @prenom, @contact, @email, @passwordHash, @role)
    `);

  const user = result.recordset[0];
  for (const roleId of roleIds) {
    await pool.request()
      .input('userId', sql.Int, user.id)
      .input('roleId', sql.Int, roleId)
      .input('motif', sql.NVarChar(sql.MAX), 'Attribution initiale')
      .query(`
        INSERT INTO [ATTRIBUTION_ROLE] (utilisateur_id, role_id, motif)
        VALUES (@userId, @roleId, @motif)
      `);
  }

  await auditFromRequest(req, 'UTILISATEUR_CREATE', { userId: user.id });
  res.status(201).json({ data: user });
}));

router.get('/:id/roles', requireAnyRole('admin_systeme'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query(`
      SELECT ar.attribution_role_id AS id, ar.date_debut AS dateDebut, ar.date_fin AS dateFin,
             ar.est_actif AS estActif, ar.motif, r.role_id AS roleId, r.code, r.nom
      FROM [ATTRIBUTION_ROLE] ar
      INNER JOIN [ROLE] r ON r.role_id = ar.role_id
      WHERE ar.utilisateur_id = @id
      ORDER BY ar.date_debut DESC
    `);
  res.json({ data: result.recordset });
}));

router.post('/:id/roles', requireAnyRole('admin_systeme'), validate(idParams, 'params'), validate(assignRoleSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('userId', sql.Int, req.params.id)
    .input('roleId', sql.Int, req.body.roleId)
    .input('dateDebut', sql.DateTime2, req.body.dateDebut || new Date())
    .input('dateFin', sql.DateTime2, req.body.dateFin || null)
    .input('motif', sql.NVarChar(sql.MAX), req.body.motif || null)
    .query(`
      INSERT INTO [ATTRIBUTION_ROLE] (utilisateur_id, role_id, date_debut, date_fin, motif)
      OUTPUT inserted.attribution_role_id AS id, inserted.date_debut AS dateDebut, inserted.date_fin AS dateFin
      VALUES (@userId, @roleId, @dateDebut, @dateFin, @motif);

      UPDATE [UTILISATEUR]
      SET session_version = session_version + 1
      WHERE utilisateur_id = @userId;
    `);

  await auditFromRequest(req, 'ROLE_ASSIGN', { userId: req.params.id, roleId: req.body.roleId });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/roles/:attributionId/revoquer', requireAnyRole('admin_systeme'), validate(revokeParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  await pool.request()
    .input('userId', sql.Int, req.params.id)
    .input('attributionId', sql.Int, req.params.attributionId)
    .query(`
      UPDATE [ATTRIBUTION_ROLE]
      SET est_actif = 0, date_fin = COALESCE(date_fin, SYSUTCDATETIME())
      WHERE attribution_role_id = @attributionId AND utilisateur_id = @userId;

      UPDATE [UTILISATEUR]
      SET session_version = session_version + 1
      WHERE utilisateur_id = @userId;
    `);

  await auditFromRequest(req, 'ROLE_REVOKE', { userId: req.params.id, attributionId: req.params.attributionId });
  res.status(204).send();
}));

module.exports = router;