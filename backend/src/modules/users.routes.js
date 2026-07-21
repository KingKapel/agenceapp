const express = require('express');
const bcrypt = require('bcryptjs');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requireAnyRole, requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { auditFromRequest } = require('../utils/audit');
const { HttpError } = require('../utils/http-error');
const { env } = require('../config/env');

const router = express.Router();

const uploadRoot = path.resolve(env.uploadDir);
fs.mkdirSync(uploadRoot, { recursive: true });

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadRoot),
  filename: (req, file, cb) => {
    const safeName = file.originalname.replace(/[^a-zA-Z0-9_.-]/g, '_');
    cb(null, `${Date.now()}-${safeName}`);
  }
});

const upload = multer({ storage });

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
const updateUserSchema = z.object({
  nom: z.string().min(2).max(100),
  postnom: z.string().min(2).max(100),
  prenom: z.string().min(2).max(100),
  contact: z.string().min(3).max(50),
  email: z.string().email(),
  estActif: z.boolean()
});
const resetPasswordSchema = z.object({
  password: z.string().min(6)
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
    SELECT id, code, nom, description
    FROM dbo.vw_RoleList
    ORDER BY nom ASC
  `);
  res.json({ data: result.recordset });
}));

router.get('/', requirePermission('Utilisateur', 'manage'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT id, nom, postnom, prenom, contact, email,
           role, estActif, createdAt, rolesActifs
    FROM dbo.vw_UserSummary
    ORDER BY nom ASC, prenom ASC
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
    .input('password_hash', sql.NVarChar(255), passwordHash)
    .input('role', sql.VarChar(50), req.body.role)
    .execute('dbo.usp_UserCreate');

  const user = result.recordset[0];
  for (const roleId of roleIds) {
    await pool.request()
      .input('utilisateur_id', sql.Int, user.id)
      .input('role_id', sql.Int, roleId)
      .input('motif', sql.NVarChar(sql.MAX), 'Attribution initiale')
      .execute('dbo.usp_UserRoleAssign');
  }

  await auditFromRequest(req, 'UTILISATEUR_CREATE', { userId: user.id });
  res.status(201).json({ data: user });
}));

router.patch('/:id', requirePermission('Utilisateur', 'manage'), validate(idParams, 'params'), validate(updateUserSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const duplicate = await pool.request()
    .input('id', sql.Int, req.params.id)
    .input('email', sql.NVarChar(255), req.body.email)
    .query(`
      SELECT id
      FROM dbo.vw_UserSummary
      WHERE email = @email AND id <> @id
    `);

  if (duplicate.recordset.length > 0) {
    throw new HttpError(409, 'Email deja utilise par un autre utilisateur');
  }

  const updateResult = await pool.request()
    .input('utilisateur_id', sql.Int, req.params.id)
    .input('nom', sql.NVarChar(100), req.body.nom)
    .input('postnom', sql.NVarChar(100), req.body.postnom)
    .input('prenom', sql.NVarChar(100), req.body.prenom)
    .input('contact', sql.VarChar(50), req.body.contact)
    .input('email', sql.NVarChar(255), req.body.email)
    .input('est_actif', sql.Bit, req.body.estActif)
    .execute('dbo.usp_UserUpdate');

  if (!updateResult.recordset[0]) {
    throw new HttpError(404, 'Utilisateur introuvable');
  }

  const user = updateResult.recordset[0];
  await auditFromRequest(req, 'UTILISATEUR_UPDATE', { userId: req.params.id });
  res.json({ data: user });
}));

router.patch('/:id/password', requirePermission('Utilisateur', 'manage'), validate(idParams, 'params'), validate(resetPasswordSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const passwordHash = await bcrypt.hash(req.body.password, 10);
  const result = await pool.request()
    .input('utilisateur_id', sql.Int, req.params.id)
    .input('password_hash', sql.NVarChar(255), passwordHash)
    .execute('dbo.usp_UserPasswordReset');

  if ((result.recordset[0]?.affectedRows || 0) === 0) {
    throw new HttpError(404, 'Utilisateur introuvable');
  }

  await auditFromRequest(req, 'UTILISATEUR_PASSWORD_RESET', { userId: req.params.id });
  res.status(204).send();
}));

router.get('/:id/roles', requireAnyRole('admin_systeme'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query(`
      SELECT id, dateDebut, dateFin, estActif, motif, roleId, code, nom
      FROM dbo.vw_UserRoleAttribution
      WHERE utilisateurId = @id
      ORDER BY dateDebut DESC
    `);
  res.json({ data: result.recordset });
}));

router.post('/:id/roles', requireAnyRole('admin_systeme'), validate(idParams, 'params'), validate(assignRoleSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('utilisateur_id', sql.Int, req.params.id)
    .input('role_id', sql.Int, req.body.roleId)
    .input('date_debut', sql.DateTime2, req.body.dateDebut || new Date())
    .input('date_fin', sql.DateTime2, req.body.dateFin || null)
    .input('motif', sql.NVarChar(sql.MAX), req.body.motif || null)
    .execute('dbo.usp_UserRoleAssign');

  await auditFromRequest(req, 'ROLE_ASSIGN', { userId: req.params.id, roleId: req.body.roleId });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/roles/:attributionId/revoquer', requireAnyRole('admin_systeme'), validate(revokeParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  await pool.request()
    .input('utilisateur_id', sql.Int, req.params.id)
    .input('attribution_id', sql.Int, req.params.attributionId)
    .execute('dbo.usp_UserRoleRevoke');

  await auditFromRequest(req, 'ROLE_REVOKE', { userId: req.params.id, attributionId: req.params.attributionId });
  res.status(204).send();
}));

router.get('/:id/photos', requirePermission('Utilisateur', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT photos_utilisateur_id AS id, nom_fichier AS nomFichier, poids_fichier AS poidsFichier, type_mime AS typeMime, description, image, date_upload AS dateUpload FROM dbo.PHOTOS_UTILISATEUR WHERE utilisateur_id = @id ORDER BY date_upload DESC');
  res.json({ data: result.recordset });
}));

router.post('/:id/photos', validate(idParams, 'params'), upload.single('fichier'), asyncHandler(async (req, res) => {
  const hasManagePerm = req.security?.permissions?.['Utilisateur']?.includes('manage');
  const isSelf = req.user?.id === req.params.id;
  if (!hasManagePerm && !isSelf) {
    throw new HttpError(403, 'Permission de modifier ce profil requise');
  }
  if (!req.file) throw new Error('Un fichier image est requis');
  const pool = await getPool();
  const path = `/uploads/${req.file.filename}`;
  const result = await pool.request()
    .input('nom_fichier', sql.NVarChar(255), req.file.originalname)
    .input('poids_fichier', sql.VarChar(50), `${req.file.size}`)
    .input('type_mime', sql.VarChar(50), req.file.mimetype)
    .input('description', sql.NVarChar(sql.MAX), req.body.description || null)
    .input('image', sql.NVarChar(sql.MAX), path)
    .input('utilisateur_id', sql.Int, req.params.id)
    .query(`
      INSERT INTO dbo.PHOTOS_UTILISATEUR (nom_fichier, poids_fichier, type_mime, description, image, utilisateur_id)
      OUTPUT inserted.photos_utilisateur_id AS id, inserted.nom_fichier AS nomFichier, inserted.image AS image, inserted.date_upload AS dateUpload
      VALUES (@nom_fichier, @poids_fichier, @type_mime, @description, @image, @utilisateur_id)
    `);
  await auditFromRequest(req, 'PHOTO_UTILISATEUR_CREATE', { userId: req.params.id, photoId: result.recordset[0].id });
  res.status(201).json({ data: result.recordset[0] });
}));

module.exports = router;