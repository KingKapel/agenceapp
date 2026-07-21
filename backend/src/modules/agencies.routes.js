const express = require('express');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { z } = require('zod');
const { getPool, sql } = require('../config/db');
const { requirePermission } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { asyncHandler } = require('../utils/async-handler');
const { auditFromRequest } = require('../utils/audit');
const { env } = require('../config/env');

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
    SELECT id, nom, code, adresse, telephone,
           province, ville, commune, quartier, latitude, longitude,
           createdAt, dernierScore, dernierStatut
    FROM dbo.vw_AgenceSummary
    ORDER BY nom ASC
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
    .execute('dbo.usp_AgenceSave');

  await auditFromRequest(req, 'AGENCE_CREATE', result.recordset[0]);
  res.status(201).json({ data: result.recordset[0] });
}));

router.put('/:id', requirePermission('Agence', 'update'), validate(idParams, 'params'), validate(agencySchema), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('agence_id', sql.Int, req.params.id)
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
    .execute('dbo.usp_AgenceSave');

  await auditFromRequest(req, 'AGENCE_UPDATE', { id: req.params.id });
  res.json({ data: result.recordset[0] });
}));

router.get('/:id/photos', requirePermission('Agence', 'read'), validate(idParams, 'params'), asyncHandler(async (req, res) => {
  const pool = await getPool();
  const result = await pool.request()
    .input('id', sql.Int, req.params.id)
    .query('SELECT photos_agence_id AS id, nom_fichier AS nomFichier, poids_fichier AS poidsFichier, type_mime AS typeMime, description, image, date_upload AS dateUpload FROM dbo.PHOTOS_AGENCE WHERE agence_id = @id ORDER BY date_upload DESC');
  res.json({ data: result.recordset });
}));

router.post('/:id/photos', requirePermission('Agence', 'update'), validate(idParams, 'params'), upload.single('fichier'), asyncHandler(async (req, res) => {
  if (!req.file) throw new Error('Un fichier image est requis');
  const pool = await getPool();
  const path = `/uploads/${req.file.filename}`;
  const result = await pool.request()
    .input('nom_fichier', sql.NVarChar(255), req.file.originalname)
    .input('poids_fichier', sql.VarChar(50), `${req.file.size}`)
    .input('type_mime', sql.VarChar(50), req.file.mimetype)
    .input('description', sql.NVarChar(sql.MAX), req.body.description || null)
    .input('image', sql.NVarChar(sql.MAX), path)
    .input('agence_id', sql.Int, req.params.id)
    .query(`
      INSERT INTO dbo.PHOTOS_AGENCE (nom_fichier, poids_fichier, type_mime, description, image, agence_id)
      OUTPUT inserted.photos_agence_id AS id, inserted.nom_fichier AS nomFichier, inserted.image AS image, inserted.date_upload AS dateUpload
      VALUES (@nom_fichier, @poids_fichier, @type_mime, @description, @image, @agence_id)
    `);
  await auditFromRequest(req, 'PHOTO_AGENCE_CREATE', { agenceId: req.params.id, photoId: result.recordset[0].id });
  res.status(201).json({ data: result.recordset[0] });
}));

module.exports = router;