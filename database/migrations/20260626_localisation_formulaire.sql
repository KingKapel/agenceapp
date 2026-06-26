-- Migration non destructive : localisation des agences + formulaire Excel Monitoring Branch
USE [QUALITEAGENCEBD];
GO

IF COL_LENGTH('AGENCE', 'province') IS NULL ALTER TABLE [AGENCE] ADD province NVARCHAR(100) NULL;
IF COL_LENGTH('AGENCE', 'ville') IS NULL ALTER TABLE [AGENCE] ADD ville NVARCHAR(100) NULL;
IF COL_LENGTH('AGENCE', 'commune') IS NULL ALTER TABLE [AGENCE] ADD commune NVARCHAR(100) NULL;
IF COL_LENGTH('AGENCE', 'quartier') IS NULL ALTER TABLE [AGENCE] ADD quartier NVARCHAR(100) NULL;
IF COL_LENGTH('AGENCE', 'latitude') IS NULL ALTER TABLE [AGENCE] ADD latitude DECIMAL(9,6) NULL;
IF COL_LENGTH('AGENCE', 'longitude') IS NULL ALTER TABLE [AGENCE] ADD longitude DECIMAL(9,6) NULL;
GO

IF COL_LENGTH('CRITERE', 'section') IS NULL ALTER TABLE [CRITERE] ADD section NVARCHAR(100) NOT NULL CONSTRAINT df_critere_section DEFAULT N'GENERAL';
IF COL_LENGTH('CRITERE', 'localisation') IS NULL ALTER TABLE [CRITERE] ADD localisation NVARCHAR(100) NOT NULL CONSTRAINT df_critere_localisation DEFAULT N'GENERAL';
IF COL_LENGTH('CRITERE', 'score_max') IS NULL ALTER TABLE [CRITERE] ADD score_max DECIMAL(5,2) NOT NULL CONSTRAINT df_critere_score_max DEFAULT 2.00;
IF COL_LENGTH('CRITERE', 'ordre') IS NULL ALTER TABLE [CRITERE] ADD ordre INT NULL;
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'ck_note_valeur')
BEGIN
    ALTER TABLE [NOTE] DROP CONSTRAINT ck_note_valeur;
END;
ALTER TABLE [NOTE] WITH NOCHECK ADD CONSTRAINT ck_note_valeur CHECK (valeur >= 0 AND valeur <= 2);
GO

UPDATE [CRITERE]
SET est_actif = 0
WHERE section = N'GENERAL';
GO

MERGE [CRITERE] AS target
USING (VALUES
(N'VISIBILITE INTERNE', N'Mission', N'CRO', 2.00, 1.00, 1),
(N'VISIBILITE INTERNE', N'Vision', N'CRO', 2.00, 1.00, 2),
(N'VISIBILITE INTERNE', N'Transparence', N'SALLE BANCAIRE', 2.00, 1.00, 3),
(N'VISIBILITE INTERNE', N'Service client', N'SALLE BANCAIRE', 2.00, 1.00, 4),
(N'VISIBILITE INTERNE', N'Engagement discrimination', N'SALLE BANCAIRE', 2.00, 1.00, 5),
(N'VISIBILITE INTERNE', N'SMS ALERT', N'SALLE BANCAIRE', 2.00, 1.00, 6),
(N'VISIBILITE INTERNE', N'FINCA EXPRESS', N'SALLE BANCAIRE', 2.00, 1.00, 7),
(N'VISIBILITE INTERNE', N'FINCA Mobile', N'SALLE BANCAIRE', 2.00, 1.00, 8),
(N'VISIBILITE INTERNE', N'Pratiques prohibees', N'CRO', 2.00, 1.00, 9),
(N'VISIBILITE INTERNE', N'Charte clientele', N'SALLE BANCAIRE', 2.00, 1.00, 10),
(N'VISIBILITE INTERNE', N'Charte personnel', N'SUPERVISEUR', 2.00, 1.00, 11),
(N'VISIBILITE INTERNE', N'Nos valeurs', N'CRO', 2.00, 1.00, 12),
(N'VISIBILITE INTERNE', N'CLICK', N'SALLE BANCAIRE', 2.00, 1.00, 13),
(N'VISIBILITE INTERNE', N'FINCA SANTE', N'SALLE BANCAIRE', 2.00, 1.00, 14),
(N'VISIBILITE INTERNE', N'REGIDESO', N'SALLE BANCAIRE', 2.00, 1.00, 15),
(N'VISIBILITE INTERNE', N'VISA', N'SALLE BANCAIRE', 2.00, 1.00, 16),
(N'VISIBILITE EXTERNE', N'ENSEIGNE lumineuse', N'ENTREE', 2.00, 1.00, 17),
(N'VISIBILITE EXTERNE', N'Panneau signalisation', N'EXTERIEUR', 2.00, 1.00, 18),
(N'VISIBILITE EXTERNE', N'TOTEM', N'EXTERIEUR', 2.00, 1.00, 19),
(N'VISIBILITE EXTERNE', N'Panneaux produits', N'FACADE', 2.00, 1.00, 20),
(N'VISIBILITE EXTERNE', N'Heure ouverture', N'ENTREE', 2.00, 1.00, 21),
(N'ETAT GENERAL', N'Peinture interieure', N'INTERIEUR', 2.00, 1.00, 22),
(N'ETAT GENERAL', N'Peinture exterieure', N'EXTERIEUR', 2.00, 1.00, 23),
(N'ETAT GENERAL', N'Salle bancaire', N'INTERIEUR', 2.00, 1.00, 24),
(N'ETAT GENERAL', N'Guichet', N'INTERIEUR', 2.00, 1.00, 25),
(N'ETAT GENERAL', N'Bureau BO', N'INTERIEUR', 2.00, 1.00, 26),
(N'ETAT GENERAL', N'Salon VIP', N'INTERIEUR', 2.00, 1.00, 27),
(N'ETAT GENERAL', N'Sieges clients', N'INTERIEUR', 2.00, 1.00, 28),
(N'ETAT GENERAL', N'Agent securite', N'INTERIEUR', 2.00, 1.00, 29),
(N'ETAT GENERAL', N'Toilettes clients', N'INTERIEUR', 2.00, 1.00, 30),
(N'ETAT GENERAL', N'Toilettes staff', N'INTERIEUR', 2.00, 1.00, 31),
(N'ETAT GENERAL', N'Cour branche', N'EXTERIEUR', 2.00, 1.00, 32)
) AS source(section, libelle, localisation, score_max, poids_max, ordre)
ON target.section = source.section AND target.libelle = source.libelle AND target.localisation = source.localisation
WHEN MATCHED THEN
    UPDATE SET score_max = source.score_max, poids_max = source.poids_max, ordre = source.ordre, est_actif = 1
WHEN NOT MATCHED THEN
    INSERT (section, libelle, localisation, score_max, poids_max, ordre, est_actif)
    VALUES (source.section, source.libelle, source.localisation, source.score_max, source.poids_max, source.ordre, 1);
GO

IF NOT EXISTS (SELECT 1 FROM [PARAMETRE_SYSTEME] WHERE cle = 'formulaire_reference')
BEGIN
    INSERT INTO [PARAMETRE_SYSTEME] (cle, valeur, description)
    VALUES ('formulaire_reference', 'Formulaire_Monitoring Branch.xlsx', 'Fichier Excel source du referentiel des items d''evaluation');
END;
GO