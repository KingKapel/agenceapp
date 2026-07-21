# Resolva

Frontend Flutter de Resolva.

## Web local

Le frontend web doit etre lance sur le port `3000` :

```powershell
copy .env.example .env
flutter pub get
.\tool\run_web.ps1
```

URL locale : `http://localhost:3000`.

Le port web et l'URL API sont centralises dans `.env` :

```env
FRONTEND_WEB_PORT=3000
API_BASE_URL=http://localhost:4000/api
```

Le backend reste sur `http://localhost:4000/api` en developpement local.

## Web et mobile simultanement

Listez les cibles Android avec `flutter devices`, puis lancez les deux clients :

```powershell
.\tool\run_clients.ps1 -MobileDevice <ID_ANDROID>
```

Le navigateur utilise `API_BASE_URL` (`localhost`) tandis que le mobile utilise
`MOBILE_API_BASE_URL`. En son absence, le script detecte l'adresse IPv4 LAN du
PC. Le script ouvre une fenetre PowerShell pour chaque cible.

## Android

Un emulateur Android utilise automatiquement `http://10.0.2.2:4000/api`.

Pour un telephone physique connecte au meme reseau Wi-Fi que le PC, utilisez
l'adresse IPv4 LAN du PC et autorisez le port TCP `4000` dans le pare-feu :

```powershell
flutter run --dart-define=API_BASE_URL=http://<IP_DU_PC>:4000/api
```

Exemple : `flutter run --dart-define=API_BASE_URL=http://192.168.1.69:4000/api`.

Pour lancer le web et un telephone physique ensemble, mettez cette adresse dans
`MOBILE_API_BASE_URL` de `frontend\.env`, ou laissez le script la detecter,
puis executez `run_clients.ps1`.
