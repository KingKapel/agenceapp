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

const closedStatuses = ['CLOTUREE', 'CLOTUREE_BONNE', 'ARCHIVEE', 'TERMINEE'];

const getEvaluationDetail = async (pool, evaluationId) => {
  const [evaluation, notes, resolution] = await Promise.all([
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT e.evaluation_id AS id, e.date_debut AS dateDebut, e.date_fin AS dateFin,
             e.score_total AS scoreTotal, e.statut, e.created_at AS createdAt,
              a.agence_id AS agenceId, a.nom AS agence, a.code AS codeAgence,
              a.province, a.ville, a.commune, a.quartier, a.latitude, a.longitude
      FROM [EVALUATION] e
      INNER JOIN [AGENCE] a ON a.agence_id = e.agence_id
      WHERE e.evaluation_id = @id
    `),
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT n.note_id AS id, n.valeur, n.commentaire, n.date_saisie AS dateSaisie,
             c.critere_id AS critereId, c.section, c.libelle AS critere, c.localisation,
             c.score_max AS scoreMax, c.poids_max AS poidsMax, c.ordre,
             u.utilisateur_id AS saisieParId, u.nom + ' ' + u.prenom AS saisiePar
      FROM [NOTE] n
      INNER JOIN [CRITERE] c ON c.critere_id = n.critere_id
      LEFT JOIN [UTILISATEUR] u ON u.utilisateur_id = n.saisie_par_id
      WHERE n.evaluation_id = @id
      ORDER BY c.section ASC, c.ordre ASC, c.critere_id ASC
    `),
    pool.request().input('id', sql.Int, evaluationId).query(`
      SELECT r.resolution_id AS id, r.description, r.date_adoption AS dateAdoption,
             r.statut, r.created_at AS createdAt
      FROM [RESOLUTION] r
      WHERE r.evaluation_id = @id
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
    SELECT e.evaluation_id AS id, e.date_debut AS dateDebut, e.date_fin AS dateFin,
           e.score_total AS scoreTotal, e.statut, e.created_at AS createdAt,
          a.nom AS agence, a.code AS codeAgence, a.ville, a.commune,
           COUNT(n.note_id) AS notesSaisies
    FROM [EVALUATION] e
    INNER JOIN [AGENCE] a ON a.agence_id = e.agence_id
    LEFT JOIN [NOTE] n ON n.evaluation_id = e.evaluation_id
    GROUP BY e.evaluation_id, e.date_debut, e.date_fin, e.score_total, e.statut, e.created_at, a.nom, a.code, a.ville, a.commune
    ORDER BY e.created_at DESC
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
    .input('agenceId', sql.Int, req.body.agenceId)
    .query(`
      INSERT INTO [EVALUATION] (agence_id)
      OUTPUT inserted.evaluation_id AS id, inserted.agence_id AS agenceId, inserted.statut, inserted.created_at AS createdAt
      VALUES (@agenceId)
    `);

  await auditFromRequest(req, 'EVALUATION_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.post('/:id/notes', requirePermission('Note', 'create'), validate(idParams, 'params'), validate(noteSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const evaluation = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT statut FROM [EVALUATION] WHERE evaluation_id = @id');

  const current = evaluation.recordset[0];
  if (!current) throw new HttpError(404, 'Evaluation introuvable');
  if (closedStatuses.includes(current.statut)) {
    throw new HttpError(409, 'Evaluation deja cloturee');
  }

  const existing = await pool.request()
    .input('evaluationId', sql.Int, req.params.id)
    .input('critereId', sql.Int, req.body.critereId)
    .query('SELECT note_id AS id, saisie_par_id AS saisieParId FROM [NOTE] WHERE evaluation_id = @evaluationId AND critere_id = @critereId');

  if (existing.recordset[0] && existing.recordset[0].saisieParId !== req.user.id) {
    throw new HttpError(403, 'Seul auteur de la note peut la modifier');
  }

  const result = await pool.request()
    .input('evaluationId', sql.Int, req.params.id)
    .input('critereId', sql.Int, req.body.critereId)
    .input('valeur', sql.Decimal(5, 2), req.body.valeur)
    .input('commentaire', sql.NVarChar(sql.MAX), req.body.commentaire || null)
    .input('userId', sql.Int, req.user.id)
    .query(`
      MERGE [NOTE] AS target
      USING (SELECT @evaluationId AS evaluation_id, @critereId AS critere_id) AS source
      ON target.evaluation_id = source.evaluation_id AND target.critere_id = source.critere_id
      WHEN MATCHED THEN
        UPDATE SET valeur = @valeur, commentaire = @commentaire, date_saisie = SYSUTCDATETIME()
      WHEN NOT MATCHED THEN
        INSERT (evaluation_id, critere_id, valeur, commentaire, saisie_par_id)
        VALUES (@evaluationId, @critereId, @valeur, @commentaire, @userId)
      OUTPUT inserted.note_id AS id, inserted.valeur, inserted.commentaire, inserted.date_saisie AS dateSaisie;
    `);

  await auditFromRequest(req, 'NOTE_SAVE', { evaluationId: req.params.id, critereId: req.body.critereId });
  res.json({ data: result.recordset[0] });
}));

router.post('/:id/cloturer', requirePermission('Evaluation', 'close'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();

  const missing = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query(`
      SELECT COUNT(*) AS totalCriteres,
             SUM(CASE WHEN n.note_id IS NULL THEN 1 ELSE 0 END) AS notesManquantes
      FROM [CRITERE] c
      LEFT JOIN [NOTE] n ON n.critere_id = c.critere_id AND n.evaluation_id = @id
      WHERE c.est_actif = 1
    `);

  if ((missing.recordset[0]?.notesManquantes || 0) > 0) {
    throw new HttpError(422, 'Toutes les notes des criteres actifs doivent etre saisies');
  }

  const scoreResult = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query(`
      SELECT CAST(
        (SUM((n.valeur / NULLIF(c.score_max, 0)) * c.poids_max) / NULLIF(SUM(c.poids_max), 0)) * 100
        AS DECIMAL(5,2)
      ) AS score
      FROM [NOTE] n
      INNER JOIN [CRITERE] c ON c.critere_id = n.critere_id
      WHERE n.evaluation_id = @id AND c.est_actif = 1
    `);

  const score = Number(scoreResult.recordset[0]?.score || 0);
  const thresholdResult = await pool.request().query(`
    SELECT TOP 1 TRY_CAST(valeur AS DECIMAL(5,2)) AS seuil
    FROM [PARAMETRE_SYSTEME]
    WHERE cle = 'seuil_conformite'
  `);
  const threshold = Number(thresholdResult.recordset[0]?.seuil || 50);

  let resolution = null;
  if (score >= threshold) {
    await pool.request()
      .input('id', sql.Int, req.params.id)
      .input('score', sql.Decimal(5, 2), score)
      .query(`
        UPDATE [EVALUATION]
        SET score_total = @score, statut = 'CLOTUREE_BONNE', date_fin = SYSUTCDATETIME()
        WHERE evaluation_id = @id
      `);
  } else {
    const result = await pool.request()
      .input('id', sql.Int, req.params.id)
      .input('score', sql.Decimal(5, 2), score)
      .input('description', sql.NVarChar(sql.MAX), `Resolution corrective generee automatiquement pour score ${score}%`)
      .query(`
        UPDATE [EVALUATION]
        SET score_total = @score, statut = 'MAUVAISE_AGENCE'
        WHERE evaluation_id = @id;

        IF NOT EXISTS (SELECT 1 FROM [RESOLUTION] WHERE evaluation_id = @id)
        BEGIN
          INSERT INTO [RESOLUTION] (evaluation_id, description)
          VALUES (@id, @description);
        END;

        SELECT resolution_id AS id, description, statut, created_at AS createdAt
        FROM [RESOLUTION]
        WHERE evaluation_id = @id;
      `);
    resolution = result.recordset[0];

    await pool.request()
      .input('evaluationId', sql.Int, req.params.id)
      .input('sujet', sql.NVarChar(255), 'Evaluation sous le seuil')
      .input('message', sql.NVarChar(sql.MAX), `Une resolution est ouverte pour l'evaluation #${req.params.id}.`)
      .query(`
        INSERT INTO [NOTIFICATION] (utilisateur_id, evaluation_id, sujet, message)
        SELECT DISTINCT u.utilisateur_id, @evaluationId, @sujet, @message
        FROM [UTILISATEUR] u
        INNER JOIN [ATTRIBUTION_ROLE] ar ON ar.utilisateur_id = u.utilisateur_id
        INNER JOIN [ROLE] r ON r.role_id = ar.role_id
        WHERE u.est_actif = 1
          AND ar.est_actif = 1
          AND ar.date_debut <= SYSUTCDATETIME()
          AND (ar.date_fin IS NULL OR ar.date_fin >= SYSUTCDATETIME())
          AND r.code IN ('admin_systeme', 'agent_marketing', 'agent_administration', 'membre_direction')
      `);
  }

  await auditFromRequest(req, 'EVALUATION_CLOSE', { evaluationId: req.params.id, score, threshold });
  const data = await getEvaluationDetail(pool, req.params.id);
  data.resolution = resolution || data.resolution;
  res.json({ data });
}));

module.exports = router;