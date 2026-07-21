const express = require('express');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { env } = require('../config/env');
const { requireAnyRole, requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { HttpError } = require('../utils/http-error');
const { auditFromRequest } = require('../utils/audit');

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
const updateWorkSchema = z.object({
  statut: z.enum(['EN_ATTENTE', 'EN_COURS', 'TERMINE']).optional(),
  commentaireAvancement: z.string().max(4000).optional().nullable()
});
const proofSchema = z.object({
  cheminFichier: z.string().max(255).optional().nullable(),
  typeFichier: z.string().max(50).optional().nullable(),
  description: z.string().max(2000).optional().nullable()
});
const validationSchema = z.object({ remarqueFinale: z.string().max(4000).optional().nullable() });

const canManageWork = (req, work) => req.security.roleCodes.has('admin_systeme') || work.responsableId === req.user.id;

router.get('/', requirePermission('Travail', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const readAll = ['admin_systeme', 'agent_audit', 'agent_informatique', 'visualiseur', 'chef_agence', 'comptable', 'membre_direction']
    .some((role) => req.security.roleCodes.has(role));

  const request = pool.request().input('userId', sql.Int, req.user.id);
  const result = await request.query(`
      SELECT id, description, commentaireAvancement, dateDebut, dateEcheance,
        statut, createdAt, responsableId, responsable, resolutionId, agence, codeAgence
      FROM dbo.vw_WorkSummary
      WHERE ${readAll ? '1 = 1' : 'responsableId = @userId'}
      ORDER BY COALESCE(dateEcheance, createdAt) ASC
  `);
  res.json({ data: result.recordset });
}));

router.get('/:id', requirePermission('Travail', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [work, proofs, validation] = await Promise.all([
    pool.request().input('id', sql.Int, req.params.id).query(`
          SELECT id, description, commentaireAvancement, dateDebut, dateEcheance,
            statut, responsableId, responsable, resolutionId
          FROM dbo.vw_WorkSummary
          WHERE id = @id
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT id, cheminFichier, typeFichier, description, dateUpload
      FROM dbo.vw_WorkProof
      WHERE travailId = @id
      ORDER BY dateUpload DESC
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT id, remarqueFinale, dateValidation, valideur
      FROM dbo.vw_WorkValidation
      WHERE travailId = @id
    `)
  ]);

  const data = work.recordset[0];
  if (!data) throw new HttpError(404, 'Travail introuvable');
  data.preuves = proofs.recordset;
  data.validation = validation.recordset[0] || null;
  res.json({ data });
}));

router.patch('/:id', requirePermission('Travail', 'update'), validate(idParams, 'params'), validate(updateWorkSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const current = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT id, responsableId FROM dbo.vw_WorkSummary WHERE id = @id');
  const work = current.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (!canManageWork(req, work)) throw new HttpError(403, 'Vous devez etre le responsable designe');

  const result = await pool.request()
    .input('travail_id', sql.Int, req.params.id)
    .input('statut', sql.VarChar(20), req.body.statut || null)
    .input('commentaire_avancement', sql.NVarChar(sql.MAX), req.body.commentaireAvancement || null)
    .execute('dbo.usp_WorkUpdate');

  await auditFromRequest(req, 'TRAVAIL_UPDATE', { travailId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/preuves', requirePermission('Preuve', 'create'), validate(idParams, 'params'), upload.single('fichier'), asyncHandler(async (req, res) => {
  const parsed = proofSchema.safeParse(req.body);
  if (!parsed.success) throw new HttpError(422, 'Donnees invalides', parsed.error.flatten());

  const pool = await getPool();
  const current = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT id, responsableId FROM dbo.vw_WorkSummary WHERE id = @id');
  const work = current.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (!canManageWork(req, work)) throw new HttpError(403, 'Vous devez etre le responsable designe');

  const chemin = req.file ? `/uploads/${req.file.filename}` : parsed.data.cheminFichier;
  if (!chemin) throw new HttpError(422, 'Un fichier ou un cheminFichier est requis');

  const result = await pool.request()
    .input('travail_id', sql.Int, req.params.id)
    .input('chemin', sql.NVarChar(255), chemin)
    .input('type_fichier', sql.VarChar(50), parsed.data.typeFichier || req.file?.mimetype || 'document')
    .input('description', sql.NVarChar(sql.MAX), parsed.data.description || null)
    .execute('dbo.usp_ProofCreate');

  await auditFromRequest(req, 'PREUVE_CREATE', { travailId: req.params.id });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/validation', requireAnyRole('chef_agence', 'comptable'), validate(idParams, 'params'), validate(validationSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const workResult = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT id, resolutionId, statut FROM dbo.vw_WorkSummary WHERE id = @id');
  const work = workResult.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (work.statut !== 'TERMINE' && work.statut !== 'VALIDE') {
    throw new HttpError(409, 'Le travail doit etre marque TERMINE avant validation');
  }

  const result = await pool.request()
    .input('travail_id', sql.Int, req.params.id)
    .input('valideur_id', sql.Int, req.user.id)
    .input('remarque_finale', sql.NVarChar(sql.MAX), req.body.remarqueFinale || null)
    .execute('dbo.usp_WorkValidate');

  await auditFromRequest(req, 'TRAVAIL_VALIDATE', { travailId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

module.exports = router;