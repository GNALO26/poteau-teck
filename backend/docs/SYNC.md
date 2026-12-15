# Poteau Teck — contrat de synchronisation v1

Cette spécification est le contrat entre l'application Flutter et l'API
Laravel. Elle est gelée pour la version 1 du backend.

## Principes

- L'application reste **local-first** : sans `SYNC_BASE_URL`, aucun appel
  réseau n'est effectué.
- Toutes les écritures métier passent par `POST /api/v1/sync/push`. Il n'y a
  pas d'API CRUD d'écriture parallèle : un seul chemin garantit les révisions,
  l'idempotence et la résolution des conflits.
- Le serveur attribue un **curseur global** (`revisions.id`) à chaque mutation
  acceptée. Les clients tirent les changements avec `GET /sync/pull`.
- Les documents sont un **agrégat LWW** (en-tête, lignes, contacts). Les
  paiements, retours, mouvements et entrées d'audit sont **append-only** :
  jamais modifiés ni supprimés.
- Les dates calendaires sont envoyées en `YYYY-MM-DD` ; les instants en
  ISO 8601 UTC.

## Authentification

```http
POST /api/v1/auth/login
Content-Type: application/json

{
  "code": "123456",
  "device": {
    "id": "8f14e45f-ceea-467f-a3d1-3a0b6d1f0b4e",
    "name": "Téléphone boutique",
    "platform": "android",
    "app_version": "1.0.0"
  }
}
```

Réponse :

```json
{
  "token": "1|...",
  "token_expires_at": "2027-02-09T10:00:00+00:00",
  "user": {"id": "...", "name": "Armel", "role": "owner",
           "must_change_code": false},
  "device": {"id": "...", "name": "...", "platform": "android",
             "app_version": "1.0.0"},
  "settings": { "...": "..." },
  "offline_codes": [
    {"id": "00000000-0000-0000-0000-000000000101", "role": "owner",
     "name": "Armel", "is_active": true, "code_version": 2,
     "offline_salt": "...", "offline_hash": "...",
     "must_change_code": false, "updated_at": "...", "server_revision": 7},
    {"id": "00000000-0000-0000-0000-000000000102", "role": "employee",
     "name": "Awa Dossou", "is_active": true, "code_version": 1,
     "offline_salt": "...", "offline_hash": "...",
     "must_change_code": false, "updated_at": "...", "server_revision": 9}
  ],
  "code_policy": {"min_length": 6, "max_length": 8,
                  "must_change_code": false},
  "number_ranges": [{"id": "...", "document_type": "invoice",
                     "prefix": "FAC", "start": 201, "end": 400,
                     "status": "active"}],
  "bootstrap_required": false,
  "server_revision": 12,
  "server_time": "2026-11-11T10:00:00+00:00"
}
```

Les routes protégées exigent :

```http
Authorization: Bearer <token>
X-Device-Id: <uuid de l'appareil>
Accept: application/json
```

Un token est lié à un appareil. Une nouvelle connexion sur le même appareil
révoque l'ancien token. Le propriétaire peut révoquer un appareil
(`DELETE /auth/devices/{id}`) : les tokens correspondants sont supprimés.

### Première connexion

Un appareil neuf avec une API configurée doit se connecter **en ligne** au
moins une fois. Ensuite, la vérification locale du code fonctionne hors ligne
grâce aux empreintes `offline_salt` / `offline_hash` (SHA-256 + sel, format
utilisé par l'application).

## Push

```http
POST /api/v1/sync/push
Authorization: Bearer <token>
X-Device-Id: <uuid>
Content-Type: application/json

{
  "schema_version": 1,
  "device_id": "8f14e45f-ceea-467f-a3d1-3a0b6d1f0b4e",
  "batch_id": "5b2a...",
  "bootstrap": false,
  "operations": [
    {
      "op_id": "e1c4...",
      "action": "upsert",
      "entity": "material",
      "entity_id": "3b1e...",
      "client_updated_at": "2026-11-11T10:00:00.000Z",
      "payload": {"id": "3b1e...", "name": "Chandelle 3,20 m",
                  "total_quantity": 100, "is_active": true,
                  "created_at": "2026-11-01T09:00:00.000Z"}
    }
  ]
}
```

- `operations` : 1 à 100 opérations.
- `entity` : `settings`, `material`, `client`, `document`, `note`,
  `audit_entry`, `stock_movement`.
- `action` : `upsert` ou `delete`.
- `client_updated_at` : instant ISO 8601 UTC, obligatoire pour les entités
  LWW.

Réponse :

```json
{
  "results": [
    {"op_id": "e1c4...", "status": "applied", "revision": 13,
     "payload": {"...": "..."}}
  ],
  "server_revision": 13,
  "server_time": "2026-11-11T10:00:01+00:00"
}
```

`status` vaut :

| Statut | Sens |
| --- | --- |
| `applied` | appliqué, révision attribuée |
| `duplicate` | opération déjà appliquée (même contenu) |
| `conflict` | version serveur plus récente ; `payload` contient la version serveur |
| `rejected` | refus métier ; `error_code` et `message` sont fournis |

### Idempotence

`op_id` est la clé primaire de `sync_operations`. Rejouer le même `op_id`
avec le même contenu renvoie le résultat mémorisé, sans nouvelle révision.
Le même `op_id` avec un contenu différent est refusé (`OP_ID_REUSED`).

### LWW

Le couple `(client_updated_at, origin_device_id)` départage deux versions :
le timestamp le plus récent gagne ; à timestamp égal, l'identifiant
d'appareil le plus grand gagne. L'application rend son horodatage local
strictement croissant par entité. Un timestamp à plus de 24 h dans le futur
est ramené à l'heure serveur et un conflit `clock_skew` est enregistré.

### Documents

Le payload d'un document contient l'en-tête, `lines`, `contacts`, `payments`
et `returns`. L'en-tête, les lignes et les contacts suivent le LWW. Les
paiements et retours sont **insérés par UUID s'ils n'existent pas** ; un
paiement/retour existant n'est jamais modifié ni supprimé, même si l'en-tête
perd le LWW. Un doublon d'ID avec un contenu différent est signalé
(`append_mismatch`).

Règles :

- Devis : aucun paiement, retour ou fermeture ; aucun effet sur le stock.
- Facture fermée : aucune modification, aucun nouveau paiement/retour ; seule
  la suppression douce (propriétaire) reste possible.
- Fermeture : tout le matériel loué doit être rendu et le reste à payer doit
  être nul (un trop-perçu est accepté).
- Ligne vendue : sortie définitive, aucun retour attendu.
- Une ligne avec retours ne peut pas être supprimée ; elle est conservée et
  un conflit est enregistré.

### Stock

Le stock n'est jamais un compteur : il est recalculé depuis les factures
(lignes + retours), les devis exclus, les documents supprimés inclus.

À la réception d'une facture :

1. le serveur calcule le disponible par matériel ;
2. si la quantité demandée dépasse le disponible, l'opération est **acceptée
   quand même** (la location est réelle), `stock_to_verify` passe à `true` et
   un conflit `stock` est créé ;
3. le propriétaire efface le drapeau via `POST /documents/{id}/verify-stock`.

### Numéros

Format accepté : `FAC-0001` (facture) ou `DEV-0001` (devis), au moins 4
chiffres. Un numéro doit :

- être unique pour son type ;
- appartenir à une plage réservée à l'appareil, sauf import initial
  `bootstrap=true` ;
- ne jamais changer après création.

Un doublon ou un numéro hors plage renvoie un conflit explicite ; il n'y a
jamais de renumérotation silencieuse.

### Paramètres

Le payload `settings` contient l'identité de l'entreprise, les textes, le
logo en base64 (≤ 1,5 Mo) et les noms affichés. Les compteurs locaux
`facNext` / `devNext` sont exclus du format et ne sont jamais écrasés par un
pull.

### Audit et mouvements

`audit_entry` et `stock_movement` sont append-only : le serveur insère la
ligne si son UUID n'existe pas, sinon renvoie la version existante. L'audit
poussé par le client est une trace fonctionnelle ; le serveur ajoute ses
propres conflits et actions sensibles.

### Codes d'erreur principaux

| Code | Sens |
| --- | --- |
| `VALIDATION` | payload invalide |
| `OWNER_ONLY` | action réservée au propriétaire |
| `NUMBER_DUPLICATE` | numéro déjà utilisé |
| `NUMBER_NOT_IN_RANGE` | numéro hors plage de l'appareil |
| `NUMBER_IMMUTABLE` | tentative de changement de numéro |
| `DOCUMENT_CLOSED` | document fermé |
| `DOCUMENT_CLOSE_INVALID` | fermeture impossible |
| `DOCUMENT_DELETED` | document supprimé |
| `TYPE_CHANGED` | changement de type interdit |
| `ORIGIN_DUPLICATE` | devis déjà transformé |
| `MATERIAL_QUANTITY_TOO_LOW` | stock total inférieur aux sorties |
| `RETURN_LINE_MISSING` | ligne de retour inconnue |
| `OVER_RETURN` | retour supérieur à la quantité |
| `STALE_WRITE` | version serveur plus récente |
| `OP_ID_REUSED` | op_id réutilisé avec un autre contenu |
| `DEVICE_MISMATCH` | appareil différent du token |

## Pull

```http
GET /api/v1/sync/pull?cursor=12&limit=200
Authorization: Bearer <token>
X-Device-Id: <uuid>
```

```json
{
  "cursor": 14,
  "has_more": false,
  "changes": [
    {"revision": 13, "entity": "material", "id": "3b1e...",
     "deleted": false, "data": {"...": "..."}},
    {"revision": 14, "entity": "note", "id": "9a1c...",
     "deleted": true, "data": null}
  ],
  "server_time": "2026-11-11T10:00:02+00:00"
}
```

- Le curseur est la dernière révision appliquée. Le client le persiste et le
  renvoie au prochain pull.
- Les tombstones sont représentées par `deleted: true`. Pour un document, le
  payload est conservé (avec `is_deleted: true`) afin que le stock et les
  bilans restent corrects. Pour un matériel/client/note supprimé, `data` vaut
  `null` et le client supprime la ligne locale.
- Un **employé** ne reçoit pas les entrées `audit_entry` ; le curseur avance
  quand même. Si l'appareil passe employé → propriétaire, remettre le
  curseur à zéro pour récupérer l'historique.
- Le client applique un changement seulement si sa version locale n'est pas
  plus récente que `client_updated_at` ; sinon il conserve sa version et son
  opération en attente.

## Amorçage

- La réponse de login contient `bootstrap_required` (serveur vide) et les
  plages actives de l'appareil.
- **Premier appareil** : après le login, il pousse ses données locales
  (`bootstrap=true`) avant de tirer. C'est l'appareil primaire.
- **Lectures initiales d'un appareil neuf** : le client
  (« reconciler ») envoie d'abord ses données locales éventuelles, puis tire
  le serveur. Un drapeau local `sync_initialized` évite de répéter le
  backfill.
- L'application réconcilie au démarrage les hash des entités avec
  `sync_meta` pour rattraper une écriture dont l'outbox aurait été perdue.
- `POST /sync/preflight` compare une liste de numéros au serveur et renvoie
  les doublons avant un import important.
- Les plages sont allouées après l'import, au-dessus du plus grand numéro
  legacy reçu.

## Plages de numéros

```http
POST /api/v1/number-ranges/allocate
{"document_type": "invoice", "request_id": "uuid"}
```

- Taille : 200 numéros par appareil et par type.
- `request_id` rend l'allocation idempotente.
- Le client demande une nouvelle plage quand il reste moins de 20 numéros.
- En mode synchronisé, une plage épuisée hors ligne **bloque la création** du
  document avec un message clair ; l'utilisateur se reconnecte pour obtenir
  une plage.

## Comptes nominatifs et codes d'accès

Chaque employé possède un compte nominatif (`name`, `role=employee`) et un
code personnel unique. Le propriétaire gère les comptes en ligne :

- `GET /users` : liste des comptes (sans aucun hachage).
- `POST /users` : crée un employé (`name`, `code` 6–8 chiffres unique).
- `PATCH /users/{id}` : renomme (`name`) ou active/désactive (`is_active`).
  La désactivation révoque les tokens du compte et le retire des
  `offline_codes` ; ses documents/audits restent conservés.
- `PUT /users/{id}/code` : change le code personnel d'un employé
  (`current_code` du propriétaire, `new_code`). Les tokens de l'employé sont
  révoqués pour forcer une reconnexion.

Codes historiques (toujours acceptés pour le propriétaire) :

- `PUT /auth/codes` : propriétaire, `current_code`, `new_code`, et soit
  `target_role` (`owner`, ou `employee` s'il n'existe qu'un seul employé
  actif), soit `target_user_id`.
- `POST /auth/codes/reset` : propriétaire, `current_code`, et soit
  `target_role` (`owner`, `employee`, ou `all` uniquement s'il existe au plus
  un employé actif), soit `target_user_id`. Réinitialise aux codes de
  `INITIAL_OWNER_CODE` / `INITIAL_EMPLOYEE_CODE` avec
  `must_change_code=true`.

Chaque création, renommage, désactivation ou changement de code crée une
révision `user_codes`. Le pull renvoie l'état complet du compte
(`id`, `role`, `name`, `is_active`, `code_version`, empreintes, etc.) : les
appareils mettent à jour leur liste hors ligne (un compte inactif est retiré).
En mode synchronisé, ces opérations se font **en ligne**. Hors ligne, la
connexion compare le code saisi aux empreintes des comptes actifs de
l'appareil et restaure l'identité (`id`, `nom`, `rôle`) correspondante.

La politique de code (`code_policy`) est renvoyée au login. En production,
`CODE_MIN_LENGTH=6` ; les codes par défaut sont marqués
`must_change_code`.

## Limites

| Limite | Valeur |
| --- | --- |
| Opérations par push | 100 |
| Changements par pull | 200 (max 500) |
| Décalage d'horloge accepté | 24 h |
| Logo | 1,5 Mo décodé |
| PDF | 10 Mo |

## Résolution des conflits

Les conflits sont conservés dans `sync_conflicts` et exposés au propriétaire :

- `stock` : disponible négatif ; résolu par `verify-stock` ou une correction ;
- `over_payment` : paiements supérieurs au montant à payer ;
- `over_return` : retours supérieurs à la quantité ;
- `line_with_returns` : ligne avec retours retirée d'une modification ;
- `number_duplicate` : numéro déjà utilisé ;
- `clock_skew` : horloge cliente trop avancée ;
- `document_closed` : écriture sur un document fermé ;
- `append_mismatch` : paiement/retour existant avec un contenu différent.

`GET /conflicts` et `POST /conflicts/{id}/resolve` sont réservés au
propriétaire.
