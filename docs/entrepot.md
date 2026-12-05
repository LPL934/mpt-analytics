# L'entrepôt de données (BigQuery + dbt)

> Jalon 3. Comment les données circulent, où trouver quoi, et comment ajouter un modèle. Pour la mise en route de Google Cloud, voir [guide-mise-en-route-gcp.md](guide-mise-en-route-gcp.md). Pour les définitions des KPI, [kpi.md](kpi.md).

## Les couches

```
contracts/raw_tables.yaml ──► tables brutes vides (scripts/raw_ddl.py)
simulator/ ─────────────────► raw_simulated   (scripts/load_simulated.py)
produit, schéma analytics ──► raw_real        (scripts/extract_real.py, chaque nuit : docs/pipeline.md)
hypotheses/couts.yaml ──────► seeds hyp_*     (scripts/build_seeds.py)

            raw_simulated  ∪  raw_real (prod seulement)
                          │
                   staging  (vues)      nettoyer : types, doublons, orphelins
                          │
                intermediate (vues)     règles métier : premier passage, coût d'un échec
                          │
                    marts  (tables)     étoile + KPI, pour Power BI
                          │
                marts_public (vues)     simulé seulement, groupes ≥ 5 espaces
```

Pourquoi des couches ? Chaque étape a une seule responsabilité. Si un chiffre est faux dans le dashboard, on remonte la chaîne et on sait où chercher : un problème de type est dans staging, une règle métier dans intermediate, une agrégation dans marts.

Pourquoi des **vues** en staging et des **tables** en marts ? Une vue ne stocke rien : elle relit la source à chaque requête, ce qui est gratuit à nos volumes et toujours à jour. Une table est calculée une fois par `dbt build` : Power BI la lit vite et sans recalcul.

## Datasets et cibles

| Couche | Production (`--target prod`) | Développement (`--target dev`, par défaut) |
| --- | --- | --- |
| seeds | `hypotheses` | `dev_hypotheses` |
| staging et intermediate | `staging` | `dev_staging` |
| marts | `marts` | `dev_marts` |
| public | `marts_public` | `dev_marts_public` |
| données lues | réel et simulé | simulé seulement |

La macro `generate_schema_name` choisit le dataset, et `union_raw` décide si le réel est lu. Le compte `claude-dev` n'a de droits que sur le simulé et les datasets `dev_*` : même par erreur, il ne peut ni lire le réel ni écraser la production.

## Le modèle en étoile

```
                     dim_date
                        │
   dim_org ──────── fct_stops ──────── dim_slot
      │                 │
  dim_metier        dim_driver

   fct_routes (une tournée)      fct_feedback (une réponse)      fct_product_events (un événement)
```

- **Grain** de `fct_stops` : un arrêt publié. Chaque ligne porte ses indicateurs (`is_statued`, `is_failure`, `is_absence`…) et ses montants en trois scénarios (`failure_cost_eur_low`, `failure_cost_eur`, `failure_cost_eur_high`).
- Les **dimensions** décrivent le contexte : qui (`dim_org`, `dim_driver`), quand (`dim_date`, `dim_slot`), quoi (`dim_metier` avec ses hypothèses de coût).
- Les tables de contexte (jalon 5) : `kpi_product_weekly` (santé du produit par semaine) et `kpi_retention_cohort` (rétention par cohorte de création). Détails dans [dashboard.md](dashboard.md).
- Les **tables de KPI** (`kpi_*`) sont des agrégats prêts à l'emploi. Elles gardent numérateurs et dénominateurs (`failures`, `stops_statued`…), pour que Power BI puisse ré-agréger sans faire la moyenne de taux, une erreur classique.

## Les règles métier, et où elles sont écrites

| Règle | Modèle | Source |
| --- | --- | --- |
| Arrêt statué, premier passage, échec | `int_stop_first_pass`, `int_stop_cost` | [kpi.md](kpi.md), conventions |
| Coût d'un passage, d'un échec, CA à risque | `int_stop_cost` | [kpi.md](kpi.md), volet 1 |
| Hypothèses de coût, familles de métiers | seeds `hyp_*` | [hypotheses/couts.yaml](../hypotheses/couts.yaml) |
| Seuil de diffusion de 5 espaces | macro `is_publishable`, variable `min_orgs_publishable` | [kpi.md](kpi.md), conventions |
| Séparation réel / simulé | tests `valid_source`, `key_matches_source` ; couche `marts_public` | [PROJET.md](PROJET.md), section 4 |

Les hypothèses ne sont jamais écrites dans le SQL : on modifie `couts.yaml`, on lance `python scripts/build_seeds.py`, et la CI refuse un seed qui ne correspond plus au YAML.

## Les tests

`dbt build` lance plus d'une centaine de tests. Un test dbt est une requête qui cherche des lignes fautives : aucune ligne, le test passe.

| Famille | Exemples | En cas d'échec |
| --- | --- | --- |
| Intégrité | `unique`, `not_null` sur chaque clé ; `relationships` entre faits et dimensions | erreur, le build s'arrête |
| Séparation réel / simulé | `valid_source` sur chaque modèle, `key_matches_source` sur chaque clé, `assert_public_layer_is_safe` | erreur |
| Valeurs autorisées | statuts, tranches de panier, paliers de prix | erreur |
| Cohérence des calculs | `assert_cost_bounds_ordered` (bas ≤ central ≤ haut), `assert_kpi_totals_match_facts` (réconciliation) | erreur |
| Qualité des données | `no_quality_issue` sur `stg_quality_issues` (doublons, orphelins) | avertissement |
| Vérité terrain | `assert_scenario_effects_recovered` : l'entrepôt retrouve les effets injectés par le simulateur | avertissement |

## Commandes utiles

Depuis le dossier `dbt/`, avec `GCP_PROJECT_ID` défini :

```bash
dbt build --profiles-dir .                       # tout : seeds, modèles, tests
dbt build --profiles-dir . --select staging      # une couche
dbt build --profiles-dir . --select +fct_stops   # un modèle et tout ce dont il dépend
dbt test --profiles-dir . --select fct_stops     # les tests d'un modèle
dbt docs generate --profiles-dir .               # documentation et graphe de lignage
```

## Ajouter un modèle

1. Choisir la couche : nettoyage → staging, règle métier → intermediate, agrégat pour l'analyse → marts.
2. Écrire le `SELECT` dans `models/<couche>/<prefixe>_<nom>.sql`, en citant ses entrées avec `{{ ref('...') }}` : c'est ce qui permet à dbt de calculer l'ordre d'exécution et le graphe de lignage.
3. Décrire le modèle et ses colonnes dans le `.yml` de la couche, avec au moins `valid_source` et un test d'unicité sur la clé.
4. `dbt build --select <nom>` puis ouvrir une PR.

## Premier lancement (4 décembre 2026, données simulées)

Période simulée du 1er janvier au 3 décembre 2026, chargée dans `raw_simulated` par `scripts/load_simulated.py` (5 595 tournées, 134 762 arrêts, 65 117 changements de statut, 141 espaces dont 32 actifs dans les KPI). Puis `dbt build --profiles-dir .` sur la cible `dev` : 146 nœuds (4 seeds, 35 modèles, 107 tests) en 78 secondes, 145 réussis, 1 avertissement, aucune erreur.

- L'avertissement attendu est bien levé : `no_quality_issue` trouve 80 statuts en double et 24 statuts d'arrêts inconnus (orphelins), injectés volontairement par le simulateur.
- `assert_scenario_effects_recovered` passe : l'entrepôt retrouve les quatre effets du scénario.
- `assert_kpi_totals_match_facts` passe : les KPI se réconcilient avec la table de faits.

Ordres de grandeur obtenus (simulés, donc à ne pas présenter comme des résultats réels) :

| Métier | Taux d'échec | Coût d'un échec (bas · central · haut) |
| --- | --- | --- |
| Tous métiers | 10,1 % | 10,10 · 23,75 · 49,69 € |
| Traiteur | 10,0 % | 23,86 · 68,32 · 152,82 € |
| Fleuriste | 16,1 % | 12,04 · 29,15 · 59,30 € |
| Boulangerie | 9,9 % | 9,03 · 19,51 · 39,78 € |
| Soins à domicile | 4,1 % | 4,73 · 6,73 · 10,75 € |
| Pharmacie | 10,9 % | 4,09 · 5,95 · 15,69 € |
| Coursier | 15,2 % | 3,44 · 5,06 · 8,51 € |

Coût total des échecs sur la période : 152 k€ en central. 20 % des cellules (métier × jour × créneau) concentrent 70 % de ce coût. Seule la ligne « tous métiers » passe le seuil de diffusion de 5 espaces par mois ; les lignes par métier restent internes.

## Choix techniques

- **dbt Core 1.12** (Python, Apache 2.0) plutôt que dbt v2 : c'est la version du cours « dbt Fundamentals », elle reste maintenue, et le projet évite toutes les fonctions dépréciées pour pouvoir passer en v2 sans réécriture.
- **Pas de paquet externe** (`dbt_utils`…) : les trois tests génériques nécessaires sont écrits à la main dans `tests/generic/`.
- **Partitionnement** : `fct_stops` et `fct_routes` sont découpées par mois de `route_date` et regroupées par `source` et `org_key`. Une requête filtrée sur une période ne lit que les mois utiles, ce qui réduit le coût.
- **Tables réelles seules** (`stop_status`, `deleted_orgs`) : chargées dans `raw_real` mais pas modélisées. `deleted_orgs` sert à la purge RGPD, appliquée par l'extraction avant le chargement ([pipeline.md](pipeline.md)).
- **Espaces inconnus** : une clé d'espace citée par un livreur, une tournée, un événement ou un retour mais absente de `orgs` devient une ligne « espace inconnu » dans `stg_orgs` (`is_unknown_org`), comptée dans `stg_quality_issues`.
