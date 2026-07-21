const express = require('express');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requirePermission, requireRole } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { HttpError } = require('../utils/http-error');
const { auditFromRequest } = require('../utils/audit');
const { createResolutionReportPdf, loadResolutionReport } = require('../utils/resolution-report');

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

const advisoryRoles = [
  'agent_administration',
  'agent_marketing',
  'membre_direction'
];
const directionRole = 'membre_direction';

const assertApprovalPrerequisites = async (pool, resolutionId, approverId) => {
  const result = await pool.request()
    .input('resolutionId', sql.Int, resolutionId)
    .input('approverId', sql.Int, approverId)
    .query(`
      SELECT r.statut,
             CASE WHEN EXISTS (
               SELECT 1
               FROM dbo.AVIS a
               WHERE a.resolution_id = r.resolution_id
                 AND a.utilisateur_id = @approverId
             ) THEN 1 ELSE 0 END AS hasDirectionOpinion
      FROM dbo.RESOLUTION r
      WHERE r.resolution_id = @resolutionId
    `);
  const resolution = result.recordset[0];
  if (!resolution) throw new HttpError(404, 'Resolution introuvable');
  if (resolution.statut !== 'EN_ATTENTE') {
    throw new HttpError(409, 'La resolution est deja approuvee ou cloturee');
  }
  if (!resolution.hasDirectionOpinion) {
    throw new HttpError(
      422,
      'Le membre de direction doit enregistrer son avis avant d approuver la resolution'
    );
  }
};

const assertWorkPlanningPrerequisites = async (pool, resolutionId) => {
  const result = await pool.request()
    .input('resolutionId', sql.Int, resolutionId)
    .query(`
      SELECT statut
      FROM dbo.RESOLUTION
      WHERE resolution_id = @resolutionId
    `);
  const resolution = result.recordset[0];
  if (!resolution) throw new HttpError(404, 'Resolution introuvable');
  if (resolution.statut !== 'APPROUVEE') {
    throw new HttpError(
      409,
      'La resolution doit etre approuvee avant de planifier les travaux'
    );
  }
};

router.get('/', requirePermission('Resolution', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT id, description, dateAdoption, statut, createdAt,
           evaluationId, scoreTotal, agence, codeAgence,
           nbAvis, nbTravaux, nbPointsNegatifs
    FROM dbo.vw_ResolutionSummary
    ORDER BY createdAt DESC
  `);
  res.json({ data: result.recordset });
}));

router.get('/responsables', requirePermission('Resolution', 'read'), requireRole(directionRole), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT u.id,
           LTRIM(RTRIM(CONCAT(u.prenom, N' ', u.postnom, N' ', u.nom))) AS nomComplet,
           MIN(ar.code) AS roleCode,
           MIN(ar.nom) AS roleNom
    FROM dbo.vw_UserSummary u
    INNER JOIN dbo.vw_ActiveUserRole ar ON ar.utilisateurId = u.id
    WHERE u.estActif = 1
      AND ar.code IN ('agent_administration', 'agent_marketing')
    GROUP BY u.id, u.nom, u.postnom, u.prenom
    ORDER BY u.nom ASC, u.prenom ASC
  `);
  res.json({ data: result.recordset });
}));

router.get('/:id/rapport.pdf', requirePermission('Resolution', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const report = await loadResolutionReport(pool, req.params.id);
  if (!report) throw new HttpError(404, 'Resolution introuvable');

  const pdf = await createResolutionReportPdf(report);
  const fileName = `rapport-comite-resolution-${req.params.id}.pdf`;
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', `attachment; filename="${fileName}"`);
  res.setHeader('Content-Length', pdf.length);
  res.send(pdf);
}));

router.get('/:id', requirePermission('Resolution', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [resolution, avis, travaux] = await Promise.all([
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT id, description, dateAdoption, statut, createdAt, evaluationId
      FROM dbo.vw_ResolutionDetail
      WHERE id = @id
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT id, contenu, pointsNegatifs, dateAvis, auteur, utilisateurId AS auteurId
      FROM dbo.vw_ResolutionAvis
      WHERE resolutionId = @id
      ORDER BY dateAvis DESC
    `),
    pool.request().input('id', sql.Int, req.params.id).query(`
      SELECT id, description, commentaireAvancement, statut, dateDebut, dateEcheance, responsable
      FROM dbo.vw_WorkSummary
      WHERE resolutionId = @id
      ORDER BY createdAt DESC
    `)
  ]);

  const data = resolution.recordset[0];
  if (!data) throw new HttpError(404, 'Resolution introuvable');
  data.avis = avis.recordset;
  data.travaux = travaux.recordset;
  const report = await loadResolutionReport(pool, req.params.id);
  data.pointsNegatifs = report?.pointsNegatifs || [];
  res.json({ data });
}));

router.post('/:id/avis', requirePermission('Avis', 'create'), requireRole(...advisoryRoles), validate(idParams, 'params'), validate(avisSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('resolution_id', sql.Int, req.params.id)
    .input('user_id', sql.Int, req.user.id)
    .input('contenu', sql.NVarChar(sql.MAX), req.body.contenu)
    .input('points_negatifs', sql.NVarChar(sql.MAX), req.body.pointsNegatifs || null)
    .execute('dbo.usp_AvisCreate');
  await auditFromRequest(req, 'AVIS_CREATE', { resolutionId: req.params.id });
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/approuver', requirePermission('Resolution', 'approve'), requireRole(directionRole), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  await assertApprovalPrerequisites(pool, req.params.id, req.user.id);
  const result = await pool.request()
    .input('resolution_id', sql.Int, req.params.id)
    .input('approver_id', sql.Int, req.user.id)
    .execute('dbo.usp_ResolutionApprove');
  await auditFromRequest(req, 'RESOLUTION_APPROVE', { resolutionId: req.params.id });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/travaux', requirePermission('Travail', 'create'), requireRole(directionRole), validate(idParams, 'params'), validate(workSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  await assertWorkPlanningPrerequisites(pool, req.params.id);
  const assignee = await pool.request()
    .input('userId', sql.Int, req.body.responsableId)
    .query(`
      SELECT TOP 1 u.id
      FROM dbo.vw_UserSummary u
      INNER JOIN dbo.vw_ActiveUserRole ar ON ar.utilisateurId = u.id
      WHERE u.id = @userId AND u.estActif = 1
        AND ar.code IN ('agent_administration', 'agent_marketing')
    `);

  if (!assignee.recordset[0]) {
    throw new HttpError(422, 'Le responsable doit etre un agent administration ou marketing actif');
  }

  const result = await pool.request()
    .input('resolution_id', sql.Int, req.params.id)
    .input('responsable_id', sql.Int, req.body.responsableId)
    .input('created_by_id', sql.Int, req.user.id)
    .input('description', sql.NVarChar(sql.MAX), req.body.description)
    .input('date_debut', sql.DateTime2, req.body.dateDebut || null)
    .input('date_echeance', sql.DateTime2, req.body.dateEcheance || null)
    .execute('dbo.usp_WorkCreate');
  await auditFromRequest(req, 'TRAVAIL_CREATE', { resolutionId: req.params.id, responsableId: req.body.responsableId });
  res.status(201).json({ data: result.recordset[0] });
}));

module.exports = router;