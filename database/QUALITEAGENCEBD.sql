-- ============================================================
-- Base de donnees : CDRESOLVABD
-- SGBD : Microsoft SQL Server
-- Application : Monitoring et evaluation de la qualite des agences
-- ============================================================

USE [master];
GO

IF DB_ID(N'CDRESOLVABD') IS NOT NULL
BEGIN
    ALTER DATABASE [CDRESOLVABD] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE [CDRESOLVABD];
END;
GO

CREATE DATABASE [CDRESOLVABD];
GO

USE [CDRESOLVABD];
GO

-- ============================================================
-- Tables de securite et RBAC temporel
-- ============================================================

CREATE TABLE [ROLE] (
    role_id INT IDENTITY(1,1) PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    nom NVARCHAR(100) NOT NULL UNIQUE,
    description NVARCHAR(MAX) NULL
);

CREATE TABLE [UTILISATEUR] (
    utilisateur_id INT IDENTITY(1,1) PRIMARY KEY,
    nom NVARCHAR(100) NOT NULL,
    postnom NVARCHAR(100) NOT NULL,
    prenom NVARCHAR(100) NOT NULL,
    contact VARCHAR(50) NOT NULL,
    email NVARCHAR(255) NOT NULL UNIQUE,
    password_hash NVARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL,
    est_actif BIT NOT NULL CONSTRAINT df_utilisateur_est_actif DEFAULT 1,
    session_version INT NOT NULL CONSTRAINT df_utilisateur_session_version DEFAULT 1,
    created_at DATETIME2 NOT NULL CONSTRAINT df_utilisateur_created DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2 NOT NULL CONSTRAINT df_utilisateur_updated DEFAULT SYSUTCDATETIME()
);

CREATE TABLE [PERMISSION] (
    permission_id INT IDENTITY(1,1) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    ressource VARCHAR(100) NOT NULL,
    action VARCHAR(50) NOT NULL,
    role_id INT NOT NULL,
    CONSTRAINT fk_permission_role FOREIGN KEY (role_id) REFERENCES [ROLE](role_id) ON DELETE CASCADE,
    CONSTRAINT uq_permission_role_action UNIQUE (role_id, ressource, action)
);

CREATE TABLE [ATTRIBUTION_ROLE] (
    attribution_role_id INT IDENTITY(1,1) PRIMARY KEY,
    date_debut DATETIME2 NOT NULL CONSTRAINT df_attribution_date_debut DEFAULT SYSUTCDATETIME(),
    date_fin DATETIME2 NULL,
    est_actif BIT NOT NULL CONSTRAINT df_attribution_est_actif DEFAULT 1,
    motif NVARCHAR(MAX) NULL,
    utilisateur_id INT NOT NULL,
    role_id INT NOT NULL,
    CONSTRAINT fk_attribution_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE CASCADE,
    CONSTRAINT fk_attribution_role FOREIGN KEY (role_id) REFERENCES [ROLE](role_id) ON DELETE CASCADE
);

-- ============================================================
-- Referentiel agences et evaluations
-- ============================================================

CREATE TABLE [AGENCE] (
    agence_id INT IDENTITY(1,1) PRIMARY KEY,
    nom NVARCHAR(100) NOT NULL,
    code VARCHAR(20) NOT NULL UNIQUE,
    adresse NVARCHAR(MAX) NULL,
    telephone VARCHAR(30) NULL,
    province NVARCHAR(100) NULL,
    ville NVARCHAR(100) NULL,
    commune NVARCHAR(100) NULL,
    quartier NVARCHAR(100) NULL,
    latitude DECIMAL(9,6) NULL,
    longitude DECIMAL(9,6) NULL,
    est_actif BIT NOT NULL CONSTRAINT df_agence_est_actif DEFAULT 1,
    created_at DATETIME2 NOT NULL CONSTRAINT df_agence_created DEFAULT SYSUTCDATETIME()
);

CREATE TABLE [PHOTOS_AGENCE] (
    photos_agence_id INT IDENTITY(1,1) PRIMARY KEY,
    nom_fichier NVARCHAR(255) NOT NULL,
    poids_fichier VARCHAR(50) NULL,
    type_mime VARCHAR(50) NULL,
    description NVARCHAR(MAX) NULL,
    image NVARCHAR(MAX) NULL,
    date_upload DATETIME2 NOT NULL CONSTRAINT df_photos_agence_upload DEFAULT SYSUTCDATETIME(),
    agence_id INT NOT NULL,
    CONSTRAINT fk_photos_agence FOREIGN KEY (agence_id) REFERENCES [AGENCE](agence_id) ON DELETE CASCADE
);

CREATE TABLE [PHOTOS_UTILISATEUR] (
    photos_utilisateur_id INT IDENTITY(1,1) PRIMARY KEY,
    nom_fichier NVARCHAR(255) NOT NULL,
    poids_fichier VARCHAR(50) NULL,
    type_mime VARCHAR(50) NULL,
    description NVARCHAR(MAX) NULL,
    image NVARCHAR(MAX) NULL,
    date_upload DATETIME2 NOT NULL CONSTRAINT df_photos_utilisateur_upload DEFAULT SYSUTCDATETIME(),
    utilisateur_id INT NOT NULL,
    CONSTRAINT fk_photos_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE CASCADE
);

CREATE TABLE [CRITERE] (
    critere_id INT IDENTITY(1,1) PRIMARY KEY,
    section NVARCHAR(100) NOT NULL,
    libelle NVARCHAR(255) NOT NULL,
    localisation NVARCHAR(100) NOT NULL,
    score_max DECIMAL(5,2) NOT NULL CONSTRAINT df_critere_score_max DEFAULT 2.00,
    poids_max DECIMAL(5,2) NOT NULL CONSTRAINT df_critere_poids_max DEFAULT 1.00,
    ordre INT NULL,
    est_actif BIT NOT NULL CONSTRAINT df_critere_est_actif DEFAULT 1,
    created_at DATETIME2 NOT NULL CONSTRAINT df_critere_created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT ck_critere_score CHECK (score_max > 0),
    CONSTRAINT ck_critere_poids CHECK (poids_max > 0),
    CONSTRAINT uq_critere_excel UNIQUE (section, libelle, localisation)
);

CREATE TABLE [EVALUATION] (
    evaluation_id INT IDENTITY(1,1) PRIMARY KEY,
    date_debut DATETIME2 NOT NULL CONSTRAINT df_evaluation_date_debut DEFAULT SYSUTCDATETIME(),
    date_fin DATETIME2 NULL,
    score_total DECIMAL(5,2) NULL,
    statut VARCHAR(30) NOT NULL CONSTRAINT df_evaluation_statut DEFAULT 'EN_COURS',
    created_at DATETIME2 NOT NULL CONSTRAINT df_evaluation_created DEFAULT SYSUTCDATETIME(),
    agence_id INT NOT NULL,
    CONSTRAINT fk_evaluation_agence FOREIGN KEY (agence_id) REFERENCES [AGENCE](agence_id) ON DELETE CASCADE,
    CONSTRAINT ck_evaluation_statut CHECK (statut IN ('EN_COURS', 'CLOTUREE', 'CLOTUREE_BONNE', 'MAUVAISE_AGENCE', 'ARCHIVEE', 'TERMINEE'))
);

CREATE TABLE [NOTE] (
    note_id INT IDENTITY(1,1) PRIMARY KEY,
    valeur DECIMAL(5,2) NOT NULL,
    commentaire NVARCHAR(MAX) NULL,
    date_saisie DATETIME2 NOT NULL CONSTRAINT df_note_date_saisie DEFAULT SYSUTCDATETIME(),
    evaluation_id INT NOT NULL,
    saisie_par_id INT NULL,
    critere_id INT NOT NULL,
    CONSTRAINT fk_note_evaluation FOREIGN KEY (evaluation_id) REFERENCES [EVALUATION](evaluation_id) ON DELETE CASCADE,
    CONSTRAINT fk_note_saisie_par FOREIGN KEY (saisie_par_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE SET NULL,
    CONSTRAINT fk_note_critere FOREIGN KEY (critere_id) REFERENCES [CRITERE](critere_id) ON DELETE CASCADE,
    CONSTRAINT ck_note_valeur CHECK (valeur >= 0 AND valeur <= 2),
    CONSTRAINT uq_note_evaluation_critere UNIQUE (evaluation_id, critere_id)
);

-- ============================================================
-- Workflow comite, resolution et travaux
-- ============================================================

CREATE TABLE [RESOLUTION] (
    resolution_id INT IDENTITY(1,1) PRIMARY KEY,
    description NVARCHAR(MAX) NOT NULL,
    date_adoption DATETIME2 NULL,
    statut VARCHAR(30) NOT NULL CONSTRAINT df_resolution_statut DEFAULT 'EN_ATTENTE',
    created_at DATETIME2 NOT NULL CONSTRAINT df_resolution_created DEFAULT SYSUTCDATETIME(),
    evaluation_id INT NOT NULL,
    CONSTRAINT fk_resolution_evaluation FOREIGN KEY (evaluation_id) REFERENCES [EVALUATION](evaluation_id) ON DELETE CASCADE,
    CONSTRAINT uq_resolution_evaluation UNIQUE (evaluation_id),
    CONSTRAINT ck_resolution_statut CHECK (statut IN ('EN_ATTENTE', 'APPROUVEE', 'EXECUTEE', 'CLOTUREE'))
);

CREATE TABLE [AVIS] (
    avis_id INT IDENTITY(1,1) PRIMARY KEY,
    contenu NVARCHAR(MAX) NOT NULL,
    points_negatifs NVARCHAR(MAX) NULL,
    date_avis DATETIME2 NOT NULL CONSTRAINT df_avis_date DEFAULT SYSUTCDATETIME(),
    resolution_id INT NOT NULL,
    utilisateur_id INT NOT NULL,
    CONSTRAINT fk_avis_resolution FOREIGN KEY (resolution_id) REFERENCES [RESOLUTION](resolution_id) ON DELETE CASCADE,
    CONSTRAINT fk_avis_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE CASCADE
);

CREATE TABLE [TRAVAIL] (
    travail_id INT IDENTITY(1,1) PRIMARY KEY,
    description NVARCHAR(MAX) NOT NULL,
    commentaire_avancement NVARCHAR(MAX) NULL,
    date_debut DATETIME2 NULL,
    date_echeance DATETIME2 NULL,
    statut VARCHAR(30) NOT NULL CONSTRAINT df_travail_statut DEFAULT 'EN_ATTENTE',
    created_at DATETIME2 NOT NULL CONSTRAINT df_travail_created DEFAULT SYSUTCDATETIME(),
    resolution_id INT NOT NULL,
    responsable_id INT NOT NULL,
    CONSTRAINT fk_travail_resolution FOREIGN KEY (resolution_id) REFERENCES [RESOLUTION](resolution_id) ON DELETE CASCADE,
    CONSTRAINT fk_travail_responsable FOREIGN KEY (responsable_id) REFERENCES [UTILISATEUR](utilisateur_id),
    CONSTRAINT ck_travail_statut CHECK (statut IN ('EN_ATTENTE', 'EN_COURS', 'TERMINE', 'VALIDE'))
);

CREATE TABLE [PREUVE] (
    preuve_id INT IDENTITY(1,1) PRIMARY KEY,
    chemin_fichier NVARCHAR(255) NOT NULL,
    type_fichier VARCHAR(50) NOT NULL,
    description NVARCHAR(MAX) NULL,
    date_upload DATETIME2 NOT NULL CONSTRAINT df_preuve_upload DEFAULT SYSUTCDATETIME(),
    travail_id INT NOT NULL,
    CONSTRAINT fk_preuve_travail FOREIGN KEY (travail_id) REFERENCES [TRAVAIL](travail_id) ON DELETE CASCADE
);

CREATE TABLE [VALIDATION] (
    validation_id INT IDENTITY(1,1) PRIMARY KEY,
    remarque_finale NVARCHAR(MAX) NULL,
    date_validation DATETIME2 NOT NULL CONSTRAINT df_validation_date DEFAULT SYSUTCDATETIME(),
    travail_id INT NOT NULL,
    valideur_id INT NOT NULL,
    CONSTRAINT fk_validation_travail FOREIGN KEY (travail_id) REFERENCES [TRAVAIL](travail_id) ON DELETE CASCADE,
    CONSTRAINT fk_validation_valideur FOREIGN KEY (valideur_id) REFERENCES [UTILISATEUR](utilisateur_id),
    CONSTRAINT uq_validation_travail UNIQUE (travail_id)
);

-- ============================================================
-- Notifications, audit et parametres
-- ============================================================

CREATE TABLE [NOTIFICATION] (
    notification_id INT IDENTITY(1,1) PRIMARY KEY,
    sujet NVARCHAR(255) NOT NULL,
    message NVARCHAR(MAX) NOT NULL,
    date_envoi DATETIME2 NOT NULL CONSTRAINT df_notification_date DEFAULT SYSUTCDATETIME(),
    est_lue BIT NOT NULL CONSTRAINT df_notification_lue DEFAULT 0,
    utilisateur_id INT NOT NULL,
    evaluation_id INT NULL,
    CONSTRAINT fk_notification_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE CASCADE,
    CONSTRAINT fk_notification_evaluation FOREIGN KEY (evaluation_id) REFERENCES [EVALUATION](evaluation_id) ON DELETE SET NULL
);

CREATE TABLE [AUDIT_LOG] (
    audit_log_id INT IDENTITY(1,1) PRIMARY KEY,
    date_action DATETIME2 NOT NULL CONSTRAINT df_audit_date DEFAULT SYSUTCDATETIME(),
    action VARCHAR(255) NOT NULL,
    details NVARCHAR(MAX) NULL,
    adresse_ip VARCHAR(45) NULL,
    utilisateur_id INT NULL,
    role_id INT NULL,
    CONSTRAINT fk_audit_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES [UTILISATEUR](utilisateur_id) ON DELETE SET NULL,
    CONSTRAINT fk_audit_role FOREIGN KEY (role_id) REFERENCES [ROLE](role_id)
);

CREATE TABLE [PARAMETRE_SYSTEME] (
    parametre_sys_id INT IDENTITY(1,1) PRIMARY KEY,
    cle VARCHAR(100) NOT NULL UNIQUE,
    valeur NVARCHAR(MAX) NOT NULL,
    description NVARCHAR(MAX) NULL,
    updated_at DATETIME2 NOT NULL CONSTRAINT df_parametre_updated DEFAULT SYSUTCDATETIME()
);
GO

CREATE TRIGGER trg_utilisateur_updated_at
ON [UTILISATEUR]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE u
    SET updated_at = SYSUTCDATETIME()
    FROM [UTILISATEUR] u
    INNER JOIN inserted i ON i.utilisateur_id = u.utilisateur_id;
END;
GO

CREATE TRIGGER trg_parametre_updated_at
ON [PARAMETRE_SYSTEME]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE p
    SET updated_at = SYSUTCDATETIME()
    FROM [PARAMETRE_SYSTEME] p
    INNER JOIN inserted i ON i.parametre_sys_id = p.parametre_sys_id;
END;
GO

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_evaluation_agence ON [EVALUATION](agence_id);
CREATE INDEX idx_evaluation_statut ON [EVALUATION](statut);
CREATE INDEX idx_agence_localisation ON [AGENCE](province, ville, commune);
CREATE INDEX idx_critere_section ON [CRITERE](section, ordre);
CREATE INDEX idx_note_evaluation ON [NOTE](evaluation_id);
CREATE INDEX idx_note_critere ON [NOTE](critere_id);
CREATE INDEX idx_resolution_evaluation ON [RESOLUTION](evaluation_id);
CREATE INDEX idx_resolution_statut ON [RESOLUTION](statut);
CREATE INDEX idx_avis_resolution ON [AVIS](resolution_id);
CREATE INDEX idx_travail_resolution ON [TRAVAIL](resolution_id);
CREATE INDEX idx_travail_responsable ON [TRAVAIL](responsable_id);
CREATE INDEX idx_travail_statut ON [TRAVAIL](statut);
CREATE INDEX idx_preuve_travail ON [PREUVE](travail_id);
CREATE INDEX idx_validation_travail ON [VALIDATION](travail_id);
CREATE INDEX idx_notification_utilisateur ON [NOTIFICATION](utilisateur_id);
CREATE INDEX idx_notification_est_lue ON [NOTIFICATION](est_lue);
CREATE INDEX idx_audit_utilisateur ON [AUDIT_LOG](utilisateur_id);
CREATE INDEX idx_audit_date_action ON [AUDIT_LOG](date_action);
CREATE INDEX idx_attribution_utilisateur ON [ATTRIBUTION_ROLE](utilisateur_id);
CREATE INDEX idx_attribution_role ON [ATTRIBUTION_ROLE](role_id);
CREATE INDEX idx_permission_role ON [PERMISSION](role_id);
GO

-- ============================================================
-- Donnees initiales
-- ============================================================

INSERT INTO [ROLE] (code, nom, description) VALUES
('admin_systeme', 'Admin Systeme', 'Gestion complete des utilisateurs, roles et parametres'),
('agent_controle', 'Agent de Controle', 'Saisie des notes de controle terrain'),
('agent_risque', 'Agent de Risque', 'Saisie des notes et analyse des vulnerabilites'),
('agent_conformite', 'Agent de Conformite', 'Verification de la conformite reglementaire'),
('agent_marketing', 'Agent Marketing', 'Membre consultatif du comite et responsable potentiel des travaux'),
('agent_administration', 'Agent Administration', 'Membre consultatif du comite et responsable potentiel des travaux'),
('agent_informatique', 'Agent Informatique', 'Lecture technique et maintenance'),
('membre_direction', 'Membre Direction', 'Avis final, approbation des resolutions et affectation des travaux'),
('agent_audit', 'Agent Audit', 'Lecture et audit interne'),
('chef_agence', 'Chef d''Agence', 'Validation finale des travaux'),
('comptable', 'Comptable', 'Validation finale volet financier'),
('visualiseur', 'Visualiseur', 'Lecture seule globale');

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('admin_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Utilisateur','manage'), ('Role','manage'), ('Parametre','manage'), ('Audit','read'),
    ('Agence','read'), ('Agence','create'), ('Agence','update'),
    ('Critere','read'), ('Critere','create'), ('Critere','update'),
    ('Evaluation','read'), ('Evaluation','create'), ('Evaluation','close'),
    ('Note','create'), ('Resolution','read'), ('Resolution','approve'),
    ('Avis','create'), ('Travail','read'), ('Travail','create'), ('Travail','update'),
    ('Travail','validate'), ('Preuve','create')
) AS v(ressource, action)
WHERE r.code = 'admin_systeme';

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('eval_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Agence','read'), ('Critere','read'), ('Evaluation','read'), ('Evaluation','create'), ('Evaluation','close'), ('Note','create')
) AS v(ressource, action)
WHERE r.code IN ('agent_controle', 'agent_risque', 'agent_conformite', 'chef_agence', 'comptable');

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('committee_advisory_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Agence','read'), ('Critere','read'), ('Evaluation','read'), ('Evaluation','create'), ('Evaluation','close'), ('Note','create'),
    ('Resolution','read'), ('Avis','create'), ('Travail','read'), ('Travail','update'), ('Preuve','create')
) AS v(ressource, action)
WHERE r.code IN ('agent_marketing', 'agent_administration');

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('committee_direction_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Agence','read'), ('Critere','read'), ('Evaluation','read'), ('Evaluation','create'), ('Evaluation','close'), ('Note','create'),
    ('Resolution','read'), ('Resolution','approve'), ('Avis','create'), ('Travail','read'), ('Travail','create')
) AS v(ressource, action)
WHERE r.code = 'membre_direction';

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('read_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Agence','read'), ('Critere','read'), ('Evaluation','read'), ('Resolution','read'), ('Travail','read'), ('Audit','read')
) AS v(ressource, action)
WHERE r.code IN ('agent_informatique', 'agent_audit', 'visualiseur');

INSERT INTO [PERMISSION] (nom, ressource, action, role_id)
SELECT CONCAT('validation_', v.ressource, '_', v.action), v.ressource, v.action, r.role_id
FROM [ROLE] r
CROSS JOIN (VALUES
    ('Travail','read'), ('Travail','validate'), ('Preuve','create')
) AS v(ressource, action)
WHERE r.code IN ('chef_agence', 'comptable');

INSERT INTO [UTILISATEUR] (nom, postnom, prenom, contact, email, password_hash, role) VALUES
('Admin', 'SYSTEM', 'Super', '+243999999999', 'admin@Resolva.com', '$2b$10$9J8Fv0VJCR8xNvrEu7t8v.3wV5mvmf6XHduxthp9Q4nLrVVOet.GG', 'admin_systeme');

INSERT INTO [ATTRIBUTION_ROLE] (utilisateur_id, role_id, motif)
SELECT 1, role_id, 'Administrateur par defaut'
FROM [ROLE]
WHERE code = 'admin_systeme';

INSERT INTO [CRITERE] (section, libelle, localisation, score_max, poids_max, ordre) VALUES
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
(N'ETAT GENERAL', N'Cour branche', N'EXTERIEUR', 2.00, 1.00, 32);

INSERT INTO [AGENCE] (nom, code, adresse, telephone, province, ville, commune, quartier, latitude, longitude) VALUES
(N'Agence Centrale', 'AG-CENT', N'Boulevard principal, Kinshasa', '+243810000001', N'Kinshasa', N'Kinshasa', N'Gombe', N'Centre-ville', -4.315500, 15.309700),
(N'Agence Nord', 'AG-NORD', N'Avenue du Commerce', '+243810000002', N'Kinshasa', N'Kinshasa', N'Lingwala', N'Commerce', -4.314100, 15.298600),
(N'Agence Est', 'AG-EST', N'Route de l''Aeroport', '+243810000003', N'Kinshasa', N'Kinshasa', N'Ndjili', N'Aeroport', -4.385800, 15.444600);

INSERT INTO [PARAMETRE_SYSTEME] (cle, valeur, description) VALUES
('seuil_conformite', '50', 'Seuil en pourcentage en dessous duquel une resolution est declenchee'),
('formulaire_reference', 'Formulaire_Monitoring Branch.xlsx', 'Fichier Excel source du referentiel des items d''evaluation'),
('delai_rappel_jours', '7', 'Delai de rappel des travaux en jours'),
('nb_max_avis', '5', 'Nombre maximum d''avis requis avant approbation de la resolution'),
('session_timeout_minutes', '30', 'Expiration de session apres inactivite');
GO

-- Identifiants initiaux : admin@Resolva.com / admin123
-- ============================================================
-- FIN DU SCRIPT
-- ============================================================