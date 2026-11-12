# Poteau Teck — gestion de location

Application de gestion de location de matériels pour **ETS Poteau Teck**
(Savè, Bénin) : matériels, stock, clients, factures, devis, paiements,
retours, alertes, bilans, notes et PDF.

## Contenu du dépôt

| Dossier | Contenu |
| --- | --- |
| `poteau_teck/` | Application Flutter local-first (Hive/IndexedDB), Android et Web |
| `backend/` | API Laravel 13, PostgreSQL, synchronisation, PDF R2 |
| `cahier de charge/` | Documents de référence du projet |

L'application fonctionne **sans backend**. La synchronisation est optionnelle
et s'active au build avec `--dart-define=SYNC_BASE_URL=...`.

## Documentation

- [Application Flutter](poteau_teck/README.md) — fonctionnalités, builds,
  tests, synchronisation côté client.
- [Backend](backend/README.md) — démarrage local, tests, API.
- [Contrat de synchronisation](backend/docs/SYNC.md)
- [API](backend/docs/API.md)
- [Déploiement Render/R2](backend/docs/DEPLOYMENT.md)

## Vérifications récentes

- Backend : `php artisan test` → **36 tests / 313 assertions**.
- Flutter : `flutter test` → **27 tests**.
- E2E : matériel, facture, second appareil, création hors ligne puis reprise,
  paramètres d'un nouvel appareil.

Les secrets (`.env`, clés R2, keystore Android) ne sont jamais versionnés.
