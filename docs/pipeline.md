# Le pipeline quotidien

> Jalon 4. Comment les vraies données arrivent chaque nuit dans l'entrepôt, comment c'est sécurisé, et que faire quand ça casse. Mise en place : [guide-mise-en-route-pipeline.md](guide-mise-en-route-pipeline.md). Plan et décisions : [plan-jalon-4.md](plan-jalon-4.md).

## Le schéma

```
Supabase (production)                GitHub Actions, chaque nuit à 4 h 17 UTC             BigQuery (Paris)
schéma analytics : 9 vues            ┌──────────────────────────────────────┐
clés HMAC, textes filtrés     ──────►│ 1. extract_real.py                   │
lu par analytics_reader              │    contrat · RGPD · contrôles        │──────► raw_real (remplacé)
(lecture seule)                      │ 2. dbt source freshness              │
                                     │ 3. dbt build --target prod           │──────► staging · marts · marts_public
                                     └──────────────────────────────────────┘
                                     échec ► e-mail de GitHub à Lucas
```

C'est un pipeline **ELT** (Extract, Load, Transform) : on copie d'abord les données telles quelles (`raw_real`), puis on les transforme dans l'entrepôt avec dbt. L'avantage sur l'ETL classique : la transformation est du SQL versionné et testé, et on peut la rejouer sans réextraire.

## Les trois étapes

### 1. Extraction : `scripts/extract_real.py`

| Étape | Ce qui est fait | Pourquoi |
| --- | --- | --- |
| Contrat | Les colonnes de chaque vue sont comparées à `contracts/raw_tables.yaml`. Un écart arrête tout, avant le moindre chargement | Si le produit change une vue, on le découvre ici et pas dans un dashboard faux |
| RGPD | Retrait des espaces supprimés (`deleted_orgs` ou `deleted_at`) et de leurs livreurs, tournées, arrêts, événements et retours ; retrait des lignes de plus de 25 mois | Le produit ne fait qu'une suppression « douce » : c'est au pipeline d'appliquer la purge promise par la politique de confidentialité |
| Contrôles | Toutes les lignes ont `source = 'real'` ; toutes les clés sont des HMAC (64 caractères hexadécimaux) | Une donnée réelle ne doit jamais passer pour simulée, ni l'inverse |
| Chargement | Chaque table de `raw_real` est **remplacée** en entier (`WRITE_TRUNCATE`) | Moins de 20 000 lignes : quelques secondes. Rejouer donne le même résultat (*idempotence*), et une purge se propage dès la nuit suivante |

Toutes les tables sont extraites et contrôlées avant la première écriture : une extraction fausse ne laisse jamais `raw_real` à moitié rempli.

### 2. Fraîcheur : `dbt source freshness`

Vérifie que `raw_real` a été chargé il y a moins de 26 heures (avertissement) ou 50 heures (erreur). Configuré dans `dbt/models/staging/_sources.yml`.

### 3. Transformation : `dbt build --target prod`

La même chose qu'en développement, mais sur les datasets de production et en lisant le réel **et** le simulé. Les tests (plus d'une centaine) tournent chaque nuit, dont `assert_public_layer_is_safe` : la couche publique reste 100 % simulée.

## Sécurité

| Risque | Parade |
| --- | --- |
| Fuite de données personnelles | Le pipeline ne lit que les vues `analytics` : pas d'adresse, de nom, d'e-mail ni de téléphone, clés HMAC salées côté produit |
| Accès trop large à Supabase | Rôle `analytics_reader` : lecture seule sur le schéma `analytics`, aucun droit sur `public` ni sur `vault`. Session en `read_only` côté script |
| Clé Google volée | **Aucune clé.** Fédération d'identité : GitHub délivre un jeton signé à chaque exécution, Google l'échange contre un accès d'une heure à `dbt-runner`, seulement pour ce dépôt (identifiant numérique), la branche `main` et l'environnement `production` |
| Secret lu par une PR ou un fork | Le mot de passe Supabase est un secret de l'**environnement** `production`, réservé à la branche `main` |
| Journaux publics | Le dépôt est public, ses journaux d'Actions aussi : le script n'affiche que des comptages, dbt que des noms de tests et des nombres de lignes en échec |

## Ce qui est stocké où

| Élément | Où | Secret ? |
| --- | --- | --- |
| `SUPABASE_ANALYTICS_DSN` (adresse du pooler, utilisateur `analytics_reader`, mot de passe) | GitHub → environnement `production` → secrets | oui |
| `GCP_PROJECT_ID`, `GCP_WIF_PROVIDER`, `GCP_SERVICE_ACCOUNT` | GitHub → environnement `production` → variables | non |
| Pool d'identités `github`, fournisseur `mpt-analytics` | Google Cloud, créés par `scripts/gcp_pipeline_setup.sh` | non |

## Les espaces inconnus

En production, 11 tournées et 54 livreurs citent un espace absent de la vue `orgs` (constaté le 4 décembre 2026). Plutôt que de perdre ces lignes ou de casser les tests, `stg_orgs` crée pour chaque clé orpheline un **espace inconnu** (`is_unknown_org = true`, métier `non_renseigne`). `stg_quality_issues` les compte (motif `espace_inconnu`), et le test `no_quality_issue` avertit sans bloquer. C'est la technique classique du « membre inconnu » des modèles en étoile.

## Que faire quand ça casse

GitHub envoie un e-mail. Ouvrir l'onglet **Actions** du dépôt, puis le run en rouge, puis l'étape en rouge.

| Étape en échec | Message typique | Cause probable | Que faire |
| --- | --- | --- | --- |
| Connexion à Google Cloud | `Permission 'iam.serviceAccounts.getAccessToken' denied` | run hors de `main` ou de l'environnement `production`, ou variables mal recopiées | vérifier les trois variables, relancer `gcp_pipeline_setup.sh` |
| Extraction | `password authentication failed` | mot de passe changé ou mal recopié | régénérer (guide, étape 1) et mettre à jour le secret |
| Extraction | `le schéma analytics ne respecte plus le contrat` | une vue du produit a changé | mettre à jour le contrat (`contracts/raw_tables.yaml`, puis `python scripts/raw_ddl.py`) ou la vue, dans une PR |
| Extraction | `clés hors format HMAC` | une vue renvoie une clé non pseudonymisée | ne rien forcer : corriger la vue côté produit |
| Fraîcheur | `ERROR STALE` | l'extraction n'a pas tourné | regarder les runs précédents |
| dbt build | `FAIL` sur un test | donnée inattendue | lancer le même test en local sur le simulé ; si le simulé passe, c'est un cas propre au réel à modéliser |

Relancer à la main : **Actions → Pipeline quotidien → Run workflow**. La case « Essai » extrait et contrôle sans rien charger.

## Premier lancement (4 décembre 2026)

Run manuel complet, [#47436527129](https://github.com/LPL934/mpt-analytics/actions/runs/47436527129), environ 3 minutes, tout au vert du premier coup : fédération d'identité, extraction, fraîcheur et `dbt build`.

| Table | Lignes chargées |
| --- | ---: |
| orgs | 253 |
| drivers | 653 |
| routes | 227 |
| stop_facts | 69 |
| stop_status_history | 9 |
| product_events | 13 312 |
| feedback | 65 |
| stop_status | 1 152 |
| deleted_orgs | 0 |

`dbt build --target prod` : 147 réussis, 1 avertissement, 0 erreur. L'avertissement `no_quality_issue` remonte 4 motifs : les 2 du simulé (doublons et orphelins injectés exprès) et 2 du réel, attendus :

- `espace_inconnu` : les clés d'espace orphelines constatées avant le jalon (voir plus haut) ;
- `statut_arret_inconnu` : 5 changements de statut dont l'arrêt n'a pas de ligne `stop_facts`. Ce sont des tournées publiées avant la mise en service de `stop_facts` (3 décembre 2026) : leur nombre ne devrait plus augmenter.

Aucune ligne retirée par la purge RGPD : aucun espace supprimé, et l'historique remonte à septembre 2026.

## Vérifier soi-même que le pipeline a tourné

1. **Dans GitHub** : onglet **Actions** → **Pipeline quotidien** → filtre **Event : schedule**. Il doit y avoir un run par jour, vers 5 h 20 à Paris, avec une coche verte. Le résumé du run affiche le tableau des comptages.
2. **Dans BigQuery** (console Google Cloud → BigQuery → nouvelle requête) :
   ```sql
   select max(loaded_at) as dernier_chargement from `ID_DU_PROJET.raw_real.orgs`;
   ```
   L'heure est en UTC : elle doit dater de la nuit dernière.
3. **E-mails** : github.com → Settings → Notifications → **Actions** : cocher e-mail et « Only notify for failed workflows ». Pour une tâche planifiée, GitHub prévient la personne qui a modifié la ligne `cron` en dernier.

## Limites connues

- GitHub suspend les tâches planifiées d'un dépôt public après 60 jours sans activité. Un e-mail prévient avant ; un commit ou un clic sur « Enable workflow » suffit.
- L'heure de déclenchement est approximative : GitHub peut retarder une tâche planifiée de quelques minutes à une heure, et même l'abandonner aux heures pleines. Le 5 décembre 2026, le run de 4 h 00 UTC n'a jamais été créé ; le déclenchement est passé à 4 h 17. **Un run abandonné n'envoie aucun e-mail** : seul un contrôle (section précédente) le révèle.
- Le chargement complet convient tant que les volumes restent modestes (moins d'un million de lignes). Au-delà, passer `product_events` en chargement incrémental.
- `raw_simulated` n'est pas rechargé chaque nuit : le simulé couvre une période fixe (voir `scripts/load_simulated.py`).

## Incidents

| Date | Étape | Symptôme | Cause | Correction |
| --- | --- | --- | --- | --- |
| 2026-12-08 | dbt build | `FAIL 3 not_null_dim_org_is_activated_7d` | Nouvelle colonne du jalon 5. Les 3 « espaces inconnus » du réel ont des tournées mais pas de date de création : la comparaison avec une date nulle donne nul, pas faux. Le simulé n'a aucun espace inconnu avec tournées, donc le test passait en développement | `coalesce(…, false)` dans `dim_org` : un espace sans date de création n'est jamais compté comme activé |
