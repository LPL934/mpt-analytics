# Inventaire des données

> Jalon 0. Pour chaque table du produit utile à l'analyse : ce qu'on en extrait, ce qu'on n'en extrait jamais, et la table brute correspondante dans l'entrepôt. Le simulateur produit exactement les mêmes tables brutes (voir `contracts/raw_tables.yaml`).

Légende de la colonne « Extrait » : ✅ extrait tel quel · 🔑 remplacé par un HMAC · 🔢 transformé en indicateur non personnel · ❌ jamais extrait.

## Tables du produit

### `organizations` → `raw.orgs`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `clerk_org_id` | 🔑 `org_key` | |
| `name` | ❌ | sert seulement, côté produit, à la classification du métier (jalon 2) |
| `depot_address`, `depot_lat`, `depot_lng` | ❌ | |
| `working_days` | ✅ | |
| `plan`, `launch_member` | ✅ | |
| `created_at`, `deleted_at` | ✅ | `deleted_at` déclenche la purge dans l'entrepôt |
| `metier` (jalon 2) | ✅ | |

### `drivers` → `raw.drivers`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `id` | 🔑 `driver_key` | |
| `organization_id` | 🔑 `org_key` | |
| `name`, `email`, `phone`, `home_address`, `home_lat`, `home_lng` | ❌ | |
| `email`, `phone` | 🔢 `has_email`, `has_phone` | booléens |
| `vehicle_type`, `start_mode`, `work_start_time`, `work_end_time` | ✅ | |
| `preferred_sector` | ❌ | texte libre saisi par l'utilisateur, peut contenir un nom de quartier ou de personne |
| `is_active`, `archived_at`, `created_at` | ✅ | |

### `published_routes` → `raw.routes`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `id` | 🔑 `route_key` | |
| `organization_id`, `driver_id` | 🔑 | |
| `date` | ✅ `route_date` | |
| `stops_count`, `distance_km`, `duration_min` | ✅ | métriques en clair depuis le lot 5b |
| `payload`, `payload_enc` | ❌ | contient noms et adresses |
| `published_at` | ✅ | |
| `published_by` | ❌ | identifiant Clerk d'une personne |

### `stop_facts` (jalon 2) → `raw.stop_facts`

Une ligne par arrêt publié, créée et remplacée à chaque publication. Uniquement des champs non personnels : rang, heure d'arrivée prévue, début et fin de créneau, retard prévu, minutes depuis l'arrêt précédent, géocodage approché, re-livraison et motif. Le détail est dans le plan du jalon 2.

### `stop_status` → `raw.stop_status`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `id` | 🔑 | |
| `published_route_id` | 🔑 `route_key` | |
| `stop_id` | 🔑 `stop_key` | identifiant généré par le navigateur, haché quand même |
| `status`, `updated_at` | ✅ | |
| `redelivery_date` | ✅ | |
| `redelivery_at` | 🔢 `redelivery_has_time` | |
| `note` | ❌ | texte libre chiffré du livreur |
| `client_event_id` | ❌ | technique |

### `stop_status_history` (jalon 2) → `raw.stop_status_history`

Une ligne par changement de statut : `stop_key`, `route_key`, `status`, `changed_at`.

### `product_events` → `raw.product_events`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `id` | ✅ `event_id` | UUID technique, non personnel |
| `org_id` | 🔑 `org_key` | nul pour les utilisateurs sans compte |
| `event`, `props`, `created_at` | ✅ | `props` est déjà filtré par liste blanche côté serveur |
| `props.device_id` (jalon 2) | 🔑 `device_key` | uniquement si consentement |

### `org_audit_log` → `raw.audit_events`

`org_key` 🔑, `action` ✅, `created_at` ✅. `actor_user_id` et `target` ❌ (identifiants de personnes, adresses e-mail d'invitation).

### `org_member_roles` → `raw.member_roles`

`org_key` 🔑, `role` ✅. Identifiant du membre ❌ : seul le nombre de membres par rôle est extrait.

### `feedback` → `raw.feedback`

| Colonne | Extrait | Remarque |
| --- | --- | --- |
| `id` | ✅ `feedback_id` | |
| `user_id`, `session_id` | 🔑 | |
| `metier`, `outil_precedent`, `frequence` | ✅ | |
| `rating_*` | ✅ | |
| `comment_optim`, `comment_ui`, `manque`, `outil_precedent_detail` | 🔢 filtré | passés par le filtre de données personnelles avant export |
| `email` | ❌ | |
| `panier_moyen_tranche`, `prix_max_mensuel` (jalon 2, ajout 6) | ✅ | réponses fermées |
| `context` | ✅ | indicateurs techniques de la tournée (nombre d'arrêts, km…) |
| `created_at` | ✅ | |

## Tables jamais extraites

`contacts` (annuaire clients : noms, adresses, téléphones), `profiles` (adresse d'entrepôt), `driver_tokens` (secrets d'accès livreurs), `push_subscriptions` (clés de notification), `shares`, `planning_sessions` (contenu chiffré ; seuls des comptages par jour peuvent être extraits si besoin), `legacy_solo_archive`.

## Hors Supabase

| Source | Usage | Décision |
| --- | --- | --- |
| Google Analytics 4 | trafic du site, SEO | hors périmètre pour l'instant |
| Vercel Analytics | performance | hors périmètre |
| `localStorage` des utilisateurs sans compte | — | jamais lu : seuls les événements envoyés à `/api/events` existent côté serveur |
