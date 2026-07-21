SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @admin_role_id INT;
DECLARE @admin_user_id INT;

SELECT @admin_role_id = role_id
FROM dbo.ROLE
WHERE code = 'admin_systeme';

IF @admin_role_id IS NULL
BEGIN
    ROLLBACK TRANSACTION;
    RAISERROR ('Le role admin_systeme est requis avant la creation du compte administrateur.', 16, 1);
    RETURN;
END;

SELECT @admin_user_id = utilisateur_id
FROM dbo.UTILISATEUR
WHERE email = N'admin@Resolva.com';

IF @admin_user_id IS NULL
BEGIN
    INSERT INTO dbo.UTILISATEUR (
        nom,
        postnom,
        prenom,
        contact,
        email,
        password_hash,
        role
    )
    VALUES (
        N'Admin',
        N'SYSTEM',
        N'Super',
        '+243999999999',
        N'admin@Resolva.com',
        N'$2b$10$9J8Fv0VJCR8xNvrEu7t8v.3wV5mvmf6XHduxthp9Q4nLrVVOet.GG',
        'admin_systeme'
    );

    SET @admin_user_id = SCOPE_IDENTITY();
END;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.ATTRIBUTION_ROLE
    WHERE utilisateur_id = @admin_user_id
      AND role_id = @admin_role_id
      AND est_actif = 1
)
BEGIN
    INSERT INTO dbo.ATTRIBUTION_ROLE (utilisateur_id, role_id, motif)
    VALUES (@admin_user_id, @admin_role_id, N'Administrateur de demarrage');
END;

COMMIT TRANSACTION;