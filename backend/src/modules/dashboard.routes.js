const express = require('express');
const { getPool } = require('../config/db');
const { asyncHandler } = require('../utils/async-handler');

const router = express.Router();

router.get('/', asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [counts, evaluations, rankings, works] = await Promise.all([
    pool.request().query(`
      SELECT
        (SELECT COUNT(*) FROM [AGENCE] WHERE est_actif = 1) AS agences,
        (SELECT COUNT(*) FROM [EVALUATION]) AS evaluations,
        (SELECT COUNT(*) FROM [RESOLUTION] WHERE statut IN ('EN_ATTENTE', 'APPROUVEE', 'EXECUTEE')) AS resolutionsOuvertes,
        (SELECT COUNT(*) FROM [TRAVAIL] WHERE statut IN ('EN_ATTENTE', 'EN_COURS', 'TERMINE')) AS travauxOuverts
    `),
    pool.request().query(`
      SELECT TOP 8 e.evaluation_id AS id, e.score_total AS score, e.statut, e.created_at,
             a.nom AS agence, a.code AS codeAgence
      FROM [EVALUATION] e
      INNER JOIN [AGENCE] a ON a.agence_id = e.agence_id
      ORDER BY e.created_at DESC
    `),
    pool.request().query(`
      SELECT TOP 10 a.agence_id AS id, a.nom, a.code,
              a.province, a.ville, a.commune,
             MAX(e.score_total) AS meilleurScore,
             MAX(e.created_at) AS derniereEvaluation
      FROM [AGENCE] a
      LEFT JOIN [EVALUATION] e ON e.agence_id = a.agence_id
      WHERE a.est_actif = 1
      GROUP BY a.agence_id, a.nom, a.code, a.province, a.ville, a.commune
      ORDER BY meilleurScore DESC, a.nom ASC
    `),
    pool.request().query(`
      SELECT TOP 8 t.travail_id AS id, t.description, t.statut, t.date_echeance AS dateEcheance,
             u.nom + ' ' + u.prenom AS responsable
      FROM [TRAVAIL] t
      INNER JOIN [UTILISATEUR] u ON u.utilisateur_id = t.responsable_id
      ORDER BY COALESCE(t.date_echeance, t.created_at) ASC
    `)
  ]);

  res.json({
    stats: counts.recordset[0],
    evaluations: evaluations.recordset,
    rankings: rankings.recordset,
    works: works.recordset
  });
}));

module.exports = router;