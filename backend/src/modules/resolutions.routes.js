const express = require('express');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requireAnyRole, requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { HttpError } = require('../utils/http-error');
const { auditFromRequest } = require('../utils/audit');

const router = express.Router();

const idParams = z.object({ id: z.coerce.number().int().positive() });
const avisSchema = z.object({
  contenu: z.string().min(3).max(4000),
  pointsNegatifs: z.string().max(4000).optional().nullable()
});
const workSchema = z.object({
  description: z.string().min(3).max(4000),
  responsableId: z.coerce.number().int().positive(),
  dateDebut: z.coerce.date().optional().nullable(),
  dateEcheance: z.coerce.date().optional().nullable()
});

const committeeRoles = ['agent_administration', 'agent_marketing', 'membre_direction'];

router.get('/', requirePermission('Resolution', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT r.resolution_id AS id, r.description, r.date_adoption AS dateAdoption,
           r.statut, r.created_at AS createdAt,
           e.evaluation_id AS evaluationId, e.score_total AS scoreTotal,
           a.nom AS agence, a.code AS codeAgence,
           COUNT(DISTINCT av.avis_id) AS nbAvis,
           COUNT(DISTINCT t.travail_id) AS nbTravaux
    FROM [RESOLUTION] r
    INNER JOIN [EVALUATION] e ON e.evaluation_id = r.evaluation_id
    INNER JOIN [AGENCE] a ON a.agence_id = e.agence_id
    LEFT JOIN [AVIS] av ON av.resolution_id = r.resolution_id
    LEFT JOIN [TRAVAIL] t ON t.resolution_id = r.resolution_id
    GROUP BY r.resolution_id, r.description, r.date_adoption, r.statut, r.created_at,
             e.evaluation_id, e.score_total, a.nom, a.code
    ORDER BY r.created_at DESC
  `);
  res.json({ data: result.recordset });
}));

router.get('/:id', requirePermission('Resolution', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [resolution, avis, travaux] = await Promise.all([
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT r.resolution_id AS id, r.description, r.date_adoption AS dateAdoption,
             r.statut, r.created_at AS createdAt, r.evaluation_id AS evaluationId
      FROM [RESOLUTION] r
      WHERE r.resolution_id = @id
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT av.avis_id AS id, av.contenu, av.points_negatifs AS pointsNegatifs,
             av.date_avis AS dateAvis, u.nom + ' ' + u.prenom AS auteur
      FROM [AVIS] av
      INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = av.utilisateur_id
      WHERE av.resolution_id = @id
      ORDER BY av.date_avis DESC
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT t.travail_id AS id, t.description, t.commentaire_avancement AS commentaireAvancement,
             t.statut, t.date_debut AS dateDebut, t.date_echeance AS dateEcheance,
             u.nom + ' ' + u.prenom AS responsable
      FROM [TRAVAIL] t
      INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = t.responsable_id
      WHERE t.resolution_id = @id
      ORDER BY t.created_at DESC
    `)
  ]);

  const data = resolution.recordset[0];
  if (!data) throw new HttpError(404, 'Resolution introuvable');
  data.avis = avis.recordset;
  data.travaux = travaux.recordset;
  res.json({ data });
}));

router.post('/:id/avis', requireAnyRole(...committeeRoles), validate(idParams, 'params'), validate(avisSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .input('userId', sql.Int, req.user.id)
    .input('contenu', sql.NVarChar(sql.MAX), req.body.contenu)
    .input('pointsNegatifs', sql.NVarChar(sql.MAX), req.body.pointsNegatifs || null)
    .query(`
      INSERT INTO [AVIS] (resolution_id, utilisateur_id, contenu, points_negatifs)
      OUTPUT inserted.avis_id AS id, inserted.contenu, inserted.points_negatifs AS pointsNegatifs, inserted.date_avis AS dateAvis
      VALUES (@id, @userId, @contenu, @pointsNegatifs)
    `);
  await auditFromRequest(req, 'AVIS_CREATE', { resolutionId: req.params.id });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/approuver', requireAnyRole(...committeeRoles), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query(`
      UPDATE [RESOLUTION]
      SET statut = 'APPROUVEE', date_adoption = COALESCE(date_adoption, SYSUTCDATETIME())
      OUTPUT inserted.resolution_id AS id, inserted.statut, inserted.date_adoption AS dateAdoption
      WHERE resolution_id = @id
    `);
  if (!result.recordset[0]) throw new HttpError(404, 'Resolution introuvable');
  await auditFromRequest(req, 'RESOLUTION_APPROVE', { resolutionId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/travaux', requireAnyRole(...committeeRoles), validate(idParams, 'params'), validate(workSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const assignee = await pool.request()
    .input('userId', sql.Int, req.body.responsableId)
    .query(`
      SELECT TOP 1 u.utilisateur_id
      FROM [UTILISATEUR] u
      INNER JOIN [ATTRIBUTION_ROLE] ar ON ar.utilisateur_id = u.utilisateur_id
      INNER JOIN [ROLE] r ON r.role_id = ar.role_id
      WHERE u.utilisateur_id = @userId AND u.est_actif = 1
        AND ar.est_actif = 1
        AND ar.date_debut <= SYSUTCDATETIME()
        AND (ar.date_fin IS NULL OR ar.date_fin >= SYSUTCDATETIME())
        AND r.code IN ('agent_administration', 'agent_marketing', 'admin_systeme')
    `);

  if (!assignee.recordset[0]) {
    throw new HttpError(422, 'Le responsable doit etre un agent administration, marketing ou admin actif');
  }

  const result = await pool.request()
    .input('resolutionId', sql.Int, req.params.id)
    .input('responsableId', sql.Int, req.body.responsableId)
    .input('description', sql.NVarChar(sql.MAX), req.body.description)
    .input('dateDebut', sql.DateTime2, req.body.dateDebut || null)
    .input('dateEcheance', sql.DateTime2, req.body.dateEcheance || null)
    .query(`
      INSERT INTO [TRAVAIL] (resolution_id, responsable_id, description, date_debut, date_echeance)
      OUTPUT inserted.travail_id AS id, inserted.description, inserted.statut, inserted.date_echeance AS dateEcheance
      VALUES (@resolutionId, @responsableId, @description, @dateDebut, @dateEcheance)
    `);
  await auditFromRequest(req, 'TRAVAIL_CREATE', { resolutionId: req.params.id, responsableId: req.body.responsableId });
  res.status(201).json({ data: result.recordset[0] });
}));

module.exports = router;