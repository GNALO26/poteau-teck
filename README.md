# Poteau Teck — gestion de location

Application de gestion de location de matériels pour **ETS Poteau Teck**
(Savè, Bénin) : matériels, stock, clients, factures, devis, paiements,
retours, alertes, bilans, notes et PDF.

## Contenu du dépôt

| Dossier | Contenu |
| --- | --- |
| `poteau_teck/` | Application Flutter local-first (Hive/IndexedDB), Android et Web |
| `backend/` | API Laravel 13, MongoDB, synchronisation, PDF local (R2 reporté) |
| `cahier de charge/` | Documents de référence du projet |

L'application fonctionne **sans backend**. La synchronisation est optionnelle
et s'active au build avec `--dart-define=SYNC_BASE_URL=...`.

## Documentation

- [Application Flutter](poteau_teck/README.md) — fonctionnalités, builds,
  tests, synchronisation côté client.
- [Backend](backend/README.md) — démarrage local, tests, API.
- [Contrat de synchronisation](backend/docs/SYNC.md)
- [API](backend/docs/API.md)
- [Déploiement Render + MongoDB Atlas](backend/docs/DEPLOYMENT.md)

## Vérifications récentes

- Backend : `php artisan test` → **42 tests / 398 assertions** (MongoDB local).
- Flutter : `flutter test` → **27 tests** ; `flutter analyze` sans erreur.
- Comptes nominatifs : création/renommage/désactivation d'employés côté
  serveur et côté application (Paramètres → Codes d'accès), empreintes hors
  ligne multiples par appareil, authentification hors ligne par code
  personnel.
- E2E Playwright (à rejouer après redémarrage du serveur local MongoDB) :
  matériel, facture, second appareil, création hors ligne puis reprise,
  paramètres d'un nouvel appareil.

Les secrets (`.env`, clés R2, URI Atlas, keystore Android) ne sont jamais
versionnés. `MONGODB_URI` peut exister dans l'environnement global du poste
(Atlas) : l'application lit **`MONGODB_DSN`** pour éviter toute connexion
accidentelle à la production.
