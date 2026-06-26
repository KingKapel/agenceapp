const express = require('express');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { auditFromRequest } = require('../utils/audit');

const router = express.Router();

const idParams = z.object({ id: z.coerce.number().int().positive() });
const criteriaSchema = z.object({
  section: z.string().min(2).max(100),
  libelle: z.string().min(3).max(255),
  localisation: z.string().min(2).max(100),
  scoreMax: z.coerce.number().positive().max(100).default(2),
  poidsMax: z.coerce.number().positive().max(100).default(1),
  ordre: z.coerce.number().int().positive().optional().nullable()
});

router.get('/', requirePermission('Critere', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
    SELECT critere_id AS id, section, libelle, localisation,
           score_max AS scoreMax, poids_max AS poidsMax, ordre, created_at AS createdAt
    FROM [CRITERE]
    WHERE est_actif = 1
    ORDER BY section ASC, ordre ASC, critere_id ASC
  `);
  res.json({ data: result.recordset });
}));

router.post('/', requirePermission('Critere', 'create'), validate(criteriaSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('section', sql.NVarChar(100), req.body.section)
    .input('libelle', sql.NVarChar(255), req.body.libelle)
    .input('localisation', sql.NVarChar(100), req.body.localisation)
    .input('scoreMax', sql.Decimal(5, 2), req.body.scoreMax)
    .input('poidsMax', sql.Decimal(5, 2), req.body.poidsMax)
    .input('ordre', sql.Int, req.body.ordre || null)
    .query(`
      INSERT INTO [CRITERE] (section, libelle, localisation, score_max, poids_max, ordre)
      OUTPUT inserted.critere_id AS id, inserted.section, inserted.libelle, inserted.localisation,
             inserted.score_max AS scoreMax, inserted.poids_max AS poidsMax, inserted.ordre
      VALUES (@section, @libelle, @localisation, @scoreMax, @poidsMax, @ordre)
    `);
  await auditFromRequest(req, 'CRITERE_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.put('/:id', requirePermission('Critere', 'update'), validate(idParams, 'params'), validate(criteriaSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .input('section', sql.NVarChar(100), req.body.section)
    .input('libelle', sql.NVarChar(255), req.body.libelle)
    .input('localisation', sql.NVarChar(100), req.body.localisation)
    .input('scoreMax', sql.Decimal(5, 2), req.body.scoreMax)
    .input('poidsMax', sql.Decimal(5, 2), req.body.poidsMax)
    .input('ordre', sql.Int, req.body.ordre || null)
    .query(`
      UPDATE [CRITERE]
      SET section = @section, libelle = @libelle, localisation = @localisation,
          score_max = @scoreMax, poids_max = @poidsMax, ordre = @ordre
      OUTPUT inserted.critere_id AS id, inserted.section, inserted.libelle, inserted.localisation,
             inserted.score_max AS scoreMax, inserted.poids_max AS poidsMax, inserted.ordre
      WHERE critere_id = @id
    `);
  await auditFromRequest(req, 'CRITERE_UPDATE', { id: req.params.id });
  res.json({ data: result.recordset[0] });
}));

module.exports = router;