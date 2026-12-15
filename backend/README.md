# Poteau Teck — backend Laravel 13

Backend de synchronisation de l'application Flutter **Poteau Teck** (ETS
Poteau Teck, Savè, Bénin). L'application reste local-first : le serveur ajoute
la sauvegarde centrale, le multi-appareils, les plages de numéros, le contrôle
de stock consolidé et les comptes employés nominatifs.

## Stack

- PHP 8.4, Laravel 13, **MongoDB 8** via `mongodb/laravel-mongodb` 5.13
- Sanctum (tokens par appareil), rôles `owner`/`employee` portés par le modèle
  `User` (Spatie Permission supprimé)
- API `/api/v1`, synchronisation push/pull avec révisions et conflits
- PDF : disque local (`PDF_DISK=local`) ; Cloudflare R2 reporté
- Docker pour Render (extension `mongodb` compilée dans l'image) ;
  développement natif sur ce poste (virtualisation WSL2/Hyper-V désactivée)
- Base gérée sur **MongoDB Atlas** en production ; MongoDB 8 local en
  développement (replica set `rs0`, port 27018, pour les transactions)

## Démarrage local (sans Docker)

Outils installés sur ce poste :

- PHP 8.4.27 NTS + extension `mongodb` 2.5.10 : `tools\php84`
- MongoDB 8.0 : `C:\Program Files\MongoDB\Server\8.0\bin\mongod.exe`
- données MongoDB : `D:\gest-stock\data\mongo` (port **27018**)

```powershell
cd D:\gest-stock\backend

# MongoDB (replica set) + index/seed + serveur Laravel
.\scripts\dev.ps1

# Base locale supprimée puis recréée
.\scripts\dev.ps1 -Fresh

# Uniquement MongoDB
.\scripts\dev-mongo.ps1 start
.\scripts\dev-mongo.ps1 status
.\scripts\dev-mongo.ps1 stop
```

`php artisan poteau:setup` crée les collections et index MongoDB de façon
idempotente, puis lance les seeders (compteur de révisions, ville, paramètres,
utilisateurs initiaux, séquences de numéros). Il n'y a plus de migrations SQL :
`database/migrations/` est vide et `php artisan migrate` n'est plus utilisé.

L'API écoute sur `http://127.0.0.1:8000/api/v1` ; healthcheck `/up` et
`/api/v1/health`.

Le fichier `.env` local pointe sur MongoDB local via **`MONGODB_DSN`**
(`mongodb://127.0.0.1:27018/?replicaSet=rs0`) et la base `poteau_teck`.
La variable s'appelle `MONGODB_DSN` et non `MONGODB_URI` pour ne pas entrer en
conflit avec une variable d'environnement globale de la machine. Les codes de
développement sont `1234` (propriétaire) et `5678` (employé), marqués
`must_change_code`. En production, seul le propriétaire est seedé
(`INITIAL_OWNER_CODE`) ; l'employé initial n'est créé que si
`INITIAL_EMPLOYEE_CODE` est fourni, et les employés se créent ensuite dans
l'application (Paramètres → Codes d'accès).

### Tests

```powershell
$env:PATH = 'D:\gest-stock\tools\php84;' + $env:PATH
php artisan test
```

Les tests utilisent la base MongoDB `poteau_teck_test` (port 27018), configurée
dans `phpunit.xml` via `MONGODB_DSN` / `MONGODB_DATABASE`. Chaque test vide les
collections locales (jamais Atlas). Au dernier contrôle : **42 tests,
398 assertions**.

## API et synchronisation

- Contrat complet : [`docs/SYNC.md`](docs/SYNC.md)
- Référence des routes et exemples `curl` : [`docs/API.md`](docs/API.md)
- Déploiement Render + MongoDB Atlas : [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md)

Résumé :

1. `POST /api/v1/auth/login` avec le code personnel et l'appareil → token
   Sanctum, paramètres, empreintes hors ligne de tous les comptes actifs,
   politique de code, plages actives.
2. Toutes les écritures métier passent par `POST /api/v1/sync/push`.
3. `GET /api/v1/sync/pull?cursor=` renvoie les changements par révision
   (curseur global `revision` géré par un compteur atomique MongoDB).
4. Les documents sont un agrégat LWW ; paiements, retours, audit et
   mouvements sont append-only.
5. Le stock est recalculé depuis les factures ; un conflit hors ligne est
   accepté puis marqué `stock_to_verify`.
6. Les plages `FAC`/`DEV` sont réservées par appareil (200 numéros).
7. Le propriétaire gère les comptes employés nominatifs via `/users` :
   création avec nom et code personnel, renommage, activation/désactivation,
   changement de code. Le pull propage les changements de compte
   (`user_codes`) à tous les appareils, et la désactivation révoque les
   tokens de l'employé.

## Structure

```
app/
├── Console/Commands/         # poteau:setup (index MongoDB + seed)
├── Enums/                    # rôles, types, statuts, modes de prix
├── Http/Controllers/Api/V1/  # auth, users, sync, lectures, PDF, conflits
├── Http/Middleware/          # vérification appareil + compte actif
├── Models/                   # modèles Eloquent MongoDB, PersonalAccessToken
├── Policies/                 # lecture/droits propriétaire
├── Services/                 # Document, Stock, Bilan, NumberRange, Sync, Auth
└── Support/                  # MongoSchema, WireFormat, CodeHasher, dates
database/seeders/             # seeders idempotents (compteur, ville, settings…)
tests/Feature/                # auth, users, sync, documents, lectures
tests/Unit/                   # LWW
scripts/                      # dev.ps1, dev-mongo.ps1, replica set local
docs/                         # SYNC, API, DEPLOYMENT
```

## Conventions métier

- Montants et quantités en entiers FCFA, jamais de décimaux.
- Dates calendaires stockées en dates BSON (minuit UTC) ; instants en UTC.
- Documents supprimés doucement **inclus** dans le stock et les bilans.
- Devis exclus du stock et des bilans.
- Une facture fermée est en lecture seule ; seule la suppression douce
  propriétaire reste possible.
- Chaque employé a un compte nominatif et un code personnel unique ; son nom
  est enregistré sur les documents, paiements, retours, notes et audits.
- Le code d'accès est vérifié côté serveur en Argon2id et côté appareil en
  SHA-256 + sel pour le hors-ligne.
- Index MongoDB uniques : `(type, number)` sur les documents, origine de
  devis unique partielle, `request_id` des plages, `(type, start_number)`,
  `op_id` des opérations, `revision` des révisions, `(document_id, sha256)`
  des PDF.

## Production

Le fichier `render.yaml` (racine du dépôt) et le `Dockerfile` préparent
Render + MongoDB Atlas (Cloudflare/R2 reporté, PDF sur disque local). Le
déploiement effectif se fait après saisie des vraies clés dans Render/Atlas
(jamais dans le dépôt) et rotation du mot de passe Atlas exposé pendant la
mise au point. Le Dockerfile n'a pas encore été construit sur ce poste : la
première mise en service le validera.

Laravel Boost est installé en dépendance de développement ; ses consignes
sont dans `CLAUDE.md`.
