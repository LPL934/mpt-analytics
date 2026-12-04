# Jalon 4 : brancher les vraies données et les mettre à jour chaque nuit

> Plan validé par Lucas le 4 décembre 2026 (fédération d'identité, `psycopg`, ligne « espace inconnu »). Réalisation : [pipeline.md](pipeline.md) ; manipulations : [guide-mise-en-route-pipeline.md](guide-mise-en-route-pipeline.md).

## En une phrase

Chaque nuit, un robot (GitHub Actions) lit les vues pseudonymisées `analytics` de la base de production Supabase, les copie dans `raw_real` sur BigQuery, puis relance `dbt build` en production pour que `marts` (et demain Power BI) soit à jour le matin.

```
Supabase (prod, Irlande)                 GitHub Actions, 5 h (Paris)          BigQuery (Paris)
schéma analytics (9 vues, HMAC)  ──►  1. extraire (rôle analytics_reader) ──► raw_real
                                      2. vérifier le contrat
                                      3. charger (remplacement complet)
                                      4. dbt build --target prod ──────────► staging · marts · marts_public
                                      5. alerte e-mail si échec
```

## 1. Ce que j'ai vérifié (lecture seule, sans donnée personnelle)

| Point | Constat |
| --- | --- |
| Schéma `analytics` en production | présent : 9 vues, sel HMAC dans Vault, migration la plus récente `20261203133641` |
| Rôle `analytics_reader` | existe, droits corrects (lecture des 9 vues, exécution des 3 fonctions), mais **ne peut pas encore se connecter** (pas de mot de passe) : c'est la première étape à faire par toi |
| Volumes à extraire | 253 espaces, 653 livreurs, 227 tournées, 69 arrêts détaillés, 8 changements de statut, 1 151 derniers statuts, 13 309 événements, 65 retours, 0 espace supprimé. Moins de 20 000 lignes : quelques secondes par nuit |
| Droits BigQuery | `dbt-runner` n'a que la **lecture** sur `raw_real` (choix du jalon 3). Il faut un droit d'écriture pour charger |
| **Écart 1 : orphelins** | 11 tournées et 54 livreurs pointent vers un espace absent de la vue `orgs` (probablement des comptes sans espace entreprise). Les tests `relationships` de dbt, bloquants, échoueraient dès la première nuit |
| **Écart 2 : suppression** | un espace supprimé n'est pas effacé dans le produit, il reçoit une date `deleted_at`. Ses tournées restent dans les vues. La purge RGPD doit donc être faite par le pipeline |

## 2. Le plan, étape par étape

### Étape A. Ouvrir l'accès en lecture côté Supabase (toi, 10 min, guide fourni)

Donner un mot de passe à `analytics_reader` dans l'éditeur SQL de Supabase, puis récupérer l'adresse du **pooler de session** (GitHub Actions ne parle qu'IPv4, la connexion directe de Supabase est en IPv6). Le mot de passe va directement dans les secrets GitHub, jamais dans le chat.

*Concept* : **moindre privilège**. Le pipeline ne voit que des vues déjà pseudonymisées, jamais les tables du produit.

### Étape B. Donner au robot le droit d'écrire dans BigQuery (toi, 10 min, script fourni)

Je recommande la **fédération d'identité (Workload Identity Federation)** : Google fait confiance à GitHub pour ce dépôt et cette branche, et le robot obtient un jeton valable une heure. **Aucune clé à stocker**, donc rien qui puisse fuiter (une clé a déjà été exposée au jalon 3). Un script `scripts/gcp_pipeline_setup.sh` fait tout ; tu le lances dans Cloud Shell comme `bq_setup.sh`.

Alternative plus simple mais moins sûre : une clé JSON de `dbt-runner` dans un secret GitHub.

Dans les deux cas, `dbt-runner` passe de lecteur à éditeur sur `raw_real`.

### Étape C. Le script d'extraction (moi)

`scripts/extract_real.py` :
1. se connecte à Supabase avec `analytics_reader` ;
2. **vérifie le contrat** : chaque vue doit avoir exactement les colonnes de `contracts/raw_tables.yaml`, sinon arrêt avant tout chargement (protège contre un changement du produit) ;
3. **purge RGPD** : retire toute ligne d'un espace présent dans `deleted_orgs`, et toute ligne de plus de 25 mois ;
4. ajoute `loaded_at`, vérifie `source = 'real'` et le format des clés (64 caractères hexadécimaux) ;
5. **remplace** chaque table de `raw_real` (chargement complet). À moins de 20 000 lignes, c'est plus simple et plus sûr qu'un chargement incrémental : relancer deux fois donne le même résultat (on dit que l'opération est *idempotente*), et un espace supprimé disparaît de l'entrepôt dès la nuit suivante.
6. n'affiche **que des comptages** dans les journaux : le dépôt est public, donc les journaux GitHub Actions le sont aussi.

Nouvelle dépendance à valider : **`psycopg[binary]`** (le pilote PostgreSQL de référence pour Python).

### Étape D. Les orphelins dans dbt (moi)

Je propose d'ajouter, dans `dim_org`, une ligne « espace inconnu » par clé orpheline (avec `metier` nul), comme le font les entrepôts classiques. *Réalisé dans `stg_orgs` plutôt que `dim_org` : le test de relation bloquant existe déjà en staging, il faut donc créer la ligne dès cette couche ; `dim_org` hérite de la colonne `is_unknown_org`.* Les tests restent bloquants, aucun chiffre n'est perdu, et un test d'avertissement compte les orphelins pour les suivre. Je vérifie d'abord sur le simulé que rien ne change (145 tests).

### Étape E. Le workflow quotidien (moi)

`.github/workflows/pipeline.yml` :
- déclenché chaque nuit à 4 h UTC (5 h à Paris en hiver) et à la main (bouton *Run workflow*) ;
- uniquement sur `main`, dans un **environnement GitHub `production`** qui porte les secrets : une PR ou un fork ne peut pas les lire ;
- étapes : extraction et chargement, `dbt source freshness` (le réel a-t-il bien été chargé aujourd'hui ?), `dbt build --target prod` ;
- en cas d'échec, GitHub t'envoie un e-mail. Le résumé du run affiche les comptages par table.

À savoir : GitHub suspend les tâches planifiées d'un dépôt public sans activité pendant 60 jours. Le README le signalera.

### Étape F. Premier lancement et vérifications (toi, avec mon aide)

Je n'ai pas accès au réel : tu lances le premier run à la main, je lis le journal (qui ne contient que des comptages) et je corrige si besoin. Contrôles : comptages identiques entre Supabase et `raw_real`, 0 erreur dbt, `marts_public` toujours 100 % simulé (test `assert_public_layer_is_safe`).

### Étape G. Documentation et portfolio (moi)

`docs/pipeline.md` (schéma, secrets, que faire quand ça casse), mise à jour de `entrepot.md`, `PROJET.md` (journal des décisions) et README, description de PR dans `/mnt/project-files/pr/`.

Hors périmètre, proposé pour plus tard : publication de la documentation dbt sur GitHub Pages, chargement incrémental quand les volumes grossiront.

## 3. Décisions à prendre

1. **Authentification GitHub → Google Cloud** : fédération d'identité (recommandé) ou clé JSON.
2. **Nouvelle dépendance `psycopg[binary]`** : à valider.
3. **Orphelins** : ligne « espace inconnu » dans `dim_org` (recommandé) ou exclusion des lignes orphelines.

## 4. Pour l'entretien

Ce jalon raconte trois choses qu'un recruteur data aime entendre :
- **un pipeline ELT** (Extract, Load, Transform) : on copie d'abord les données brutes, on les transforme ensuite dans l'entrepôt avec dbt ;
- **la sécurité par conception** : vues pseudonymisées, rôle en lecture seule, pas de clé stockée, journaux publics sans donnée ;
- **la qualité en continu** : contrat vérifié à l'entrée, fraîcheur, 145 tests chaque nuit, alerte en cas d'échec.

## 5. Compétences à travailler en parallèle

- **GitHub Actions** : lire un fichier de workflow (déclencheurs, jobs, étapes, secrets). Le tutoriel officiel « Quickstart for GitHub Actions » suffit.
- **SQL PostgreSQL de base** : `SELECT`, `JOIN`, `GROUP BY`, pour comprendre les vues `analytics` que lit le pipeline.
- **Notions de sécurité cloud** : comptes de service, IAM, différence entre une clé et un jeton temporaire.

## 6. Durée estimée

Une à deux semaines, dont environ 30 minutes de manipulations pour toi (étapes A, B et F).
