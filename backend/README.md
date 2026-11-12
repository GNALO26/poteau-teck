# Poteau Teck — backend Laravel 13

Backend de synchronisation de l'application Flutter **Poteau Teck** (ETS
Poteau Teck, Savè, Bénin). L'application reste local-first : le serveur ajoute
la sauvegarde centrale, le multi-appareils, les plages de numéros et le
contrôle de stock consolidé.

## Stack

- PHP 8.4, Laravel 13, PostgreSQL 18
- Sanctum (tokens par appareil), Spatie Permission (propriétaire/employé)
- API `/api/v1`, synchronisation push/pull avec révisions et conflits
- PDF archivés sur Cloudflare R2 (disque `r2`), local en développement
- Docker pour Render ; développement natif sur ce poste (virtualisation
  WSL2/Hyper-V désactivée)

## Démarrage local (sans Docker)

Les binaires portables sont dans `D:\gest-stock\tools` :

- PHP 8.4.27 NTS : `tools\php84\php.exe`
- PostgreSQL 18.6 : `tools\pgsql`
- données PostgreSQL : `D:\gest-stock\data\pg` (port **5433**)

```powershell
cd D:\gest-stock\backend

# PostgreSQL + migrations + seed + serveur
.\scripts\dev.ps1

# Base recréée et reseedée
.\scripts\dev.ps1 -Fresh

# Uniquement la base
.\scripts\dev-postgres.ps1 start
.\scripts\dev-postgres.ps1 stop
```

L'API écoute sur `http://127.0.0.1:8000/api/v1` ; healthcheck `/up` et
`/api/v1/health`.

Le fichier `.env` local est déjà configuré pour la base `poteau_teck`, le port
5433 et `PDF_DISK=local`. Les codes de développement sont `1234`
(propriétaire) et `5678` (employé). Ils sont marqués `must_change_code`.

### Tests

```powershell
$env:PATH = 'D:\gest-stock\tools\php84;' + $env:PATH
php artisan test
```

Les tests utilisent la base `poteau_teck_test` (port 5433), configurée dans
`phpunit.xml`. Au dernier contrôle : **36 tests, 313 assertions**.

## API et synchronisation

- Contrat complet : [`docs/SYNC.md`](docs/SYNC.md)
- Référence des routes et exemples `curl` : [`docs/API.md`](docs/API.md)
- Déploiement Render/R2 : [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md)

Résumé :

1. `POST /api/v1/auth/login` avec le code et l'appareil → token Sanctum,
   paramètres, empreintes hors ligne, politique de code, plages actives.
2. Toutes les écritures métier passent par `POST /api/v1/sync/push`.
3. `GET /api/v1/sync/pull?cursor=` renvoie les changements par révision.
4. Les documents sont un agrégat LWW ; paiements, retours, audit et
   mouvements sont append-only.
5. Le stock est recalculé depuis les factures ; un conflit hors ligne est
   accepté puis marqué `stock_to_verify`.
6. Les plages `FAC`/`DEV` sont réservées par appareil (200 numéros).

## Structure

```
app/
├── Enums/                    # rôles, types, statuts, modes de prix
├── Http/Controllers/Api/V1/  # auth, sync, lectures, PDF, conflits
├── Http/Middleware/          # vérification de l'appareil
├── Models/                   # UUID, relations, casts
├── Policies/                 # lecture/droits propriétaire
├── Services/                 # Document, Stock, Bilan, NumberRange, Sync
└── Support/                  # WireFormat, CodeHasher, dates, hash payload
database/migrations/          # schéma complet
tests/Feature/                # auth, sync, documents, lectures
tests/Unit/                   # LWW
docs/                         # SYNC, API, DEPLOYMENT
```

## Conventions métier

- Montants et quantités en entiers FCFA (`bigint`), jamais de décimaux.
- Dates calendaires `date` ; instants `timestamptz` UTC ; connexion PostgreSQL
  forcée en UTC.
- Documents supprimés doucement **inclus** dans le stock et les bilans.
- Devis exclus du stock et des bilans.
- Une facture fermée est en lecture seule ; seule la suppression douce
  propriétaire reste possible.
- Le code d'accès est vérifié côté serveur en Argon2id et côté appareil en
  SHA-256 + sel pour le hors-ligne.

## Production

Le fichier `render.yaml` et le `Dockerfile` préparent Render/R2. Le
déploiement effectif se fait après fourniture des vraies clés (Render, R2,
domaine, codes du propriétaire). Le Dockerfile n'a pas encore été construit
sur ce poste : la première mise en service le validera.

Laravel Boost est installé en dépendance de développement ; ses consignes
sont dans `CLAUDE.md`.
