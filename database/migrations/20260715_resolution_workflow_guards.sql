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