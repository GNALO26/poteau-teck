# API Poteau Teck — v1

Base : `https://api.example.bj/api/v1` (en local :
`http://127.0.0.1:8000/api/v1`).

Toutes les réponses sont en JSON. Les routes protégées exigent :

```
Authorization: Bearer <token>
X-Device-Id: <uuid de l'appareil>
Accept: application/json
```

Le contrat de synchronisation complet (idempotence, LWW, conflits,
amorçage) est dans [SYNC.md](SYNC.md).

## Santé

| Méthode | Route | Auth | Description |
| --- | --- | --- | --- |
| GET | `/up` | non | healthcheck Render |
| GET | `/api/v1/health` | non | DB + cache |

```bash
curl http://127.0.0.1:8000/api/v1/health
```

## Authentification

| Méthode | Route | Rôle |
| --- | --- | --- |
| POST | `/auth/login` | public |
| POST | `/auth/logout` | authentifié |
| GET | `/auth/me` | authentifié |
| GET | `/auth/credentials` | authentifié |
| PUT | `/auth/codes` | propriétaire |
| POST | `/auth/codes/reset` | propriétaire |
| GET | `/auth/devices` | propriétaire |
| DELETE | `/auth/devices/{id}` | propriétaire |

```bash
curl -X POST http://127.0.0.1:8000/api/v1/auth/login \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json' \
  -d '{"code":"1234","device":{"id":"11111111-1111-4111-8111-111111111111","name":"Test","platform":"windows"}}'
```

```bash
curl http://127.0.0.1:8000/api/v1/auth/me \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Accept: application/json'
```

Changement de code (le code actuel est celui du propriétaire) :

```bash
curl -X PUT http://127.0.0.1:8000/api/v1/auth/codes \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Content-Type: application/json' \
  -d '{"current_code":"123456","target_role":"owner","new_code":"654321"}'
```

`target_user_id` peut remplacer `target_role` pour cibler un compte précis.
Réinitialisation d'un code aux valeurs `INITIAL_*` :

```bash
curl -X POST http://127.0.0.1:8000/api/v1/auth/codes/reset \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Content-Type: application/json' \
  -d '{"current_code":"654321","target_role":"owner"}'
```

## Comptes nominatifs (propriétaire)

| Méthode | Route | Rôle | Description |
| --- | --- | --- | --- |
| GET | `/users` | propriétaire | lister les comptes (sans hachage) |
| POST | `/users` | propriétaire | créer un employé nominatif (`name`, `code`) |
| PATCH | `/users/{id}` | propriétaire | renommer (`name`), désactiver/réactiver (`is_active`) |
| PUT | `/users/{id}/code` | propriétaire | changer le code personnel d'un employé (`current_code`, `new_code`) |

Créer un employé :

```bash
curl -X POST http://127.0.0.1:8000/api/v1/users \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Content-Type: application/json' \
  -d '{"name":"Awa Dossou","code":"246810"}'
```

La réponse contient `user` (sans secrets), `offline_codes` et `code_policy`
pour mettre à jour l'appareil. Chaque employé se connecte ensuite avec son
propre code ; les documents, paiements, retours, notes et audits portent son
nom. Désactiver un employé révoque ses tokens et le retire des empreintes
hors ligne ; seul le propriétaire peut gérer les comptes et le compte
propriétaire n'est pas modifiable par ces routes.

## Synchronisation

| Méthode | Route | Description |
| --- | --- | --- |
| POST | `/sync/push` | pousser un lot d'opérations |
| GET | `/sync/pull?cursor=&limit=` | tirer les changements |
| GET | `/sync/state` | révision, amorçage, conflits, plages |
| POST | `/sync/preflight` | vérifier des numéros avant import |
| POST | `/number-ranges/allocate` | réserver une plage |
| GET | `/number-ranges` | lister les plages (propriétaire) |

Exemple de push :

```bash
curl -X POST http://127.0.0.1:8000/api/v1/sync/push \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Content-Type: application/json' \
  -d '{
    "schema_version": 1,
    "device_id": "'"$DEVICE_ID"'",
    "operations": [{
      "op_id": "'"$(uuidgen)"'",
      "action": "upsert",
      "entity": "material",
      "entity_id": "3b1e2c9a-0000-4000-8000-000000000001",
      "client_updated_at": "2026-11-11T10:00:00.000Z",
      "payload": {
        "id": "3b1e2c9a-0000-4000-8000-000000000001",
        "name": "Chandelle 3,20 m",
        "total_quantity": 100,
        "is_active": true
      }
    }]
  }'
```

```bash
curl 'http://127.0.0.1:8000/api/v1/sync/pull?cursor=0&limit=200' \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Accept: application/json'
```

## Lecture métier

| Méthode | Route | Rôle | Filtres |
| --- | --- | --- | --- |
| GET | `/settings` | tous | — |
| GET | `/materials` | tous | `search`, `include_inactive`, `per_page` |
| GET | `/materials/{id}` | tous | — |
| GET | `/clients` | tous | `search`, `per_page` |
| GET | `/clients/{id}` | tous | — |
| GET | `/documents` | tous | `type`, `status`, `client_id`, `from`, `to`, `search`, `include_deleted` (propriétaire), `per_page` |
| GET | `/documents/{id}` | tous | — |
| GET | `/documents/{id}/audit` | propriétaire | — |
| GET | `/notes` | tous | `per_page` |
| GET | `/notes/{id}` | tous | — |
| GET | `/stock` | tous | — |
| GET | `/bilans?from=&to=` | propriétaire | dates obligatoires |

Les écritures métier ne passent **pas** par ces routes : utilisez
`/sync/push`. Ces lectures servent au diagnostic, aux bilans et à un futur
tableau de bord.

## Documents : actions propriétaire

| Méthode | Route | Description |
| --- | --- | --- |
| POST | `/documents/{id}/verify-stock` | effacer `stock_to_verify` et résoudre les conflits de stock |
| POST | `/documents/{id}/pdf` | archiver un PDF (multipart `file`) |
| GET | `/documents/{id}/pdf` | télécharger le PDF local ou obtenir une URL R2 signée |

```bash
curl -X POST http://127.0.0.1:8000/api/v1/documents/$DOC_ID/pdf \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -F "file=@facture.pdf;type=application/pdf"
```

## Conflits

| Méthode | Route | Rôle |
| --- | --- | --- |
| GET | `/conflicts` | propriétaire |
| POST | `/conflicts/{id}/resolve` | propriétaire |

```bash
curl 'http://127.0.0.1:8000/api/v1/conflicts?resolved=0' \
  -H "Authorization: Bearer $TOKEN" \
  -H "X-Device-Id: $DEVICE_ID" \
  -H 'Accept: application/json'
```

## Codes HTTP

- `200` : lecture ou opération acceptée ;
- `201` : PDF archivé ;
- `204` : suppression/déconnexion ;
- `401` : token absent, expiré ou appareil révoqué ;
- `403` : rôle insuffisant ;
- `404` : ressource absente ;
- `422` : validation (login, payload, pagination) ;
- `429` : trop de tentatives (login, sync).
