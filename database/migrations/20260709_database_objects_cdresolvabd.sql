-- Migration non destructive : objets metier SQL pour CDRESOLVABD
-- A executer sur la base CDRESOLVABD.
USE [CDRESOLVABD];
GO

CREATE OR ALTER FUNCTION dbo.fn_EvaluationScore (@evaluation_id INT)
RETURNS DECIMAL(5,2)
AS
BEGIN
    DECLARE @score DECIMAL(5,2);

    SELECT @score = CAST(COALESCE(
        (SUM((COALESCE(n.valeur, 0) / NULLIF(c.score_max, 0)) * c.poids_max) / NULLIF(SUM(c.poids_max), 0)) * 100,
        0
    ) AS DECIMAL(5,2))
    FROM dbo.CRITERE c
    LEFT JOIN dbo.NOTE n ON n.critere_id = c.critere_id AND n.evaluation_id = @evaluation_id
    WHERE c.est_actif = 1;

    RETURN COALESCE(@score, 0);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_EvaluationMissingNotes (@evaluation_id INT)
RETURNS INT
AS
BEGIN
    DECLARE @missing INT;

    SELECT @missing = COUNT(1)
    FROM dbo.CRITERE c
    LEFT JOIN dbo.NOTE n ON n.critere_id = c.critere_id AND n.evaluation_id = @evaluation_id
    WHERE c.est_actif = 1
      AND n.note_id IS NULL;

    RETURN COALESCE(@missing, 0);
END;
GO

CREATE OR ALTER VIEW dbo.vw_ActiveUserRole
AS
SELECT ar.attribution_role_id AS attributionId,
       ar.utilisateur_id AS utilisateurId,
       r.role_id AS id,
       r.code,
       r.nom,
       ar.date_debut AS dateDebut,
       ar.date_fin AS dateFin
FROM dbo.ATTRIBUTION_ROLE ar
INNER JOIN dbo.ROLE r ON r.role_id = ar.role_id
WHERE ar.est_actif = 1
  AND ar.date_debut <= SYSUTCDATETIME()
  AND (ar.date_fin IS NULL OR ar.date_fin >= SYSUTCDATETIME());
GO

CREATE OR ALTER VIEW dbo.vw_UserPermission
AS
SELECT DISTINCT ar.utilisateurId,
       p.permission_id AS id,
       p.nom,
       p.ressource,
       p.action
FROM dbo.PERMISSION p
INNER JOIN dbo.ROLE r ON r.role_id = p.role_id
INNER JOIN dbo.vw_ActiveUserRole ar ON ar.id = r.role_id;
GO

CREATE OR ALTER VIEW dbo.vw_UserSummary
AS
SELECT u.utilisateur_id AS id,
       u.nom,
       u.postnom,
       u.prenom,
       u.contact,
       u.email,
       u.role,
       u.est_actif AS estActif,
       u.session_version AS sessionVersion,
       u.created_at AS createdAt,
       u.updated_at AS updatedAt,
       roles.rolesActifs
FROM dbo.UTILISATEUR u
LEFT JOIN (
    SELECT utilisateurId, STRING_AGG(nom, ', ') AS rolesActifs
    FROM dbo.vw_ActiveUserRole
    GROUP BY utilisateurId
) roles ON roles.utilisateurId = u.utilisateur_id;
GO

CREATE OR ALTER VIEW dbo.vw_EvaluationSummary
AS
SELECT e.evaluation_id AS id,
       e.evaluation_id AS evaluationId,
       e.date_debut AS dateDebut,
       e.date_fin AS dateFin,
       COALESCE(e.score_total, dbo.fn_EvaluationScore(e.evaluation_id)) AS scoreTotal,
       e.statut,
       e.created_at AS createdAt,
       a.agence_id AS agenceId,
       a.nom AS agence,
       a.code AS codeAgence,
       a.province,
       a.ville,
       a.commune,
       a.quartier,
       a.latitude,
       a.longitude,
       COUNT(n.note_id) AS notesSaisies
FROM dbo.EVALUATION e
INNER JOIN dbo.AGENCE a ON a.agence_id = e.agence_id
LEFT JOIN dbo.NOTE n ON n.evaluation_id = e.evaluation_id
GROUP BY e.evaluation_id, e.date_debut, e.date_fin, e.score_total, e.statut, e.created_at,
         a.agence_id, a.nom, a.code, a.province, a.ville, a.commune, a.quartier, a.latitude, a.longitude;
GO

CREATE OR ALTER VIEW dbo.vw_AgenceSummary
AS
SELECT a.agence_id AS id,
       a.nom,
       a.code,
       a.adresse,
       a.telephone,
       a.province,
       a.ville,
       a.commune,
       a.quartier,
       a.latitude,
       a.longitude,
       a.created_at AS createdAt,
       latest.evaluation_id AS derniereEvaluationId,
       COALESCE(latest.score_total, dbo.fn_EvaluationScore(latest.evaluation_id)) AS dernierScore,
       latest.statut AS dernierStatut,
       latest.created_at AS derniereEvaluation
FROM dbo.AGENCE a
OUTER APPLY (
    SELECT TOP 1 e.evaluation_id, e.score_total, e.statut, e.created_at
    FROM dbo.EVALUATION e
    WHERE e.agence_id = a.agence_id
    ORDER BY e.created_at DESC
) latest
WHERE a.est_actif = 1;
GO

CREATE OR ALTER VIEW dbo.vw_ResolutionSummary
AS
SELECT r.resolution_id AS id,
       r.resolution_id AS resolutionId,
       r.description,
       r.date_adoption AS dateAdoption,
       r.statut,
       r.created_at AS createdAt,
       e.evaluation_id AS evaluationId,
       e.score_total AS scoreTotal,
       a.nom AS agence,
       a.code AS codeAgence,
       COUNT(DISTINCT av.avis_id) AS nbAvis,
       COUNT(DISTINCT t.travail_id) AS nbTravaux,
       COUNT(DISTINCT CASE WHEN n.valeur < c.score_max THEN n.note_id END) AS nbPointsNegatifs
FROM dbo.RESOLUTION r
INNER JOIN dbo.EVALUATION e ON e.evaluation_id = r.evaluation_id
INNER JOIN dbo.AGENCE a ON a.agence_id = e.agence_id
LEFT JOIN dbo.AVIS av ON av.resolution_id = r.resolution_id
LEFT JOIN dbo.TRAVAIL t ON t.resolution_id = r.resolution_id
LEFT JOIN dbo.NOTE n ON n.evaluation_id = e.evaluation_id
LEFT JOIN dbo.CRITERE c ON c.critere_id = n.critere_id AND c.est_actif = 1
GROUP BY r.resolution_id, r.description, r.date_adoption, r.statut, r.created_at,
         e.evaluation_id, e.score_total, a.nom, a.code;
GO

CREATE OR ALTER VIEW dbo.vw_ResolutionPointNegatif
AS
SELECT r.resolution_id AS resolutionId,
       c.section,
       c.libelle AS critere,
       c.localisation,
       c.score_max AS scoreMax,
       c.poids_max AS poidsMax,
       n.valeur,
       n.commentaire,
       n.date_saisie AS dateSaisie,
       u.nom + ' ' + u.prenom AS saisiePar
FROM dbo.RESOLUTION r
INNER JOIN dbo.NOTE n ON n.evaluation_id = r.evaluation_id
INNER JOIN dbo.CRITERE c ON c.critere_id = n.critere_id
LEFT JOIN dbo.UTILISATEUR u ON u.utilisateur_id = n.saisie_par_id
WHERE c.est_actif = 1
  AND n.valeur < c.score_max;
GO

CREATE OR ALTER VIEW dbo.vw_WorkSummary
AS
SELECT t.travail_id AS id,
       t.description,
       t.commentaire_avancement AS commentaireAvancement,
       t.date_debut AS dateDebut,
       t.date_echeance AS dateEcheance,
       t.statut,
       t.created_at AS createdAt,
       t.responsable_id AS responsableId,
       u.nom + ' ' + u.prenom AS responsable,
       r.resolution_id AS resolutionId,
       a.nom AS agence,
       a.code AS codeAgence
FROM dbo.TRAVAIL t
INNER JOIN dbo.UTILISATEUR u ON u.utilisateur_id = t.responsable_id
INNER JOIN dbo.RESOLUTION r ON r.resolution_id = t.resolution_id
INNER JOIN dbo.EVALUATION e ON e.evaluation_id = r.evaluation_id
INNER JOIN dbo.AGENCE a ON a.agence_id = e.agence_id;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AuditWrite
    @user_id INT = NULL,
    @role_id INT = NULL,
    @action VARCHAR(255),
    @details NVARCHAR(MAX) = NULL,
    @ip VARCHAR(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AUDIT_LOG (utilisateur_id, role_id, action, details, adresse_ip)
    VALUES (@user_id, @role_id, @action, @details, @ip);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_EvaluationCreate
    @agence_id INT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.EVALUATION (agence_id)
    OUTPUT inserted.evaluation_id AS id,
           inserted.agence_id AS agenceId,
           inserted.statut,
           inserted.created_at AS createdAt
    VALUES (@agence_id);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_NoteSave
    @evaluation_id INT,
    @critere_id INT,
    @valeur DECIMAL(5,2),
    @commentaire NVARCHAR(MAX) = NULL,
    @user_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    MERGE dbo.NOTE AS target
    USING (SELECT @evaluation_id AS evaluation_id, @critere_id AS critere_id) AS source
    ON target.evaluation_id = source.evaluation_id AND target.critere_id = source.critere_id
    WHEN MATCHED THEN
        UPDATE SET valeur = @valeur, commentaire = @commentaire, date_saisie = SYSUTCDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (evaluation_id, critere_id, valeur, commentaire, saisie_par_id)
        VALUES (@evaluation_id, @critere_id, @valeur, @commentaire, @user_id)
    OUTPUT inserted.note_id AS id,
           inserted.valeur,
           inserted.commentaire,
           inserted.date_saisie AS dateSaisie;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_EvaluationClose
    @evaluation_id INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.EVALUATION WHERE evaluation_id = @evaluation_id)
    BEGIN
        SELECT CAST(0 AS BIT) AS success,
               CAST('NOT_FOUND' AS VARCHAR(50)) AS errorCode,
               CAST(0 AS INT) AS notesManquantes,
               CAST(NULL AS DECIMAL(5,2)) AS score,
               CAST(NULL AS DECIMAL(5,2)) AS threshold,
               CAST(NULL AS INT) AS resolutionId;
        RETURN;
    END;

    DECLARE @notes_manquantes INT = dbo.fn_EvaluationMissingNotes(@evaluation_id);
    IF @notes_manquantes > 0
    BEGIN
        SELECT CAST(0 AS BIT) AS success,
               CAST('MISSING_NOTES' AS VARCHAR(50)) AS errorCode,
               @notes_manquantes AS notesManquantes,
               CAST(NULL AS DECIMAL(5,2)) AS score,
               CAST(NULL AS DECIMAL(5,2)) AS threshold,
               CAST(NULL AS INT) AS resolutionId;
        RETURN;
    END;

    DECLARE @score DECIMAL(5,2) = dbo.fn_EvaluationScore(@evaluation_id);
    DECLARE @threshold DECIMAL(5,2);
    DECLARE @resolution_id INT = NULL;

    SELECT TOP 1 @threshold = TRY_CAST(valeur AS DECIMAL(5,2))
    FROM dbo.PARAMETRE_SYSTEME
    WHERE cle = 'seuil_conformite';

    SET @threshold = COALESCE(@threshold, 50);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @score >= @threshold
        BEGIN
            UPDATE dbo.EVALUATION
            SET score_total = @score,
                statut = 'CLOTUREE_BONNE',
                date_fin = SYSUTCDATETIME()
            WHERE evaluation_id = @evaluation_id;
        END
        ELSE
        BEGIN
            UPDATE dbo.EVALUATION
            SET score_total = @score,
                statut = 'MAUVAISE_AGENCE',
                date_fin = SYSUTCDATETIME()
            WHERE evaluation_id = @evaluation_id;

            IF NOT EXISTS (SELECT 1 FROM dbo.RESOLUTION WHERE evaluation_id = @evaluation_id)
            BEGIN
                INSERT INTO dbo.RESOLUTION (evaluation_id, description)
                VALUES (
                    @evaluation_id,
                    CONCAT('Comite de resolution ouvert automatiquement: score ', @score, '% sous le seuil de ', @threshold, '%. Rapport des points mal notes disponible pour analyse et plan d''action.')
                );
            END;

            SELECT @resolution_id = resolution_id
            FROM dbo.RESOLUTION
            WHERE evaluation_id = @evaluation_id;

            INSERT INTO dbo.NOTIFICATION (utilisateur_id, evaluation_id, sujet, message)
            SELECT DISTINCT ar.utilisateurId,
                   @evaluation_id,
                   N'Comite requis - evaluation sous le seuil',
                   CONCAT('Evaluation #', @evaluation_id, ': score ', @score, '% sous le seuil ', @threshold, '%. Rapport PDF disponible dans la resolution du comite.')
            FROM dbo.vw_ActiveUserRole ar
            INNER JOIN dbo.UTILISATEUR u ON u.utilisateur_id = ar.utilisateurId
            WHERE u.est_actif = 1
              AND ar.code IN ('agent_marketing', 'agent_administration', 'membre_direction');
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS BIT) AS success,
           CAST(NULL AS VARCHAR(50)) AS errorCode,
           @notes_manquantes AS notesManquantes,
           @score AS score,
           @threshold AS threshold,
           @resolution_id AS resolutionId;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_WorkValidate
    @travail_id INT,
    @valideur_id INT,
    @remarque_finale NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @resolution_id INT;

    SELECT @resolution_id = resolution_id
    FROM dbo.TRAVAIL
    WHERE travail_id = @travail_id;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.VALIDATION WHERE travail_id = @travail_id)
        BEGIN
            UPDATE dbo.VALIDATION
            SET remarque_finale = @remarque_finale,
                valideur_id = @valideur_id,
                date_validation = SYSUTCDATETIME()
            WHERE travail_id = @travail_id;
        END
        ELSE
        BEGIN
            INSERT INTO dbo.VALIDATION (travail_id, valideur_id, remarque_finale)
            VALUES (@travail_id, @valideur_id, @remarque_finale);
        END;

        UPDATE dbo.TRAVAIL
        SET statut = 'VALIDE'
        WHERE travail_id = @travail_id;

        IF @resolution_id IS NOT NULL
           AND NOT EXISTS (
                SELECT 1
                FROM dbo.TRAVAIL
                WHERE resolution_id = @resolution_id AND statut <> 'VALIDE'
           )
        BEGIN
            UPDATE dbo.RESOLUTION
            SET statut = 'CLOTUREE'
            WHERE resolution_id = @resolution_id;

            UPDATE e
            SET statut = 'TERMINEE',
                date_fin = COALESCE(e.date_fin, SYSUTCDATETIME())
            FROM dbo.EVALUATION e
            INNER JOIN dbo.RESOLUTION r ON r.evaluation_id = e.evaluation_id
            WHERE r.resolution_id = @resolution_id;
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT validation_id AS id,
           remarque_finale AS remarqueFinale,
           date_validation AS dateValidation
    FROM dbo.VALIDATION
    WHERE travail_id = @travail_id;
END;
GO

CREATE OR ALTER VIEW dbo.vw_DashboardStats
AS
SELECT (SELECT COUNT(*) FROM dbo.AGENCE WHERE est_actif = 1) AS agences,
       (SELECT COUNT(*) FROM dbo.EVALUATION) AS evaluations,
       (SELECT COUNT(*) FROM dbo.RESOLUTION WHERE statut IN ('EN_ATTENTE', 'APPROUVEE', 'EXECUTEE')) AS resolutionsOuvertes,
       (SELECT COUNT(*) FROM dbo.TRAVAIL WHERE statut IN ('EN_ATTENTE', 'EN_COURS', 'TERMINE')) AS travauxOuverts;
GO

CREATE OR ALTER VIEW dbo.vw_RoleList
AS
SELECT role_id AS id, code, nom, description
FROM dbo.ROLE;
GO

CREATE OR ALTER VIEW dbo.vw_CritereActive
AS
SELECT critere_id AS id,
       section,
       libelle,
       localisation,
       score_max AS scoreMax,
       poids_max AS poidsMax,
       ordre,
       created_at AS createdAt
FROM dbo.CRITERE
WHERE est_actif = 1;
GO

CREATE OR ALTER VIEW dbo.vw_LoginUser
AS
SELECT utilisateur_id AS id,
       email,
       password_hash
FROM dbo.UTILISATEUR
WHERE est_actif = 1;
GO

CREATE OR ALTER VIEW dbo.vw_EvaluationNoteDetail
AS
SELECT n.note_id AS id,
       n.evaluation_id AS evaluationId,
       n.critere_id AS critereId,
       n.saisie_par_id AS saisieParId,
       n.valeur,
       n.commentaire,
       n.date_saisie AS dateSaisie,
       c.section,
       c.libelle AS critere,
       c.localisation,
       c.score_max AS scoreMax,
       c.poids_max AS poidsMax,
       c.ordre,
       u.nom + ' ' + u.prenom AS saisiePar
FROM dbo.NOTE n
INNER JOIN dbo.CRITERE c ON c.critere_id = n.critere_id
LEFT JOIN dbo.UTILISATEUR u ON u.utilisateur_id = n.saisie_par_id;
GO

CREATE OR ALTER VIEW dbo.vw_EvaluationResolution
AS
SELECT resolution_id AS id,
       evaluation_id AS evaluationId,
       description,
       date_adoption AS dateAdoption,
       statut,
       created_at AS createdAt
FROM dbo.RESOLUTION;
GO

CREATE OR ALTER VIEW dbo.vw_ResolutionDetail
AS
SELECT resolution_id AS id,
       description,
       date_adoption AS dateAdoption,
       statut,
       created_at AS createdAt,
       evaluation_id AS evaluationId
FROM dbo.RESOLUTION;
GO

CREATE OR ALTER VIEW dbo.vw_ResolutionAvis
AS
SELECT av.avis_id AS id,
       av.resolution_id AS resolutionId,
    av.utilisateur_id AS utilisateurId,
       av.contenu,
       av.points_negatifs AS pointsNegatifs,
       av.date_avis AS dateAvis,
       u.nom + ' ' + u.prenom AS auteur
FROM dbo.AVIS av
INNER JOIN dbo.UTILISATEUR u ON u.utilisateur_id = av.utilisateur_id;
GO

CREATE OR ALTER VIEW dbo.vw_WorkProof
AS
SELECT preuve_id AS id,
       travail_id AS travailId,
       chemin_fichier AS cheminFichier,
       type_fichier AS typeFichier,
       description,
       date_upload AS dateUpload
FROM dbo.PREUVE;
GO

CREATE OR ALTER VIEW dbo.vw_WorkValidation
AS
SELECT v.validation_id AS id,
       v.travail_id AS travailId,
       v.remarque_finale AS remarqueFinale,
       v.date_validation AS dateValidation,
       u.nom + ' ' + u.prenom AS valideur
FROM dbo.VALIDATION v
INNER JOIN dbo.UTILISATEUR u ON u.utilisateur_id = v.valideur_id;
GO

CREATE OR ALTER VIEW dbo.vw_UserRoleAttribution
AS
SELECT ar.attribution_role_id AS id,
       ar.utilisateur_id AS utilisateurId,
       ar.date_debut AS dateDebut,
       ar.date_fin AS dateFin,
       ar.est_actif AS estActif,
       ar.motif,
       r.role_id AS roleId,
       r.code,
       r.nom
FROM dbo.ATTRIBUTION_ROLE ar
INNER JOIN dbo.ROLE r ON r.role_id = ar.role_id;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AgenceSave
    @agence_id INT = NULL,
    @nom NVARCHAR(100),
    @code VARCHAR(20),
    @adresse NVARCHAR(MAX) = NULL,
    @telephone VARCHAR(30) = NULL,
    @province NVARCHAR(100) = NULL,
    @ville NVARCHAR(100) = NULL,
    @commune NVARCHAR(100) = NULL,
    @quartier NVARCHAR(100) = NULL,
    @latitude DECIMAL(9,6) = NULL,
    @longitude DECIMAL(9,6) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @agence_id IS NULL
    BEGIN
        INSERT INTO dbo.AGENCE (nom, code, adresse, telephone, province, ville, commune, quartier, latitude, longitude)
        OUTPUT inserted.agence_id AS id, inserted.nom, inserted.code, inserted.adresse, inserted.telephone,
               inserted.province, inserted.ville, inserted.commune, inserted.quartier, inserted.latitude, inserted.longitude
        VALUES (@nom, @code, @adresse, @telephone, @province, @ville, @commune, @quartier, @latitude, @longitude);
        RETURN;
    END;

    UPDATE dbo.AGENCE
    SET nom = @nom,
        code = @code,
        adresse = @adresse,
        telephone = @telephone,
        province = @province,
        ville = @ville,
        commune = @commune,
        quartier = @quartier,
        latitude = @latitude,
        longitude = @longitude
    OUTPUT inserted.agence_id AS id, inserted.nom, inserted.code, inserted.adresse, inserted.telephone,
           inserted.province, inserted.ville, inserted.commune, inserted.quartier, inserted.latitude, inserted.longitude
    WHERE agence_id = @agence_id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CritereSave
    @critere_id INT = NULL,
    @section NVARCHAR(100),
    @libelle NVARCHAR(255),
    @localisation NVARCHAR(100),
    @score_max DECIMAL(5,2),
    @poids_max DECIMAL(5,2),
    @ordre INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @critere_id IS NULL
    BEGIN
        INSERT INTO dbo.CRITERE (section, libelle, localisation, score_max, poids_max, ordre)
        OUTPUT inserted.critere_id AS id, inserted.section, inserted.libelle, inserted.localisation,
               inserted.score_max AS scoreMax, inserted.poids_max AS poidsMax, inserted.ordre
        VALUES (@section, @libelle, @localisation, @score_max, @poids_max, @ordre);
        RETURN;
    END;

    UPDATE dbo.CRITERE
    SET section = @section,
        libelle = @libelle,
        localisation = @localisation,
        score_max = @score_max,
        poids_max = @poids_max,
        ordre = @ordre
    OUTPUT inserted.critere_id AS id, inserted.section, inserted.libelle, inserted.localisation,
           inserted.score_max AS scoreMax, inserted.poids_max AS poidsMax, inserted.ordre
    WHERE critere_id = @critere_id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AvisCreate
    @resolution_id INT,
    @user_id INT,
    @contenu NVARCHAR(MAX),
    @points_negatifs NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.RESOLUTION
        WHERE resolution_id = @resolution_id
    )
    BEGIN
        THROW 50001, 'Resolution introuvable', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.vw_ActiveUserRole
        WHERE utilisateurId = @user_id
          AND code IN ('agent_administration', 'agent_marketing', 'membre_direction')
    )
    BEGIN
        THROW 50002, 'Role insuffisant pour donner un avis', 1;
    END;

    INSERT INTO dbo.AVIS (resolution_id, utilisateur_id, contenu, points_negatifs)
    OUTPUT inserted.avis_id AS id, inserted.contenu, inserted.points_negatifs AS pointsNegatifs, inserted.date_avis AS dateAvis
    VALUES (@resolution_id, @user_id, @contenu, @points_negatifs);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ResolutionApprove
    @resolution_id INT,
    @approver_id INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.RESOLUTION
        WHERE resolution_id = @resolution_id
    )
    BEGIN
        THROW 50001, 'Resolution introuvable', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.vw_ActiveUserRole
        WHERE utilisateurId = @approver_id
          AND code = 'membre_direction'
    )
    BEGIN
        THROW 50002, 'Seul un membre de direction peut approuver la resolution', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.AVIS
        WHERE resolution_id = @resolution_id
          AND utilisateur_id = @approver_id
    )
    BEGIN
        THROW 50003, 'Le membre de direction doit donner son avis avant approbation', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.RESOLUTION
        WHERE resolution_id = @resolution_id
          AND statut = 'EN_ATTENTE'
    )
    BEGIN
        THROW 50004, 'La resolution doit etre en attente avant approbation', 1;
    END;

    UPDATE dbo.RESOLUTION
    SET statut = 'APPROUVEE',
        date_adoption = COALESCE(date_adoption, SYSUTCDATETIME())
    OUTPUT inserted.resolution_id AS id, inserted.statut, inserted.date_adoption AS dateAdoption
    WHERE resolution_id = @resolution_id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_WorkCreate
    @resolution_id INT,
    @responsable_id INT,
    @created_by_id INT,
    @description NVARCHAR(MAX),
    @date_debut DATETIME2 = NULL,
    @date_echeance DATETIME2 = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.RESOLUTION
        WHERE resolution_id = @resolution_id
    )
    BEGIN
        THROW 50001, 'Resolution introuvable', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.vw_ActiveUserRole
        WHERE utilisateurId = @created_by_id
          AND code = 'membre_direction'
    )
    BEGIN
        THROW 50002, 'Seul un membre de direction peut planifier un travail', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.RESOLUTION
        WHERE resolution_id = @resolution_id
          AND statut = 'APPROUVEE'
    )
    BEGIN
        THROW 50003, 'La resolution doit etre approuvee avant de planifier les travaux', 1;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.vw_UserSummary u
        INNER JOIN dbo.vw_ActiveUserRole ar ON ar.utilisateurId = u.id
        WHERE u.id = @responsable_id
          AND u.estActif = 1
          AND ar.code IN ('agent_administration', 'agent_marketing')
    )
    BEGIN
        THROW 50004, 'Le responsable doit etre un agent administration ou marketing actif', 1;
    END;

    INSERT INTO dbo.TRAVAIL (resolution_id, responsable_id, description, date_debut, date_echeance)
    OUTPUT inserted.travail_id AS id, inserted.description, inserted.statut, inserted.date_echeance AS dateEcheance
    VALUES (@resolution_id, @responsable_id, @description, @date_debut, @date_echeance);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_WorkUpdate
    @travail_id INT,
    @statut VARCHAR(20) = NULL,
    @commentaire_avancement NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.TRAVAIL
    SET statut = COALESCE(@statut, statut),
        commentaire_avancement = COALESCE(@commentaire_avancement, commentaire_avancement),
        date_debut = CASE WHEN @statut = 'EN_COURS' AND date_debut IS NULL THEN SYSUTCDATETIME() ELSE date_debut END
    OUTPUT inserted.travail_id AS id, inserted.statut, inserted.commentaire_avancement AS commentaireAvancement
    WHERE travail_id = @travail_id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ProofCreate
    @travail_id INT,
    @chemin NVARCHAR(255),
    @type_fichier VARCHAR(50),
    @description NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.PREUVE (travail_id, chemin_fichier, type_fichier, description)
    OUTPUT inserted.preuve_id AS id, inserted.chemin_fichier AS cheminFichier, inserted.type_fichier AS typeFichier, inserted.description
    VALUES (@travail_id, @chemin, @type_fichier, @description);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserCreate
    @nom NVARCHAR(100),
    @postnom NVARCHAR(100),
    @prenom NVARCHAR(100),
    @contact VARCHAR(50),
    @email NVARCHAR(255),
    @password_hash NVARCHAR(255),
    @role VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @created TABLE (id INT, nom NVARCHAR(100), postnom NVARCHAR(100), prenom NVARCHAR(100), email NVARCHAR(255), role VARCHAR(50));

    INSERT INTO dbo.UTILISATEUR (nom, postnom, prenom, contact, email, password_hash, role)
    OUTPUT inserted.utilisateur_id, inserted.nom, inserted.postnom, inserted.prenom, inserted.email, inserted.role INTO @created
    VALUES (@nom, @postnom, @prenom, @contact, @email, @password_hash, @role);

    SELECT id, nom, postnom, prenom, email, role
    FROM @created;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserUpdate
    @utilisateur_id INT,
    @nom NVARCHAR(100),
    @postnom NVARCHAR(100),
    @prenom NVARCHAR(100),
    @contact VARCHAR(50),
    @email NVARCHAR(255),
    @est_actif BIT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @updated TABLE (
        id INT,
        nom NVARCHAR(100),
        postnom NVARCHAR(100),
        prenom NVARCHAR(100),
        contact VARCHAR(50),
        email NVARCHAR(255),
        estActif BIT,
        role VARCHAR(50)
    );

    UPDATE dbo.UTILISATEUR
    SET nom = @nom,
        postnom = @postnom,
        prenom = @prenom,
        contact = @contact,
        email = @email,
        est_actif = @est_actif,
        session_version = session_version + 1
    OUTPUT inserted.utilisateur_id, inserted.nom, inserted.postnom, inserted.prenom, inserted.contact,
           inserted.email, inserted.est_actif, inserted.role INTO @updated
    WHERE utilisateur_id = @utilisateur_id;

    SELECT id, nom, postnom, prenom, contact, email, estActif, role
    FROM @updated;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserPasswordReset
    @utilisateur_id INT,
    @password_hash NVARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.UTILISATEUR
    SET password_hash = @password_hash,
        session_version = session_version + 1
    WHERE utilisateur_id = @utilisateur_id;

    SELECT @@ROWCOUNT AS affectedRows;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserRoleAssign
    @utilisateur_id INT,
    @role_id INT,
    @date_debut DATETIME2 = NULL,
    @date_fin DATETIME2 = NULL,
    @motif NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @created TABLE (id INT, dateDebut DATETIME2, dateFin DATETIME2);

    INSERT INTO dbo.ATTRIBUTION_ROLE (utilisateur_id, role_id, date_debut, date_fin, motif)
    OUTPUT inserted.attribution_role_id, inserted.date_debut, inserted.date_fin INTO @created
    VALUES (@utilisateur_id, @role_id, COALESCE(@date_debut, SYSUTCDATETIME()), @date_fin, @motif);

    UPDATE dbo.UTILISATEUR
    SET session_version = session_version + 1
    WHERE utilisateur_id = @utilisateur_id;

    SELECT id, dateDebut, dateFin
    FROM @created;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UserRoleRevoke
    @utilisateur_id INT,
    @attribution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.ATTRIBUTION_ROLE
    SET est_actif = 0,
        date_fin = COALESCE(date_fin, SYSUTCDATETIME())
    WHERE attribution_role_id = @attribution_id
      AND utilisateur_id = @utilisateur_id;

    DECLARE @affected_rows INT = @@ROWCOUNT;

    IF @affected_rows > 0
    BEGIN
        UPDATE dbo.UTILISATEUR
        SET session_version = session_version + 1
        WHERE utilisateur_id = @utilisateur_id;
    END;

    SELECT @affected_rows AS affectedRows;
END;
GO
