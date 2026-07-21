const PDFDocument = require('pdfkit');
const { sql } = require('../config/db');

const loadResolutionReport = async (pool, resolutionId) => {
  const [summary, points] = await Promise.all([
    pool.request()
      .input('id', sql.Int, resolutionId)
      .query(`
        SELECT r.id, r.description, r.statut AS statutResolution,
               r.createdAt, r.dateAdoption,
           e.id AS evaluationId, e.scoreTotal,
           e.statut AS statutEvaluation, e.dateFin,
           e.agence, e.codeAgence, e.province, e.ville,
           e.commune, e.quartier
        FROM dbo.vw_ResolutionSummary r
         INNER JOIN dbo.vw_EvaluationSummary e ON e.id = r.evaluationId
        WHERE r.id = @id
      `),
    pool.request()
      .input('id', sql.Int, resolutionId)
      .query(`
        SELECT section, critere, localisation, scoreMax, poidsMax,
               valeur, commentaire, dateSaisie, saisiePar
        FROM dbo.vw_ResolutionPointNegatif
        WHERE resolutionId = @id
        ORDER BY valeur ASC, section ASC, critere ASC
      `)
  ]);

  const data = summary.recordset[0];
  if (!data) return null;
  data.pointsNegatifs = points.recordset;
  return data;
};

const createResolutionReportPdf = (report) => new Promise((resolve, reject) => {
  const doc = new PDFDocument({ margin: 42, size: 'A4' });
  const chunks = [];

  doc.on('data', (chunk) => chunks.push(chunk));
  doc.on('end', () => resolve(Buffer.concat(chunks)));
  doc.on('error', reject);

  doc.fontSize(18).text('Resolva - Rapport du comite', { align: 'center' });
  doc.moveDown(0.8);
  doc.fontSize(11);
  doc.text(`Agence: ${report.agence} (${report.codeAgence})`);
  doc.text(`Evaluation: #${report.evaluationId}`);
  doc.text(`Score: ${Number(report.scoreTotal || 0).toFixed(2)}%`);
  doc.text(`Statut: ${report.statutEvaluation}`);
  doc.text(`Date de classement: ${report.dateFin ? new Date(report.dateFin).toLocaleString('fr-FR') : '-'}`);
  doc.moveDown();
  doc.fontSize(13).text('Objet du comite', { underline: true });
  doc.fontSize(10).text(report.description || 'Resolution corrective ouverte automatiquement.');
  doc.moveDown();
  doc.fontSize(13).text('Points avec mauvaises notes', { underline: true });

  if (report.pointsNegatifs.length === 0) {
    doc.moveDown(0.5).fontSize(10).text('Aucun point negatif identifie.');
  } else {
    for (const [index, point] of report.pointsNegatifs.entries()) {
      doc.moveDown(0.6);
      doc.fontSize(11).text(`${index + 1}. ${point.section} - ${point.critere}`, { continued: false });
      doc.fontSize(10)
        .text(`Localisation: ${point.localisation || '-'}`)
        .text(`Note: ${point.valeur}/${point.scoreMax} | Poids: ${point.poidsMax}`)
        .text(`Observation: ${point.commentaire || '-'}`)
        .text(`Saisie par: ${point.saisiePar || '-'}`);
    }
  }

  doc.moveDown();
  doc.fontSize(9).fillColor('#637381')
    .text('Ce rapport est genere automatiquement pour appuyer les avis du comite et la planification des actions correctives.');
  doc.end();
});

module.exports = { createResolutionReportPdf, loadResolutionReport };