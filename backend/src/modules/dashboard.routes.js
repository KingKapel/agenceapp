const express = require('express');
const { getPool } = require('../config/db');
const { asyncHandler } = require('../utils/async-handler');

const router = express.Router();

router.get('/', asyncHandler(async (req, res) => {
  const pool = await getPool();
  const [counts, evaluations, rankings, works] = await Promise.all([
    pool.request().query(`
      SELECT agences, evaluations, resolutionsOuvertes, travauxOuverts
      FROM dbo.vw_DashboardStats
    `),
    pool.request().query(`
      SELECT TOP 8 id, scoreTotal AS score, statut, createdAt, agence, codeAgence
      FROM dbo.vw_EvaluationSummary
      ORDER BY createdAt DESC
    `),
    pool.request().query(`
      SELECT TOP 10 id, nom, code, province, ville, commune,
             dernierScore, dernierStatut, derniereEvaluation
      FROM dbo.vw_AgenceSummary
      ORDER BY
        CASE WHEN dernierScore IS NULL THEN 1 ELSE 0 END,
        dernierScore DESC,
        derniereEvaluation DESC,
        nom ASC
    `),
    pool.request().query(`
      SELECT TOP 8 id, description, statut, dateEcheance, responsable
      FROM dbo.vw_WorkSummary
      ORDER BY COALESCE(dateEcheance, createdAt) ASC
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