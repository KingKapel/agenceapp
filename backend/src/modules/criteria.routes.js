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
    SELECT id, section, libelle, localisation, scoreMax, poidsMax, ordre, createdAt
    FROM dbo.vw_CritereActive
    ORDER BY section ASC, ordre ASC, id ASC
  `);
  res.json({ data: result.recordset });
}));

router.post('/', requirePermission('Critere', 'create'), validate(criteriaSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('section', sql.NVarChar(100), req.body.section)
    .input('libelle', sql.NVarChar(255), req.body.libelle)
    .input('localisation', sql.NVarChar(100), req.body.localisation)
    .input('score_max', sql.Decimal(5, 2), req.body.scoreMax)
    .input('poids_max', sql.Decimal(5, 2), req.body.poidsMax)
    .input('ordre', sql.Int, req.body.ordre || null)
    .execute('dbo.usp_CritereSave');
  await auditFromRequest(req, 'CRITERE_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.put('/:id', requirePermission('Critere', 'update'), validate(idParams, 'params'), validate(criteriaSchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('critere_id', sql.Int, req.params.id)
    .input('section', sql.NVarChar(100), req.body.section)
    .input('libelle', sql.NVarChar(255), req.body.libelle)
    .input('localisation', sql.NVarChar(100), req.body.localisation)
    .input('score_max', sql.Decimal(5, 2), req.body.scoreMax)
    .input('poids_max', sql.Decimal(5, 2), req.body.poidsMax)
    .input('ordre', sql.Int, req.body.ordre || null)
    .execute('dbo.usp_CritereSave');
  await auditFromRequest(req, 'CRITERE_UPDATE', { id: req.params.id });
  res.json({ data: result.recordset[0] });
}));

module.exports = router;