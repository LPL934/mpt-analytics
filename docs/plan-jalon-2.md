# Plan du jalon 2 : collecte dans le produit

> Statut : **validé par Lucas le 3 décembre 2026** (décisions en fin de document). PR A écrite (branche `claude/project-thread-5shpqf` du dépôt produit), PR B à suivre.
>
> Vérification faite sur `main` du dépôt produit le 3 décembre 2026, après la fusion de la correction RGPD.

## Résumé

Six ajouts au produit, avec 5 migrations versionnées et leurs fichiers de retour arrière, appliquées d'abord sur `mpt-staging`. Pas de nouvelle dépendance. Pas de modification de `lib/optimizer.ts`, `lib/routing.ts` ni `lib/geocoding.ts`. Pas de changement des liens livreurs `/d/{token}`. Les écritures analytiques ne peuvent jamais faire échouer une publication ou une saisie de statut : même principe que `track()` dans `lib/events.ts`.

## Constats de la vérification

1. **Publication** (`app/api/publish/route.ts`) : une republication met à jour la ligne `published_routes` existante (même `id`) avec un nouveau payload. Les lignes `stop_facts` d'une tournée doivent donc être **remplacées** à chaque publication, pas ajoutées.
2. Toutes les données nécessaires à `stop_facts` sont déjà dans `route.timeline` côté serveur au moment de la publication : `arrivalTime`, `stop.timeWindow`, `isLate`, `travelMinFromPrev`, `stop.geocodeApproximate`, `stop.rescheduledFrom.reason`. Rien à changer côté navigateur.
3. **Statuts** (`app/api/d/[token]/status/route.ts`) : `upsert` sur `(published_route_id, stop_id)`, idempotence par `client_event_id`, deux chemins de repli pour des colonnes anciennes. L'historique s'écrit après un `upsert` réussi, et pas sur une réponse idempotente (déjà traitée).
4. **Événement `route_optimized`** : envoyé par `components/app/OptimizeContext.tsx` via `sendProductEvent`, validé par la liste blanche de `app/api/events/route.ts`. Le consentement se lit avec `readConsent()` (`lib/consent.ts`, clé `mpt-consent-v1`).
5. **Réglages de l'espace** : `app/app/parametres/entreprise/page.tsx` + `PATCH /api/org` (`app/api/org/route.ts`). La table `organizations` n'a pas de colonne métier.
6. **Base** : `pgcrypto` (HMAC) et `supabase_vault` (stockage du sel secret) sont déjà installés en production.

## Les 6 ajouts

### 1. Table `stop_facts`

Migration `supabase/migrations/2026120X000001_analytics_stop_facts.sql` (+ `.rollback.sql`).

| Colonne | Type | Origine |
| --- | --- | --- |
| `published_route_id` | uuid, FK `published_routes(id)` `ON DELETE CASCADE` | |
| `organization_id` | text | pour la RLS et la purge |
| `stop_id` | text | `timeline[i].stop.id` |
| `stop_rank` | smallint | position dans `timeline` (1 = premier) |
| `planned_arrival_min` | smallint, minutes depuis minuit | `arrivalTime` |
| `tw_start_min`, `tw_end_min` | smallint, nullables | `stop.timeWindow` |
| `is_planned_late` | boolean | `isLate` |
| `travel_min_from_prev` | numeric(6,1), nullable | `travelMinFromPrev` |
| `geocode_approximate` | boolean | `stop.geocodeApproximate` |
| `redelivery_reason` | text, nullable, `absent` ou `deferred` | `stop.rescheduledFrom.reason` |
| `created_at` | timestamptz | |

Les heures sont stockées en minutes : les créneaux peuvent dépasser minuit dans le payload, et les comparaisons sont plus simples. La vue `analytics.stop_facts` (ajout 5) les convertit en `HH:MM` pour suivre le contrat.

Clé primaire `(published_route_id, stop_id)`. RLS activée, aucune politique : accès par le service role seulement, comme `product_events`.

**Code** : nouvelle fonction `stopFactsFromTimeline()` dans `lib/route-metrics.ts` (même rôle que `metricsFromPayload`, testée par Vitest), appelée dans la boucle de publication après une écriture réussie : `delete` des lignes de la tournée, puis `insert`. Erreur journalisée, jamais propagée.

### 2. Table `stop_status_history`

Migration `2026120X000002_analytics_stop_status_history.sql` (+ rollback).

Colonnes : `id` (uuid), `published_route_id` (FK, cascade), `organization_id`, `stop_id`, `status` (`stop_status_enum`), `changed_at` (timestamptz). Index sur `(published_route_id, stop_id, changed_at)`. Append-only : aucune mise à jour ni suppression hors cascade.

**Code** : un `insert` dans `app/api/d/[token]/status/route.ts`, sur le chemin principal et le premier chemin de repli, jamais sur la réponse idempotente. Erreur ignorée.

### 3. Métier de l'espace entreprise

Migration `2026120X000003_org_metier.sql` (+ rollback) : `organizations.metier text` nullable, contrainte sur une liste large de métiers (en plus de ceux de `FeedbackMetier` : épicerie, primeur, boucherie-charcuterie, fromagerie, caviste, restauration, livraison de repas, pressing, artisan du bâtiment, plombier-chauffagiste, électricien, paysagiste, vente à distance, association, collectivité…, la liste exacte sera dans la PR), plus `autre`. Colonne `metier_autre text` nullable (80 caractères au plus) pour le champ libre quand `autre` est choisi.

**Code** (décision de Lucas : aux deux endroits, plus une fenêtre pour les comptes existants) :
- un menu déroulant facultatif « Votre métier » à la création de l'espace entreprise et dans `app/app/parametres/entreprise/page.tsx`, avec les primitives de la refonte ; « Autre » affiche un champ libre ;
- une fenêtre (Dialog) à la première connexion qui suit la mise en ligne, pour les espaces existants sans métier, avec « Plus tard » ; elle ne revient pas une fois remplie ou fermée ;
- `PATCH /api/org` accepte et valide `metier` et `metier_autre`. La classification LLM des espaces existants à partir du nom est reportée au jalon 9 : elle demande l'API Claude côté produit, à cadrer à part.

### 4. Identifiant d'appareil anonyme, derrière le consentement

Sans migration : l'identifiant voyage dans `props` de `route_optimized`.

**Code** :
- `lib/device-id.ts` : si `readConsent()?.analytics` est vrai, lit ou crée un UUID aléatoire en `localStorage` (`mpt-device-v1`). Sinon, ne renvoie rien et supprime un identifiant existant (retrait du consentement).
- `OptimizeContext.tsx` ajoute `device_id` aux propriétés quand il existe, pour les utilisateurs sans compte uniquement.
- `app/api/events/route.ts` : `device_id` ajouté à la liste blanche de `route_optimized`, avec validation de format UUID.

Ce n'est pas de l'état d'interface : rien dans `lib/store.ts`.

### 5. Schéma `analytics` et rôle en lecture seule

Migration `2026120X000004_analytics_schema.sql` (+ rollback).

- Schéma `analytics`, fonction `analytics.k(text)` qui renvoie `encode(hmac(valeur, sel, 'sha256'), 'hex')`. Le sel est lu dans Vault (`analytics_hmac_salt`). Fonction `SECURITY DEFINER`, `search_path` vide.
- Vues qui suivent `contracts/raw_tables.yaml` du dépôt analytique : `orgs`, `drivers`, `routes`, `stop_facts`, `stop_status`, `stop_status_history`, `product_events`, `feedback` (sans `email`, texte libre filtré par `regexp_replace` : e-mails, téléphones, numéros de voie), `deleted_orgs` (pour la purge).
- Chaque vue ajoute `source = 'real'` et remplace tout identifiant par `analytics.k(...)`.
- Rôle `analytics_reader` : `USAGE` sur `analytics`, `SELECT` sur ses vues, rien d'autre. Il n'a aucun accès au schéma `public`.

**Actions manuelles de Lucas**, hors migration car ce sont des secrets :
1. créer le secret Vault `analytics_hmac_salt` (valeur aléatoire de 32 octets) sur staging puis sur production ;
2. définir le mot de passe du rôle `analytics_reader` ;
3. mettre ces informations de connexion dans les secrets GitHub Actions de `mpt-analytics` (jalon 4).

### 6. Panier moyen et disposition à payer dans le questionnaire

Ajouté le 3 décembre 2026 avec la problématique du projet : sans ces deux réponses, le volet « monétiser » ne repose que sur le simulé.

Migration `2026120X000005_feedback_business.sql` (+ rollback) : deux colonnes nullables sur `feedback`.

| Colonne | Valeurs | Question proposée (texte à valider) |
| --- | --- | --- |
| `panier_moyen_tranche` | `0`, `<20`, `20-50`, `50-100`, `>100` | « Quelle est la valeur moyenne d'une de vos livraisons ? » (0 = service sans marchandise : soins, courses) |
| `prix_max_mensuel` | 0, 5, 10, 15, 20, 30, 50 | « Combien paieriez-vous au maximum par mois pour être alerté, la veille, des livraisons qui risquent d'échouer ? » |

**Code** : deux champs facultatifs dans `components/FeedbackPanel.tsx`, acceptés et validés par `app/api/feedback/route.ts`. Ils remontent dans la vue `analytics.feedback` (ajout 5).

Limite connue : une disposition à payer déclarée surestime en général le prix réellement payé. Le business case le dira et la traitera comme un plafond.

## Ordre de livraison proposé

- **PR A, urgente** : ajouts 1, 2 et 6. Invisibles ou presque pour l'utilisateur, ils démarrent la collecte des coûts d'échec et des réponses sur le prix.
- **PR B** : ajouts 3, 4 et 5. Le métier, l'identifiant d'appareil et le schéma `analytics` ne sont utiles qu'à l'arrivée de l'entrepôt (jalons 3 et 4).

## Tests

- **Vitest** : `stopFactsFromTimeline()` (créneaux nuls, arrêts re-livrés, arrondis), validation de `device_id` dans la liste blanche, `lib/device-id.ts` avec et sans consentement.
- **SQL sur `mpt-staging`** :
  - le rôle `analytics_reader` ne lit ni `public.organizations` ni `public.contacts` ;
  - aucune vue n'expose de colonne `name`, `email`, `phone` ou `address` ;
  - deux appels de `analytics.k` donnent la même clé.
- **Parcours sur une Preview** : publier deux fois la même tournée (les `stop_facts` sont remplacés, pas doublés), saisir absent puis livré (2 lignes d'historique), choisir un métier, refuser puis accepter le consentement.

## Déploiement

1. Migrations appliquées sur `mpt-staging`, tests SQL ci-dessus.
2. PR ouverte par Lucas via le lien de comparaison, Preview testée.
3. Fusion. Puis migrations sur la production, dans l'ordre 1 → 5, après création du secret Vault.
4. Mise à jour de la politique de confidentialité (texte à valider par Lucas, voir ci-dessous).

## Décisions de Lucas (3 décembre 2026)

1. **Deux PR** : A (ajouts 1, 2, 6) puis B (ajouts 3, 4, 5).
2. **Champ métier** : à la création de l'espace et dans les réglages, plus une fenêtre à la première connexion des comptes existants. Liste large, et « Autre » avec un champ libre.
3. **Textes** : je rédige les questions et la politique de confidentialité, Lucas valide avant fusion. Le brouillon de PR A corrige une contradiction : la politique disait les horaires de livraison chiffrés, or `stop_facts` garde les heures prévues en clair (sans nom ni adresse).
4. **Conservation** : 25 mois glissants, validé.
