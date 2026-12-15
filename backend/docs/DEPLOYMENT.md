# Déploiement officiel — Render + MongoDB Atlas (sans Cloudflare pour l'instant)

Ce guide décrit le déploiement actuel : **API Render (Docker) + MongoDB
Atlas**. Cloudflare R2 est **reporté** : les PDF restent générés sur
l'appareil et, côté serveur, archivés sur le disque local éphémère de Render
(`PDF_DISK=local`). Aucun déploiement n'est effectué par le développement
local : les vraies clés se saisissent uniquement dans Render et Atlas.

## 0. Prérequis

- Un compte **Render payant** (l'offre gratuite n'est pas utilisable : service
  endormi après 15 min, SMTP bloqué).
- Un cluster **MongoDB Atlas** (M0 suffit pour démarrer ; un palier payant est
  recommandé pour les sauvegardes continues).
- Le dépôt GitHub `GNALO26/poteau-teck` contenant le code (branche `main`).
- Un **code propriétaire réel de 6 à 8 chiffres**, saisi directement dans
  Render (`INITIAL_OWNER_CODE`). Un seul compte propriétaire est créé au
  premier seed. Les comptes employés nominatifs (un par employé, avec nom et
  code personnel unique) se créent ensuite dans l'application :
  **Paramètres → Codes d'accès → Ajouter**.
- Si des comptes existent déjà en base, le seeder ne les modifie pas.

> **Sécurité importante** : le mot de passe Atlas partagé pendant la mise au
> point doit être changé avant le déploiement (ou juste après le premier test
> de production, comme convenu). Créez de préférence un utilisateur Atlas
> dédié. Ne l'envoyez jamais dans une conversation et ne le mettez pas dans
> le dépôt : saisissez-le uniquement dans Render (`MONGODB_DSN`).

## 1. MongoDB Atlas

1. Se connecter à Atlas et ouvrir le cluster.
2. **Database Access** : vérifier que l'utilisateur qui servira à Render a le
   privilège `readWrite` sur la base `poteau_teck` (ou `readWriteAnyDatabase`).
3. **Network Access** : autoriser Render à se connecter :
   - ajouter les **IP sortantes** de Render (visibles dans Render →
     service → *Connect* → *Outbound IP addresses*, offre payante) ; ou
   - pour démarrer rapidement, autoriser `0.0.0.0/0` avec un mot de passe long
     et unique (TLS obligatoire via `mongodb+srv://`).
4. **Database** : la base `poteau_teck` peut rester absente : `poteau:setup`
   la crée avec ses collections et index au premier déploiement. Elle doit
   être vide (les bases de développement accidentellement créées sur Atlas ont
   été supprimées et vérifiées).
5. **Connect → Drivers** : copier la chaîne
   `mongodb+srv://<user>:<password>@<cluster>.mongodb.net/?retryWrites=true&w=majority`.
   Elle sera la variable Render **`MONGODB_DSN`**.
6. Quand vous changerez le mot de passe Atlas après validation : mettre à jour
   `MONGODB_DSN` dans Render puis redéployer/redémarrer le service.

### Pourquoi `MONGODB_DSN` et pas `MONGODB_URI` ?

Le poste de développement possède une variable Windows globale `MONGODB_URI`
pointant vers Atlas, qui prenait le pas sur le `.env` local. L'application lit
donc **`MONGODB_DSN`** (Render, `.env`, `phpunit.xml`). N'utilisez pas
`MONGODB_URI` dans Render.

## 2. Créer le service Render

### Méthode recommandée : Blueprint (le plus simple)

1. Sur Render : **New + → Blueprint**.
2. Choisir le dépôt `GNALO26/poteau-teck` (branche `main`).
3. Render lit le fichier `render.yaml` à la racine et propose le service
   `poteau-teck-api`. Il demandera uniquement les variables `sync: false` :
   - `APP_URL` : `https://poteau-teck-api.onrender.com` (ou l'URL définitive
     si Render indique que le nom est déjà pris) ;
   - `MONGODB_DSN` : coller ici la chaîne Atlas de l'étape 1 ;
   - `INITIAL_OWNER_CODE` : votre code propriétaire réel (6 à 8 chiffres).
4. `APP_KEY` est générée automatiquement. Les autres variables sont déjà
   définies dans `render.yaml` :

| Variable | Valeur |
| --- | --- |
| `APP_ENV` | `production` |
| `APP_DEBUG` | `false` |
| `APP_TIMEZONE` | `UTC` |
| `BUSINESS_TIMEZONE` | `Africa/Porto-Novo` |
| `LOG_CHANNEL` | `stderr` |
| `DB_CONNECTION` | `mongodb` |
| `MONGODB_DATABASE` | `poteau_teck` |
| `CACHE_STORE` / `SESSION_DRIVER` | `file` |
| `QUEUE_CONNECTION` | `sync` |
| `FILESYSTEM_DISK` / `PDF_DISK` | `local` |
| `SANCTUM_TOKEN_EXPIRATION` | `129600` (90 jours) |
| `CORS_ALLOWED_ORIGINS` | `*` pour l'instant (restreindre au domaine Web plus tard) |
| `CODE_MIN_LENGTH` | `6` |
| `HASH_DRIVER` | `argon2id` |
| `INITIAL_OWNER_NAME` | `Armel` |
| `ALLOW_CODE_RESET` | `false` |
| `MAIL_MAILER` | `log` |

5. Valider : Render crée le service et exécute la commande de pré-déploiement
   `php artisan poteau:setup --no-interaction` (crée les index/collections
   MongoDB et seed le propriétaire), puis démarre l'image Docker.
6. Noter l'URL HTTPS du service (ex. `https://poteau-teck-api.onrender.com`)
   et vérifier que `APP_URL` correspond dans **Environment**.

### Méthode manuelle (sans Blueprint)

Si vous préférez remplir le formulaire **New + → Web Service** :

| Champ Render | Valeur |
| --- | --- |
| Source | dépôt `GNALO26/poteau-teck`, branche `main` |
| Name | `poteau-teck-api` |
| Region | la plus proche (ex. Frankfurt) |
| Runtime / Language | **Docker** |
| Root Directory | `backend` |
| Dockerfile Path | `./Dockerfile` (relatif à `backend`) |
| Docker Build Context | `.` (ou laisser vide) |
| Health Check Path | `/up` |
| Auto-Deploy | `No` (ou `Yes` selon votre préférence) |
| Pre-deploy Command | `php artisan poteau:setup --no-interaction` |
| Plan | Starter (payant) |

Puis ajouter les variables du tableau ci-dessus (et les secrets `APP_KEY`,
`APP_URL`, `MONGODB_DSN`, `INITIAL_OWNER_CODE`). `APP_KEY` peut être générée
avec `php artisan key:generate --show` ou collée depuis Render.

**Remarque Render** : avec `rootDir: backend`, tous les chemins Docker
(`dockerfilePath`, `dockerContext`) sont relatifs à `backend/` — c'est pourquoi
le Blueprint utilise `dockerfilePath: ./Dockerfile` et non
`./backend/Dockerfile`.

**Alternative si `Pre-Deploy Command` n'est pas disponible** (offre gratuite
ou formulaire manuel) : ajouter la variable d'environnement `RUN_SETUP=true`.
Le script `docker/entrypoint.sh` exécute alors
`php artisan poteau:setup --no-interaction` à chaque démarrage du conteneur
(commande idempotente). Les logs de démarrage affichent `Index MongoDB
vérifiés.` puis `Données initiales vérifiées.`. Sur l'offre gratuite, le
service s'endort après 15 minutes d'inactivité : prévoir un palier payant
pour un usage réel.

## 3. Vérifications après déploiement

1. `GET https://<service>.onrender.com/up` → 200.
2. `GET https://<service>.onrender.com/api/v1/health` →
   `{"status":"ok","database":"ok","cache":"ok"}`.
3. Dans les logs Render : `poteau:setup` terminé sans erreur (index créés,
   propriétaire seedé).
4. Se connecter avec le code propriétaire réel sur le téléphone contenant les
   vraies données (voir section 5) : la réponse doit indiquer
   `bootstrap_required: true` sur une base vide.
5. Créer les employés dans **Paramètres → Codes d'accès → Ajouter** (nom +
   code personnel 6–8 chiffres unique). Chaque employé se connecte avec son
   propre code ; ses créations portent son nom.
6. Si des comptes existent déjà, ne rien recréer : le seed est idempotent et
   les routes `/users` ne modifient que ce que vous demandez.

## 4. Client Flutter et transition des données réelles

Build connecté (API Render) :

```bash
flutter build apk --release \
  --dart-define=SYNC_BASE_URL=https://<service>.onrender.com/api/v1
```

Pour le Web plus tard (nécessite un hébergement HTTPS, Cloudflare Pages ou
autre) :

```bash
flutter build web --release \
  --dart-define=SYNC_BASE_URL=https://<service>.onrender.com/api/v1
```

1. Installer sur le téléphone du propriétaire un APK « de transition » signé
   avec la même clé que l'application déjà installée (clé debug actuelle) :
   l'installation manuelle met à jour l'application sans effacer les données.
   Ce build contient `SYNC_BASE_URL` Render.
2. Se connecter en ligne avec le code propriétaire réel : l'appareil est
   l'appareil primaire et pousse les données existantes vers Atlas
   (`bootstrap_required: true` au premier login).
3. Vérifier sur un second appareil (ou l'API `/sync/state`) que les données
   sont bien tirées ; créer un employé de test dans l'application et vérifier
   sa connexion avec son code personnel.
4. Générer ensuite la clé de release officielle (dans `secrets/`, ignorée par
   Git), construire l'APK release officiel, désinstaller l'APK de transition
   et installer l'APK officiel, puis vérifier la reconnexion et le pull.
5. Changer le mot de passe Atlas, mettre à jour `MONGODB_DSN` dans Render et
   redémarrer ; vérifier `/api/v1/health`.

## 5. Sécurité et exploitation

- `APP_DEBUG=false`, `APP_ENV=production`, HTTPS obligatoire.
- Secrets uniquement dans Render/Atlas ; `.env` n'est jamais commité.
- CORS : `*` convient tant que seul l'APK Android est utilisé ; restreindre
  dès la publication d'un client Web.
- Limitation de débit : login 10/min par IP+appareil, sync 60/min.
- Tokens Sanctum révocables par appareil ; un nouveau login sur le même
  appareil révoque l'ancien token. La désactivation d'un employé révoque ses
  tokens et le retire des empreintes hors ligne au prochain pull.
- Codes hachés en Argon2id côté serveur, empreintes SHA-256 + sel pour le
  hors-ligne, politique 6–8 chiffres.
- PDF : `PDF_DISK=local` sur Render est **éphémère** (perdu au redéploiement).
  La génération/impression PDF sur l'appareil n'est pas affectée. Pour un
  archivage durable plus tard : ajouter un disque persistant Render ou
  activer Cloudflare R2.
- Sauvegardes Atlas : activer les snapshots/backups et tester une restauration
  avant l'ouverture au client.
- Surveiller `/up`, les logs `stderr`, les erreurs 429/5xx, et la taille de la
  base.
- Conserver les tombstones et la collection `revisions` (petite volumétrie).
  `sync_operations` peut être purgée au-delà de 180 jours.

## 6. Reprise après incident

1. Restaurer la base Atlas depuis une sauvegarde (ou `mongodump`/`mongorestore`
   via `MONGODB_DSN`).
2. Vérifier `/api/v1/health`.
3. Les clients dont le token a été perdu ou l'appareil révoqué doivent se
   reconnecter en ligne avec leur code.
4. Le curseur de pull est local : un appareil peut rejouer le pull depuis 0
   sans double création (idempotence par UUID et révisions).
5. Les opérations `dead` restent visibles dans Paramètres → Synchronisation ;
   les corriger ou les abandonner avant de considérer la reprise terminée.

## 7. Développement local sans Docker

Le poste actuel n'a pas la virtualisation WSL2/Hyper-V active. Le backend se
lance avec PHP 8.4 et MongoDB 8.0 installés localement :

- PHP : `D:\gest-stock\tools\php84\php.exe` (extension `mongodb` activée)
- MongoDB : `C:\Program Files\MongoDB\Server\8.0\bin\mongod.exe`
- données : `D:\gest-stock\data\mongo` (port **27018**, replica set `rs0`)

```powershell
cd D:\gest-stock\backend
.\scripts\dev.ps1          # MongoDB + index/seed + artisan serve
.\scripts\dev.ps1 -Fresh   # base locale supprimée puis recréée
.\scripts\dev-mongo.ps1 status
.\scripts\dev-mongo.ps1 stop
```

Le `.env` local utilise :
`MONGODB_DSN="mongodb://127.0.0.1:27018/?replicaSet=rs0"` et
`MONGODB_DATABASE=poteau_teck`. Ne jamais y mettre l'URI Atlas.

Voir `README.md`. Le `docker-compose.yml` (MongoDB inclus) est fourni pour une
machine où Docker fonctionne ; il n'a pas été exécuté sur ce poste.
