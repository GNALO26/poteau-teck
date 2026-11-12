# Déploiement officiel — Render + Cloudflare R2

Ce guide prépare l'étape d'officialisation. **Aucun déploiement n'est effectué
par le développement local** : les vraies clés seront saisies dans Render et
Cloudflare au moment de la mise en service.

## 0. Prérequis

- Un compte **Render payant** (l'offre gratuite n'est pas utilisable : service
  endormi après 15 min, base expirée après 30 jours, SMTP bloqué).
- Un compte **Cloudflare** avec un bucket R2 privé.
- Le dépôt du backend (Git) accessible à Render.
- Les **codes réels** du propriétaire et de l'employé, à saisir au premier
  seed. Ils ne peuvent pas être déduits des empreintes locales.
- Le domaine ou sous-domaine de l'API (par exemple `api.poteauteck.bj`) et
  l'URL HTTPS du client Flutter Web (par exemple `app.poteauteck.bj`).

## 1. Cloudflare R2

1. Créer un bucket privé, par exemple `poteau-teck-pdfs`.
2. Créer un jeton API limité à ce bucket (lecture/écriture d'objets).
3. Relever :
   - `R2_ACCESS_KEY_ID`
   - `R2_SECRET_ACCESS_KEY`
   - `R2_BUCKET`
   - `R2_ENDPOINT` (forme `https://<account>.r2.cloudflarestorage.com`)
   - `R2_REGION=auto`
4. Ne jamais exposer ces clés au client Flutter. Les PDF sont envoyés et
   téléchargés via l'API ; seules des URLs signées courtes sont renvoyées.

## 2. PostgreSQL Render

Créer une base PostgreSQL **payante**. Render ne propose pas MySQL managé.
La version PostgreSQL doit être alignée avec celle utilisée en développement
(18.x) ; à défaut, 17.x fonctionne.

Noter la chaîne de connexion (`connectionString`) : elle sera affectée à
`DB_URL`. Laravel utilise `DB_URL` dans `config/database.php`.

## 3. Service web Render

Créer un **Web Service** de type **Docker** à partir du dépôt, racine
`backend`, avec :

- plan payant (Starter ou supérieur) ;
- healthcheck : `/up` ;
- `autoDeploy: false` (déploiement manuel) ;
- commande de pré-déploiement :
  `php artisan migrate --force && php artisan db:seed --force` ;
- les variables ci-dessous.

Le fichier `render.yaml` contient un blueprint prêt à adapter. Les noms de
plans (`starter`, `basic-256mb`) doivent être vérifiés dans le tableau de bord
Render au moment du déploiement.

### Variables obligatoires

| Variable | Valeur |
| --- | --- |
| `APP_NAME` | `Poteau Teck API` |
| `APP_ENV` | `production` |
| `APP_DEBUG` | `false` |
| `APP_KEY` | générée par Render (`generateValue: true`) ou `php artisan key:generate --show` |
| `APP_URL` | URL HTTPS de l'API |
| `APP_TIMEZONE` | `UTC` |
| `BUSINESS_TIMEZONE` | `Africa/Porto-Novo` |
| `APP_LOCALE` | `fr` |
| `LOG_CHANNEL` | `stderr` |
| `LOG_LEVEL` | `info` |
| `DB_CONNECTION` | `pgsql` |
| `DB_URL` | chaîne de connexion Render |
| `CACHE_STORE` | `database` |
| `QUEUE_CONNECTION` | `database` |
| `SESSION_DRIVER` | `database` |
| `FILESYSTEM_DISK` | `local` |
| `PDF_DISK` | `r2` |
| `R2_ACCESS_KEY_ID` | secret Cloudflare |
| `R2_SECRET_ACCESS_KEY` | secret Cloudflare |
| `R2_BUCKET` | bucket privé |
| `R2_ENDPOINT` | endpoint S3 Cloudflare |
| `R2_REGION` | `auto` |
| `SANCTUM_TOKEN_EXPIRATION` | `129600` (90 jours) |
| `CORS_ALLOWED_ORIGINS` | URL(s) HTTPS du client Web, séparées par des virgules |
| `CODE_MIN_LENGTH` | `6` |
| `HASH_DRIVER` | `argon2id` |
| `INITIAL_OWNER_CODE` | **code réel du propriétaire** |
| `INITIAL_EMPLOYEE_CODE` | **code réel de l'employé** |
| `INITIAL_OWNER_NAME` | nom affiché du propriétaire |
| `INITIAL_EMPLOYEE_NAME` | nom affiché de l'employé |
| `ALLOW_CODE_RESET` | `false` en production |
| `MAIL_MAILER` | `log` |

`INITIAL_*` ne sert qu'au premier seed. Le seeder est idempotent : une
réexécution ne réinitialise pas les utilisateurs existants.

## 4. Premier déploiement

1. Déployer le service. Render construit l'image Docker ; c'est la première
   validation réelle du Dockerfile (le poste de développement n'a pas la
   virtualisation WSL2/Hyper-V nécessaire à Docker Desktop).
2. Vérifier `/up` (200) puis `/api/v1/health` (`status: ok`).
3. Vérifier les logs de la commande de pré-déploiement (migrations + seed).
4. Se connecter avec le code propriétaire réel sur l'**appareil primaire**.
   La réponse doit indiquer `bootstrap_required: true` sur une base vide.
5. L'appareil primaire pousse ses données locales existantes (backfill), puis
   récupère une plage de numéros au-dessus des numéros legacy.
6. Vérifier `GET /sync/state` : `bootstrap_required: false`, révision > 0,
   plage `FAC` et `DEV` allouée.
7. Onboarder les autres appareils **un par un**, en les laissant tirer les
   données avant de créer de nouveaux documents.

Si Render ne prend pas en charge `preDeployCommand` pour les services Docker,
exécuter dans le Shell Render :

```bash
php artisan migrate --force
php artisan db:seed --force
```

## 5. Client Flutter

Build connecté :

```bash
flutter build web --release \
  --dart-define=SYNC_BASE_URL=https://api.example.bj/api/v1

flutter build apk --release \
  --dart-define=SYNC_BASE_URL=https://api.example.bj/api/v1
```

- Servir le Web **en HTTPS** : `flutter_secure_storage` exige un contexte
  sécurisé en production.
- Ajouter l'URL du client Web dans `CORS_ALLOWED_ORIGINS`.
- Pour un téléphone physique, l'URL doit être accessible depuis Internet ;
  `10.0.2.2` ne sert qu'à l'émulateur Android.
- Sans `SYNC_BASE_URL`, le build reste 100 % local et ne contacte jamais le
  serveur.

## 6. Sécurité et exploitation

- `APP_DEBUG=false`, `APP_ENV=production`, HTTPS obligatoire.
- Secrets uniquement dans Render/R2 ; `.env` n'est jamais commité.
- CORS restreint au domaine du client Web (pas `*` en production).
- Limitation de débit : login 10/min par IP+appareil, sync 60/min.
- Tokens Sanctum révocables par appareil ; un nouveau login sur le même
  appareil révoque l'ancien token.
- Codes par défaut à changer avant mise en service ; politique 6–8 chiffres.
- R2 privé ; URLs signées de 5 minutes ; le bucket n'est jamais public.
- Sauvegardes : backups Render + PITR sur l'offre payante. Tester une
  restauration avant l'ouverture au client.
- Surveiller `/up`, les logs `stderr`, les erreurs 429/5xx, et la taille de la
  base.
- Conserver les tombstones et la table `revisions` (petite volumétrie).
  `sync_operations` peut être purgé au-delà de 180 jours.

## 7. Reprise après incident

1. Restaurer PostgreSQL depuis la sauvegarde Render.
2. Vérifier `/api/v1/health`.
3. Les clients dont le token a été perdu ou l'appareil révoqué doivent se
   reconnecter en ligne avec leur code.
4. Le curseur de pull est local : un appareil peut rejouer le pull depuis 0
   sans double création (idempotence par UUID et révisions).
5. Les opérations `dead` restent visibles dans Paramètres → Synchronisation ;
   les corriger ou les abandonner avant de considérer la reprise terminée.

## 8. Développement local sans Docker

Le poste actuel n'a pas la virtualisation WSL2/Hyper-V active. Le backend se
lance avec PHP 8.4 et PostgreSQL portables :

```powershell
cd D:\gest-stock\backend
.\scripts\dev.ps1          # PostgreSQL + migrations + seed + artisan serve
.\scripts\dev.ps1 -Fresh   # base recréée
```

Voir `README.md`. Le `docker-compose.yml` est fourni pour une machine où
Docker fonctionne ; il n'a pas été exécuté sur ce poste.
