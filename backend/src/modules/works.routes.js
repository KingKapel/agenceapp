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
    SELECT t.travail_id AS id, t.description, t.commentaire_avancement AS commentaireAvancement,
           t.date_debut AS dateDebut, t.date_echeance AS dateEcheance, t.statut, t.created_at AS createdAt,
           t.responsable_id AS responsableId, u.nom + ' ' + u.prenom AS responsable,
           r.resolution_id AS resolutionId, a.nom AS agence, a.code AS codeAgence
    FROM [TRAVAIL] t
    INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = t.responsable_id
    INNER JOIN [RESOLUTION] r ON r.resolution_id = t.resolution_id
    INNER JOIN [EVALUATION] e ON e.evaluation_id = r.evaluation_id
    INNER JOIN [AGENCE] a ON a.agence_id = e.agence_id
    WHERE ${readAll ? '1 = 1' : 't.responsable_id = @userId'}
    ORDER BY COALESCE(t.date_echeance, t.created_at) ASC
  `);
  res.json({ data: result.recordset });
}));

router.get('/:id', requirePermission('Travail', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [work, proofs, validation] = await Promise.all([
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT t.travail_id AS id, t.description, t.commentaire_avancement AS commentaireAvancement,
             t.date_debut AS dateDebut, t.date_echeance AS dateEcheance, t.statut,
             t.responsable_id AS responsableId, u.nom + ' ' + u.prenom AS responsable,
             t.resolution_id AS resolutionId
      FROM [TRAVAIL] t
      INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = t.responsable_id
      WHERE t.travail_id = @id
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT preuve_id AS id, chemin_fichier AS cheminFichier, type_fichier AS typeFichier,
             description, date_upload AS dateUpload
      FROM [PREUVE]
      WHERE travail_id = @id
      ORDER BY date_upload DESC
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT v.validation_id AS id, v.remarque_finale AS remarqueFinale,
             v.date_validation AS dateValidation, u.nom + ' ' + u.prenom AS valideur
      FROM [VALIDATION] v
      INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = v.valideur_id
      WHERE v.travail_id = @id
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
    .query('SELECT travail_id AS id, responsable_id AS responsableId FROM [TRAVAIL] WHERE travail_id = @id');
  const work = current.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (!canManageWork(req, work)) throw new HttpError(403, 'Vous devez etre le responsable designe');

  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .input('statut', sql.VarChar(20), req.body.statut || null)
    .input('commentaire', sql.NVarChar(sql.MAX), req.body.commentaireAvancement || null)
    .query(`
      UPDATE [TRAVAIL]
      SET statut = COALESCE(@statut, statut),
          commentaire_avancement = COALESCE(@commentaire, commentaire_avancement),
          date_debut = CASE WHEN @statut = 'EN_COURS' AND date_debut IS NULL THEN SYSUTCDATETIME() ELSE date_debut END
      OUTPUT inserted.travail_id AS id, inserted.statut, inserted.commentaire_avancement AS commentaireAvancement
      WHERE travail_id = @id
    `);

  await auditFromRequest(req, 'TRAVAIL_UPDATE', { travailId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/preuves', requirePermission('Preuve', 'create'), validate(idParams, 'params'), upload.single('fichier'), asyncHandler(async (req, res) => {
  const parsed = proofSchema.safeParse(req.body);
  if (!parsed.success) throw new HttpError(422, 'Donnees invalides', parsed.error.flatten());

  const pool = await getPool();
  const current = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT travail_id AS id, responsable_id AS responsableId FROM [TRAVAIL] WHERE travail_id = @id');
  const work = current.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (!canManageWork(req, work)) throw new HttpError(403, 'Vous devez etre le responsable designe');

  const chemin = req.file ? `/uploads/${req.file.filename}` : parsed.data.cheminFichier;
  if (!chemin) throw new HttpError(422, 'Un fichier ou un cheminFichier est requis');

  const result = await pool.request()
    .input('travailId', sql.Int, req.params.id)
    .input('chemin', sql.NVarChar(255), chemin)
    .input('type', sql.VarChar(50), parsed.data.typeFichier || req.file?.mimetype || 'document')
    .input('description', sql.NVarChar(sql.MAX), parsed.data.description || null)
    .query(`
      INSERT INTO [PREUVE] (travail_id, chemin_fichier, type_fichier, description)
      OUTPUT inserted.preuve_id AS id, inserted.chemin_fichier AS cheminFichier, inserted.type_fichier AS typeFichier, inserted.description
      VALUES (@travailId, @chemin, @type, @description)
    `);

  await auditFromRequest(req, 'PREUVE_CREATE', { travailId: req.params.id });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/validation', requireAnyRole('chef_agence', 'comptable'), validate(idParams, 'params'), validate(validationSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const workResult = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT travail_id AS id, resolution_id AS resolutionId, statut FROM [TRAVAIL] WHERE travail_id = @id');
  const work = workResult.recordset[0];
  if (!work) throw new HttpError(404, 'Travail introuvable');
  if (work.statut !== 'TERMINE' && work.statut !== 'VALIDE') {
    throw new HttpError(409, 'Le travail doit etre marque TERMINE avant validation');
  }

  const result = await pool.request()
    .input('travailId', sql.Int, req.params.id)
    .input('valideurId', sql.Int, req.user.id)
    .input('remarque', sql.NVarChar(sql.MAX), req.body.remarqueFinale || null)
    .query(`
      IF EXISTS (SELECT 1 FROM [VALIDATION] WHERE travail_id = @travailId)
      BEGIN
        UPDATE [VALIDATION]
        SET remarque_finale = @remarque, valideur_id = @valideurId, date_validation = SYSUTCDATETIME()
        WHERE travail_id = @travailId;
      END
      ELSE
      BEGIN
        INSERT INTO [VALIDATION] (travail_id, valideur_id, remarque_finale)
        VALUES (@travailId, @valideurId, @remarque);
      END;

      UPDATE [TRAVAIL]
      SET statut = 'VALIDE'
      WHERE travail_id = @travailId;

      SELECT validation_id AS id, remarque_finale AS remarqueFinale, date_validation AS dateValidation
      FROM [VALIDATION]
      WHERE travail_id = @travailId;
    `);

  await pool.request()
    .input('resolutionId', sql.Int, work.resolutionId)
    .query(`
      IF NOT EXISTS (
        SELECT 1 FROM [TRAVAIL]
        WHERE resolution_id = @resolutionId AND statut <> 'VALIDE'
      )
      BEGIN
        UPDATE r
        SET statut = 'CLOTUREE'
        FROM [RESOLUTION] r
        WHERE r.resolution_id = @resolutionId;

        UPDATE e
        SET statut = 'TERMINEE', date_fin = COALESCE(e.date_fin, SYSUTCDATETIME())
        FROM [EVALUATION] e
        INNER JOIN [RESOLUTION] r ON r.evaluation_id = e.evaluation_id
        WHERE r.resolution_id = @resolutionId;
      END
    `);

  await auditFromRequest(req, 'TRAVAIL_VALIDATE', { travailId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

module.exports = router;