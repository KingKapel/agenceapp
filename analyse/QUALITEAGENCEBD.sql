-- ============================================================
-- Base de données : QUALITEAGENCEBD
-- SGBD : PostgreSQL 14+
-- ============================================================

-- 1. Création de la base de données
DROP DATABASE IF EXISTS QUALITEAGENCEBD;
CREATE DATABASE QUALITEAGENCEBD
    WITH ENCODING 'UTF8'
    LC_COLLATE = 'fr_FR.UTF-8'
    LC_CTYPE = 'fr_FR.UTF-8'
    TEMPLATE = template0;

\c QUALITEAGENCEBD;

-- ============================================================
-- 2. Création des types ENUM
-- ============================================================

-- Rôle principal de l'utilisateur (dupliqué avec la table ROLE)
CREATE TYPE role_enum AS ENUM ('admin', 'evaluateur', 'agent_suivi', 'chef_agence', 'comptable', 'direction');

-- Statuts des évaluations
CREATE TYPE statut_eval_enum AS ENUM ('EN_COURS', 'CLOTUREE', 'MAUVAISE_AGENCE', 'ARCHIVEE');

-- Statuts des résolutions
CREATE TYPE statut_res_enum AS ENUM ('EN_ATTENTE', 'APPROUVEE', 'EXECUTEE', 'CLOTUREE');

-- Statuts des travaux
CREATE TYPE statut_travail_enum AS ENUM ('EN_ATTENTE', 'EN_COURS', 'TERMINE', 'VALIDE');

-- ============================================================
-- 3. Création des tables
-- ============================================================

-- ------------------------------------------------------------
-- Table UTILISATEUR
-- ------------------------------------------------------------
CREATE TABLE UTILISATEUR (
    utilisateur_id   SERIAL PRIMARY KEY,
    nom              VARCHAR(100) NOT NULL,
    postnom          VARCHAR(100) NOT NULL,
    prenom           VARCHAR(100) NOT NULL,
    contact          VARCHAR(50)  NOT NULL,
    email            VARCHAR(255) NOT NULL UNIQUE,
    password_hash    VARCHAR(255) NOT NULL,
    role             role_enum NOT NULL,  -- rôle principal (redondant mais utile pour l'UI)
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Table ROLE
-- ------------------------------------------------------------
CREATE TABLE ROLE (
    role_id     SERIAL PRIMARY KEY,
    nom         VARCHAR(50) NOT NULL UNIQUE,
    description TEXT
);

-- ------------------------------------------------------------
-- Table PERMISSION
-- ------------------------------------------------------------
CREATE TABLE PERMISSION (
    permission_id SERIAL PRIMARY KEY,
    nom           VARCHAR(100) NOT NULL,
    ressource     VARCHAR(100) NOT NULL,  -- ex: 'Evaluation', 'Travail'
    action        VARCHAR(50)  NOT NULL,  -- ex: 'create', 'read', 'update', 'delete', 'validate'
    role_id       INTEGER NOT NULL,
    CONSTRAINT fk_permission_role FOREIGN KEY (role_id) REFERENCES ROLE(role_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table ATTRIBUTION_ROLE
-- ------------------------------------------------------------
CREATE TABLE ATTRIBUTION_ROLE (
    attribution_role_id SERIAL PRIMARY KEY,
    date_debut          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    date_fin            TIMESTAMP,
    est_actif           BOOLEAN DEFAULT TRUE,
    motif               TEXT,
    utilisateur_id      INTEGER NOT NULL,
    role_id             INTEGER NOT NULL,
    CONSTRAINT fk_attribution_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE,
    CONSTRAINT fk_attribution_role FOREIGN KEY (role_id) REFERENCES ROLE(role_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table AGENCE
-- ------------------------------------------------------------
CREATE TABLE AGENCE (
    agence_id   SERIAL PRIMARY KEY,
    nom         VARCHAR(100) NOT NULL,
    code        VARCHAR(20) NOT NULL UNIQUE,
    adresse     TEXT,
    telephone   VARCHAR(30),
    created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Table PHOTOS_AGENCE
-- ------------------------------------------------------------
CREATE TABLE PHOTOS_AGENCE (
    photos_agence_id SERIAL PRIMARY KEY,
    nom_fichier      VARCHAR(255) NOT NULL,
    poids_fichier    VARCHAR(50),   -- ex: '2.5 MB'
    type_mime        VARCHAR(50),   -- ex: 'image/jpeg'
    description      TEXT,
    image            TEXT,          -- chemin ou données encodées (déconseillé en BLOB)
    date_upload      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    agence_id        INTEGER NOT NULL,
    CONSTRAINT fk_photos_agence FOREIGN KEY (agence_id) REFERENCES AGENCE(agence_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table PHOTOS_UTILISATEUR
-- ------------------------------------------------------------
CREATE TABLE PHOTOS_UTILISATEUR (
    photos_utilisateur_id SERIAL PRIMARY KEY,
    nom_fichier           VARCHAR(255) NOT NULL,
    poids_fichier         VARCHAR(50),
    type_mime             VARCHAR(50),
    description           TEXT,
    image                 TEXT,
    date_upload           TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    utilisateur_id        INTEGER NOT NULL,
    CONSTRAINT fk_photos_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table CRITERE
-- ------------------------------------------------------------
CREATE TABLE CRITERE (
    critere_id  SERIAL PRIMARY KEY,
    libelle     VARCHAR(255) NOT NULL,
    poids_max   DECIMAL(5,2) NOT NULL CHECK (poids_max > 0),
    created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Table EVALUATION
-- ------------------------------------------------------------
CREATE TABLE EVALUATION (
    evaluation_id SERIAL PRIMARY KEY,
    date_debut    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    date_fin      TIMESTAMP,
    score_total   DECIMAL(5,2),
    statut        statut_eval_enum NOT NULL DEFAULT 'EN_COURS',
    created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    agence_id     INTEGER NOT NULL,
    CONSTRAINT fk_evaluation_agence FOREIGN KEY (agence_id) REFERENCES AGENCE(agence_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table NOTE
-- ------------------------------------------------------------
CREATE TABLE NOTE (
    note_id       SERIAL PRIMARY KEY,
    valeur        DECIMAL(5,2) NOT NULL CHECK (valeur >= 0 AND valeur <= 100),
    commentaire   TEXT,
    date_saisie   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    evaluation_id INTEGER NOT NULL,
    saisie_par_id INTEGER,  -- peut être NULL si l'utilisateur est supprimé
    critere_id    INTEGER NOT NULL,
    CONSTRAINT fk_note_evaluation FOREIGN KEY (evaluation_id) REFERENCES EVALUATION(evaluation_id) ON DELETE CASCADE,
    CONSTRAINT fk_note_saisie_par FOREIGN KEY (saisie_par_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE SET NULL,
    CONSTRAINT fk_note_critere FOREIGN KEY (critere_id) REFERENCES CRITERE(critere_id) ON DELETE CASCADE,
    -- Unicité : une évaluation ne peut avoir qu'une seule note par critère
    CONSTRAINT unique_evaluation_critere UNIQUE (evaluation_id, critere_id)
);

-- ------------------------------------------------------------
-- Table RESOLUTION
-- ------------------------------------------------------------
CREATE TABLE RESOLUTION (
    resolution_id   SERIAL PRIMARY KEY,
    description     TEXT NOT NULL,
    date_adoption   TIMESTAMP,
    statut          statut_res_enum NOT NULL DEFAULT 'EN_ATTENTE',
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    evaluation_id   INTEGER NOT NULL,
    CONSTRAINT fk_resolution_evaluation FOREIGN KEY (evaluation_id) REFERENCES EVALUATION(evaluation_id) ON DELETE CASCADE,
    -- 0..1 : une évaluation ne peut avoir qu'UNE SEULE résolution
    CONSTRAINT unique_evaluation_resolution UNIQUE (evaluation_id)
);

-- ------------------------------------------------------------
-- Table AVIS
-- ------------------------------------------------------------
CREATE TABLE AVIS (
    avis_id          SERIAL PRIMARY KEY,
    contenu          TEXT NOT NULL,
    points_negatifs  TEXT,
    date_avis        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolution_id    INTEGER NOT NULL,
    utilisateur_id   INTEGER NOT NULL,
    CONSTRAINT fk_avis_resolution FOREIGN KEY (resolution_id) REFERENCES RESOLUTION(resolution_id) ON DELETE CASCADE,
    CONSTRAINT fk_avis_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table TRAVAIL
-- ------------------------------------------------------------
CREATE TABLE TRAVAIL (
    travail_id      SERIAL PRIMARY KEY,
    description     TEXT NOT NULL,
    date_debut      TIMESTAMP,
    date_echeance   TIMESTAMP,
    statut          statut_travail_enum NOT NULL DEFAULT 'EN_ATTENTE',
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolution_id   INTEGER NOT NULL,
    responsable_id  INTEGER NOT NULL,
    CONSTRAINT fk_travail_resolution FOREIGN KEY (resolution_id) REFERENCES RESOLUTION(resolution_id) ON DELETE CASCADE,
    CONSTRAINT fk_travail_responsable FOREIGN KEY (responsable_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table PREUVE
-- ------------------------------------------------------------
CREATE TABLE PREUVE (
    preuve_id      SERIAL PRIMARY KEY,
    chemin_fichier VARCHAR(255) NOT NULL,
    type_fichier   VARCHAR(50) NOT NULL,  -- 'photo', 'pdf', 'document'
    description    TEXT,
    date_upload    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    travail_id     INTEGER NOT NULL,
    CONSTRAINT fk_preuve_travail FOREIGN KEY (travail_id) REFERENCES TRAVAIL(travail_id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- Table VALIDATION
-- ------------------------------------------------------------
CREATE TABLE VALIDATION (
    validation_id    SERIAL PRIMARY KEY,
    remarque_finale  TEXT,
    date_validation  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    travail_id       INTEGER NOT NULL,
    valideur_id      INTEGER NOT NULL,
    CONSTRAINT fk_validation_travail FOREIGN KEY (travail_id) REFERENCES TRAVAIL(travail_id) ON DELETE CASCADE,
    CONSTRAINT fk_validation_valideur FOREIGN KEY (valideur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE,
    -- 0..1 : un travail ne peut avoir qu'UNE SEULE validation
    CONSTRAINT unique_travail_validation UNIQUE (travail_id)
);

-- ------------------------------------------------------------
-- Table NOTIFICATION
-- ------------------------------------------------------------
CREATE TABLE NOTIFICATION (
    notification_id SERIAL PRIMARY KEY,
    sujet           VARCHAR(255) NOT NULL,
    message         TEXT NOT NULL,
    date_envoi      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    est_lue         BOOLEAN DEFAULT FALSE,
    utilisateur_id  INTEGER NOT NULL,
    evaluation_id   INTEGER,
    CONSTRAINT fk_notification_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE CASCADE,
    CONSTRAINT fk_notification_evaluation FOREIGN KEY (evaluation_id) REFERENCES EVALUATION(evaluation_id) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- Table AUDIT_LOG
-- ------------------------------------------------------------
CREATE TABLE AUDIT_LOG (
    audit_log_id  SERIAL PRIMARY KEY,
    date_action   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    action        VARCHAR(255) NOT NULL,
    details       TEXT,
    adresse_ip    VARCHAR(45),
    utilisateur_id INTEGER,
    CONSTRAINT fk_audit_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES UTILISATEUR(utilisateur_id) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- Table PARAMETRE_SYSTEME
-- ------------------------------------------------------------
CREATE TABLE PARAMETRE_SYSTEME (
    parametre_sys_id SERIAL PRIMARY KEY,
    cle              VARCHAR(100) NOT NULL UNIQUE,
    valeur           TEXT NOT NULL,
    description      TEXT,
    updated_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- 4. Création des index pour les performances
-- ============================================================

CREATE INDEX idx_evaluation_agence ON EVALUATION(agence_id);
CREATE INDEX idx_evaluation_statut ON EVALUATION(statut);
CREATE INDEX idx_note_evaluation ON NOTE(evaluation_id);
CREATE INDEX idx_note_critere ON NOTE(critere_id);
CREATE INDEX idx_resolution_evaluation ON RESOLUTION(evaluation_id);
CREATE INDEX idx_resolution_statut ON RESOLUTION(statut);
CREATE INDEX idx_avis_resolution ON AVIS(resolution_id);
CREATE INDEX idx_avis_utilisateur ON AVIS(utilisateur_id);
CREATE INDEX idx_travail_resolution ON TRAVAIL(resolution_id);
CREATE INDEX idx_travail_responsable ON TRAVAIL(responsable_id);
CREATE INDEX idx_travail_statut ON TRAVAIL(statut);
CREATE INDEX idx_preuve_travail ON PREUVE(travail_id);
CREATE INDEX idx_validation_travail ON VALIDATION(travail_id);
CREATE INDEX idx_validation_valideur ON VALIDATION(valideur_id);
CREATE INDEX idx_notification_utilisateur ON NOTIFICATION(utilisateur_id);
CREATE INDEX idx_notification_evaluation ON NOTIFICATION(evaluation_id);
CREATE INDEX idx_notification_est_lue ON NOTIFICATION(est_lue);
CREATE INDEX idx_audit_utilisateur ON AUDIT_LOG(utilisateur_id);
CREATE INDEX idx_audit_date_action ON AUDIT_LOG(date_action);
CREATE INDEX idx_attribution_utilisateur ON ATTRIBUTION_ROLE(utilisateur_id);
CREATE INDEX idx_attribution_role ON ATTRIBUTION_ROLE(role_id);
CREATE INDEX idx_permission_role ON PERMISSION(role_id);

-- ============================================================
-- 5. Données initiales (Seed)
-- ============================================================

-- 5.1. Insertion des rôles
INSERT INTO ROLE (nom, description) VALUES
('Admin', 'Administrateur du système'),
('Évaluateur', 'Agent chargé d''évaluer les agences'),
('Agent de suivi', 'Agent chargé du suivi des travaux correctifs'),
('Chef d''agence', 'Responsable de l''agence'),
('Comptable', 'Responsable financier de l''agence'),
('Direction', 'Membre de la direction');

-- 5.2. Insertion des permissions (exemples)
INSERT INTO PERMISSION (nom, ressource, action, role_id) VALUES
-- Admin : tous les droits
('creer_evaluation', 'Evaluation', 'create', 1),
('modifier_evaluation', 'Evaluation', 'update', 1),
('supprimer_evaluation', 'Evaluation', 'delete', 1),
('valider_resolution', 'Resolution', 'validate', 1),
-- Évaluateur
('lire_evaluation', 'Evaluation', 'read', 2),
('creer_note', 'Note', 'create', 2),
-- Agent de suivi
('lire_travail', 'Travail', 'read', 3),
('mettre_a_jour_travail', 'Travail', 'update', 3),
('ajouter_preuve', 'Preuve', 'create', 3),
-- Chef d'agence
('valider_travail', 'Travail', 'validate', 4),
-- Comptable
('valider_travail', 'Travail', 'validate', 5),
-- Direction
('approuver_resolution', 'Resolution', 'approve', 6),
('lire_rapport', 'Rapport', 'read', 6);

-- 5.3. Insertion d'un administrateur par défaut (mot de passe : admin123)
-- Le mot de passe est hashé en BCrypt (exemple fictif)
INSERT INTO UTILISATEUR (nom, postnom, prenom, contact, email, password_hash, role) VALUES
('Admin', 'SYSTEM', 'Super', '+243999999999', 'admin@qualiteagence.com', '$2b$10$9fZ7mW3rE8fG5hJ6kL2pQeR9sT7uV1wX3yZ4aB5cD6eF7gH8iJ9kL0mN1oP2', 'admin');

-- 5.4. Attribution du rôle Admin à l'utilisateur administrateur
INSERT INTO ATTRIBUTION_ROLE (date_debut, est_actif, motif, utilisateur_id, role_id)
VALUES (CURRENT_TIMESTAMP, TRUE, 'Administrateur par défaut', 1, 1);

-- 5.5. Insertion des critères d'évaluation
INSERT INTO CRITERE (libelle, poids_max) VALUES
('Qualité de l''accueil client', 20.00),
('Propreté des locaux', 15.00),
('Conformité comptable', 25.00),
('Gestion des stocks', 15.00),
('Formation du personnel', 10.00),
('Satisfaction client (enquête)', 15.00);

-- 5.6. Paramètres système
INSERT INTO PARAMETRE_SYSTEME (cle, valeur, description) VALUES
('seuil_conformite', '50', 'Seuil en pourcentage en dessous duquel une résolution est déclenchée'),
('delai_rappel_jours', '7', 'Délai de rappel des travaux en jours'),
('nb_max_avis', '5', 'Nombre maximum d''avis requis avant approbation de la résolution');

-- ============================================================
-- 6. Fonction de mise à jour automatique de updated_at
-- ============================================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_utilisateur_updated_at
BEFORE UPDATE ON UTILISATEUR
FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_parametre_systeme_updated_at
BEFORE UPDATE ON PARAMETRE_SYSTEME
FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================
-- FIN DU SCRIPT
-- ============================================================