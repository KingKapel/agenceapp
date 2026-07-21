# Qualite Agence

Application de monitoring et d'evaluation de la qualite des agences, construite a partir des artefacts du dossier [analyse](analyse) : cahier des charges, diagrammes UML/PlantUML et script initial de base de donnees.

## Structure

- [backend](backend) : API Node.js/Express avec authentification JWT, RBAC temporel, audit, evaluations, resolutions, travaux et preuves.
- [frontend](frontend) : application Flutter multi-plateforme avec tableau de bord, formulaires de notation, comite, travaux et administration.
- [database/ResolvaBD.sql](database/ResolvaBD.sql) : schema SQL Server de la base `CDRESOLVABD`, converti depuis le modele d'analyse.
- [database/migrations/20260626_localisation_formulaire.sql](database/migrations/20260626_localisation_formulaire.sql) : migration pour ajouter la localisation des agences et le referentiel Excel a une base deja creee.
- [database/migrations/20260709_database_objects_cdresolvabd.sql](database/migrations/20260709_database_objects_cdresolvabd.sql) : migration des vues, fonctions et procedures stockees consommees par le backend.

## Demarrage SQL Server

1. Verifier que SQL Server est lance.
2. Executer le script [database/ResolvaBD.sql](database/ResolvaBD.sql) avec `sqlcmd` ou SQL Server Management Studio.

```powershell
sqlcmd -S localhost -U sa -P "YourStrongPassword!" -i database\ResolvaBD.sql
```

Identifiants initiaux : `admin@Resolva.com` / `admin123`.

Si la base existe deja avec l'ancien schema, executer plutot la migration :

```powershell
sqlcmd -S localhost -U sa -P "YourStrongPassword!" -i database\migrations\20260626_localisation_formulaire.sql
sqlcmd -S localhost -U sa -P "YourStrongPassword!" -i database\migrations\20260709_database_objects_cdresolvabd.sql
```

## Backend

```powershell
cd backend
copy .env.example .env
npm install
npm run dev
```

Adapter `.env` selon votre instance SQL Server : serveur, port, utilisateur, mot de passe et options de certificat.

Pour l'instance locale creee pendant cette session, le backend utilise une connexion Windows integree :

```env
DB_SERVER=KAPEL-SADIKI-PC
DB_INSTANCE=KAPELSERVER
DB_NAME=CDRESOLVABD
DB_TRUSTED_CONNECTION=true
```

L'API expose `http://localhost:4000/api` par defaut.

## Lancement Global (Backend + Frontend)

Pour lancer le backend et le frontend web local simultanément en une seule commande en respectant les ports configurés :

```powershell
.\run_all.ps1
```

Ce script détecte automatiquement les ports configurés dans vos fichiers `.env` du backend et du frontend, et ouvre deux terminaux séparés pour exécuter les deux applications.

## Frontend Flutter

```powershell
cd frontend
copy .env.example .env
flutter pub get
.\tool\run_web.ps1
```

Le frontend web local est lance sur `http://localhost:3000`.

Le port web et l'URL API sont centralises dans [frontend/.env](frontend/.env) :

```env
FRONTEND_WEB_PORT=3000
API_BASE_URL=http://localhost:4000/api
```

Pour changer le port local du frontend, modifier seulement `FRONTEND_WEB_PORT` puis relancer `.\tool\run_web.ps1`.

L'URL API n'est pas saisie sur l'ecran de connexion. Elle est configuree au lancement/build avec `API_BASE_URL`, afin de garder le meme backend pour le frontend web et mobile.

Pour une execution locale web/desktop, la valeur par defaut est `http://localhost:4000/api`. Sur emulateur Android, utiliser l'adresse adaptee a l'hote, par exemple `http://10.0.2.2:4000/api`.

Sur un telephone physique connecte au meme Wi-Fi que le PC, `localhost` pointe vers le telephone. Lancer l'app avec l'IP Wi-Fi du PC :

```powershell
flutter run -d <device> --dart-define=API_BASE_URL=http://<IP_DU_PC>:4000/api
```

Sous Windows, l'IP Wi-Fi peut etre trouvee avec :

```powershell
Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254*' } | Select-Object IPAddress, InterfaceAlias
```

## Flux couvert

- Connexion securisee avec session JWT expiree cote token et invalidable via `session_version`.
- Gestion multi-roles avec attributions temporaires et revocation historisee.
- Creation d'evaluations par agence, saisie/modification de notes par critere et calcul automatique du score pondere.
- Localisation administrative et GPS des agences.
- Formulaire d'evaluation base sur [analyse/Formulaire_Monitoring Branch.xlsx](analyse/Formulaire_Monitoring%20Branch.xlsx) : Section, Item, Localisation, Etat 2/1/0, Score et Observation.
- Orientation automatique : cloture positive si score >= seuil, resolution et notifications comite si score < seuil.
- Avis du comite, approbation de resolution, planification des travaux correctifs.
- Suivi des travaux, ajout de preuves, validation par Chef d'Agence ou Comptable.
- Journalisation des actions principales dans `AUDIT_LOG`.
