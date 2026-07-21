# Architecture fonctionnelle

## Backend

Le backend Express separe les responsabilites dans [backend/src/modules](../backend/src/modules) :

- `auth.routes.js` : login, session active et logout audite.
- `dashboard.routes.js` : indicateurs, dernieres evaluations, classement et travaux.
- `evaluations.routes.js` : creation, saisie des notes, calcul du score et orientation automatique.
- `agencies.routes.js` : agences avec localisation administrative et coordonnees GPS.
- `resolutions.routes.js` : avis du comite, approbation et creation des travaux.
- `works.routes.js` : suivi, preuves et validation finale.
- `users.routes.js` : utilisateurs, roles actifs, attribution temporaire et revocation.

Le middleware [backend/src/middleware/auth.js](../backend/src/middleware/auth.js) recharge les roles actifs a chaque requete selon la regle du cahier des charges : `est_actif = 1`, `date_debut <= maintenant`, et `date_fin IS NULL OR date_fin >= maintenant`.

## Frontend

Le frontend Flutter utilise un client HTTP simple dans [frontend/lib/src/api_client.dart](../frontend/lib/src/api_client.dart) et partage la session dans [frontend/lib/src/session.dart](../frontend/lib/src/session.dart). Les boutons d'action s'affichent selon les permissions et roles actifs retournes par l'API.

## Base de donnees

Le script SQL Server conserve les entites principales du modele : `UTILISATEUR`, `ROLE`, `ATTRIBUTION_ROLE`, `PERMISSION`, `AGENCE`, `CRITERE`, `EVALUATION`, `NOTE`, `RESOLUTION`, `AVIS`, `TRAVAIL`, `PREUVE`, `VALIDATION`, `NOTIFICATION`, `AUDIT_LOG` et `PARAMETRE_SYSTEME`.

`AGENCE` stocke la localisation (`province`, `ville`, `commune`, `quartier`, `latitude`, `longitude`). `CRITERE` stocke les items issus du fichier Excel avec `section`, `libelle`, `localisation`, `score_max`, `poids_max` et `ordre`.
