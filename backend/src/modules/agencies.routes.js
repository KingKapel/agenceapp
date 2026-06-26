const express = require('express');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { auditFromRequest } = require('../utils/audit');

const router = express.Router();

const idParams = z.object({ id: z.coerce.number().int().positive() });
const agencySchema = z.object({
  nom: z.string().min(2).max(100),
  code: z.string().min(2).max(20),
  adresse: z.string().max(1000).optional().nullable(),
  telephone: z.string().max(30).optional().nullable(),
  province: z.string().max(100).optional().nullable(),
  ville: z.string().max(100).optional().nullable(),
  commune: z.string().max(100).optional().nullable(),
  quartier: z.string().max(100).optional().nullable(),
  latitude: z.coerce.number().min(-90).max(90).optional().nullable(),
  longitude: z.coerce.number().min(-180).max(180).optional().nullable()
});

router.get('/', requirePermission('Agence', 'read'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request().query(`
      SELECT a.agence_id AS id, a.nom, a.code, a.adresse, a.telephone,
        a.province, a.ville, a.commune, a.quartier, a.latitude, a.longitude,
        a.created_at AS createdAt,
           latest.score_total AS dernierScore, latest.statut AS dernierStatut
    FROM [AGENCE] a
    OUTER APPLY (
      SELECT TOP 1 score_total, statut
      FROM [EVALUATION] e
      WHERE e.agence_id = a.agence_id
      ORDER BY e.created_at DESC
    ) latest
    WHERE a.est_actif = 1
    ORDER BY a.nom ASC
  `);

  res.json({ data: result.recordset });
}));

router.post('/', requirePermission('Agence', 'create'), validate(agencySchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('nom', sql.NVarChar(100), req.body.nom)
    .input('code', sql.VarChar(20), req.body.code)
    .input('adresse', sql.NVarChar(sql.MAX), req.body.adresse || null)
    .input('telephone', sql.VarChar(30), req.body.telephone || null)
    .input('province', sql.NVarChar(100), req.body.province || null)
    .input('ville', sql.NVarChar(100), req.body.ville || null)
    .input('commune', sql.NVarChar(100), req.body.commune || null)
    .input('quartier', sql.NVarChar(100), req.body.quartier || null)
    .input('latitude', sql.Decimal(9, 6), req.body.latitude ?? null)
    .input('longitude', sql.Decimal(9, 6), req.body.longitude ?? null)
    .query(`
      INSERT INTO [AGENCE] (nom, code, adresse, telephone, province, ville, commune, quartier, latitude, longitude)
      OUTPUT inserted.agence_id AS id, inserted.nom, inserted.code, inserted.adresse, inserted.telephone,
             inserted.province, inserted.ville, inserted.commune, inserted.quartier, inserted.latitude, inserted.longitude
      VALUES (@nom, @code, @adresse, @telephone, @province, @ville, @commune, @quartier, @latitude, @longitude)
    `);

  await auditFromRequest(req, 'AGENCE_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.put('/:id', requirePermission('Agence', 'update'), validate(idParams, 'params'), validate(agencySchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .input('nom', sql.NVarChar(100), req.body.nom)
    .input('code', sql.VarChar(20), req.body.code)
    .input('adresse', sql.NVarChar(sql.MAX), req.body.adresse || null)
    .input('telephone', sql.VarChar(30), req.body.telephone || null)
    .input('province', sql.NVarChar(100), req.body.province || null)
    .input('ville', sql.NVarChar(100), req.body.ville || null)
    .input('commune', sql.NVarChar(100), req.body.commune || null)
    .input('quartier', sql.NVarChar(100), req.body.quartier || null)
    .input('latitude', sql.Decimal(9, 6), req.body.latitude ?? null)
    .input('longitude', sql.Decimal(9, 6), req.body.longitude ?? null)
    .query(`
      UPDATE [AGENCE]
      SET nom = @nom, code = @code, adresse = @adresse, telephone = @telephone,
          province = @province, ville = @ville, commune = @commune, quartier = @quartier,
          latitude = @latitude, longitude = @longitude
      OUTPUT inserted.agence_id AS id, inserted.nom, inserted.code, inserted.adresse, inserted.telephone,
             inserted.province, inserted.ville, inserted.commune, inserted.quartier, inserted.latitude, inserted.longitude
      WHERE agence_id = @id
    `);

  await auditFromRequest(req, 'AGENCE_UPDATE', { id: req.params.id });
  res.json({ data: result.recordset[0] });
}));

module.exports = router;