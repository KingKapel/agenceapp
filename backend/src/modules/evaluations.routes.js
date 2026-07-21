const express = require('express');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { HttpError } = require('../utils/http-error');
const { auditFromRequest } = require('../utils/audit');

const router = express.Router();

const idParams = z.object({ id: z.coerce.number().int().positive() });
const createEvaluationSchema = z.object({ agenceId: z.coerce.number().int().positive() });
const noteSchema = z.object({
  critereId: z.coerce.number().int().positive(),
  valeur: z.coerce.number().min(0).max(2),
  commentaire: z.string().max(2000).optional().nullable()
});

const closedStatuses = ['CLOTUREE', 'CLOTUREE_BONNE', 'MAUVAISE_AGENCE', 'ARCHIVEE', 'TERMINEE'];

const getEvaluationDetail = async (pool, evaluationId) => {
  const [evaluation, notes, resolution] = await Promise.all([
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT id, dateDebut, dateFin, scoreTotal, statut, createdAt,
             agenceId, agence, codeAgence, province, ville, commune, quartier, latitude, longitude
      FROM dbo.vw_EvaluationSummary
      WHERE id = @id
    `),
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT id, valeur, commentaire, dateSaisie,
             critereId, section, critere, localisation,
             scoreMax, poidsMax, ordre, saisieParId, saisiePar
      FROM dbo.vw_EvaluationNoteDetail
      WHERE evaluationId = @id
      ORDER BY section ASC, ordre ASC, critereId ASC
    `),
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT id, description, dateAdoption, statut, createdAt
      FROM dbo.vw_EvaluationResolution
      WHERE evaluationId = @id
    `)
  ]);

  const data = evaluation.recordset[0];
  if (!data) return null;
  data.notes = notes.recordset;
  data.resolution = resolution.recordset[0] || null;
  return data;
};

router.get('/', requirePermission('Evaluation', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT id, dateDebut, dateFin, scoreTotal, statut, createdAt,
           agence, codeAgence, ville, commune, notesSaisies
    FROM dbo.vw_EvaluationSummary
    ORDER BY createdAt DESC
  `);

  res.json({ data: result.recordset });
}));

router.get('/:id', requirePermission('Evaluation', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const data = await getEvaluationDetail(pool, req.params.id);
  if (!data) throw new HttpError(404, 'Evaluation introuvable');
  res.json({ data });
}));

router.post('/', requirePermission('Evaluation', 'create'), validate(createEvaluationSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('agence_id', sql.Int, req.body.agenceId)
    .execute('dbo.usp_EvaluationCreate');

  await auditFromRequest(req, 'EVALUATION_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/notes', requirePermission('Note', 'create'), validate(idParams, 'params'), validate(noteSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const evaluation = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT statut FROM dbo.vw_EvaluationSummary WHERE id = @id');

  const current = evaluation.recordset[0];
  if (!current) throw new HttpError(404, 'Evaluation introuvable');
  if (closedStatuses.includes(current.statut)) {
    throw new HttpError(409, 'Evaluation deja cloturee');
  }

  const existing = await pool.request()
    .input('evaluationId', sql.Int, req.params.id)
    .input('critereId', sql.Int, req.body.critereId)
    .query('SELECT id, saisieParId FROM dbo.vw_EvaluationNoteDetail WHERE evaluationId = @evaluationId AND critereId = @critereId');

  if (existing.recordset[0] && existing.recordset[0].saisieParId !== req.user.id) {
    throw new HttpError(403, 'Seul auteur de la note peut la modifier');
  }

  const result = await pool.request()
    .input('evaluation_id', sql.Int, req.params.id)
    .input('critere_id', sql.Int, req.body.critereId)
    .input('valeur', sql.Decimal(5, 2), req.body.valeur)
    .input('commentaire', sql.NVarChar(sql.MAX), req.body.commentaire || null)
    .input('user_id', sql.Int, req.user.id)
    .execute('dbo.usp_NoteSave');

  await auditFromRequest(req, 'NOTE_SAVE', { evaluationId: req.params.id, critereId: req.body.critereId });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/cloturer', requirePermission('Evaluation', 'close'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('evaluation_id', sql.Int, req.params.id)
    .execute('dbo.usp_EvaluationClose');
  const outcome = result.recordset[0];

  if (!outcome?.success) {
    if (outcome?.errorCode === 'NOT_FOUND') throw new HttpError(404, 'Evaluation introuvable');
    if (outcome?.errorCode === 'MISSING_NOTES') {
      throw new HttpError(422, 'Toutes les notes des criteres actifs doivent etre saisies');
    }
  }

  const score = Number(outcome?.score || 0);
  const threshold = Number(outcome?.threshold || 50);
  await auditFromRequest(req, 'EVALUATION_CLOSE', { evaluationId: req.params.id, score, threshold });
  const data = await getEvaluationDetail(pool, req.params.id);
  res.json({ data });
}));

module.exports = router;