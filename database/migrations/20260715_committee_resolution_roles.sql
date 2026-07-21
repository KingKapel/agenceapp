SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;
GO

UPDATE dbo.ROLE
SET description = CASE code
    WHEN 'agent_marketing' THEN 'Membre consultatif du comite et responsable potentiel des travaux'
    WHEN 'agent_administration' THEN 'Membre consultatif du comite et responsable potentiel des travaux'
    WHEN 'membre_direction' THEN 'Avis final, approbation des resolutions et affectation des travaux'
    ELSE description
END
WHERE code IN ('agent_marketing', 'agent_administration', 'membre_direction');
GO

DELETE p
FROM dbo.PERMISSION p
INNER JOIN dbo.ROLE r ON r.role_id = p.role_id
WHERE (r.code IN ('agent_marketing', 'agent_administration')
       AND ((p.ressource = 'Resolution' AND p.action = 'approve')
            OR (p.ressource = 'Travail' AND p.action = 'create')))
   OR (r.code = 'membre_direction'
       AND ((p.ressource = 'Travail' AND p.action = 'update')
            OR (p.ressource = 'Preuve' AND p.action = 'create')));
GO

INSERT INTO dbo.PERMISSION (nom, ressource, action, role_id)
SELECT CONCAT('committee_advisory_', permissions.ressource, '_', permissions.action),
       permissions.ressource,
       permissions.action,
       roles.role_id
FROM dbo.ROLE roles
CROSS JOIN (VALUES
    ('Resolution', 'read'),
    ('Avis', 'create'),
    ('Travail', 'read'),
    ('Travail', 'update'),
    ('Preuve', 'create')
) AS permissions(ressource, action)
WHERE roles.code IN ('agent_marketing', 'agent_administration')
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.PERMISSION existing
      WHERE existing.role_id = roles.role_id
        AND existing.ressource = permissions.ressource
        AND existing.action = permissions.action
  );
GO

INSERT INTO dbo.PERMISSION (nom, ressource, action, role_id)
SELECT CONCAT('committee_direction_', permissions.ressource, '_', permissions.action),
       permissions.ressource,
       permissions.action,
       roles.role_id
FROM dbo.ROLE roles
CROSS JOIN (VALUES
    ('Resolution', 'read'),
    ('Resolution', 'approve'),
    ('Avis', 'create'),
    ('Travail', 'read'),
    ('Travail', 'create')
) AS permissions(ressource, action)
WHERE roles.code = 'membre_direction'
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.PERMISSION existing
      WHERE existing.role_id = roles.role_id
        AND existing.ressource = permissions.ressource
        AND existing.action = permissions.action
  );
GO

COMMIT TRANSACTION;
GO