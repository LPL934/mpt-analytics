# Plan du jalon 3 : entrepôt BigQuery et dbt

> Statut : **validé par Lucas le 4 décembre 2026** (décisions en fin de document). Branche `claude/project-thread-yqfzx1`, partie de `jalon-0-1` (PR #1 pas encore fusionnée). Mise en route pas à pas : [guide-mise-en-route-gcp.md](guide-mise-en-route-gcp.md). Description de l'entrepôt livré : [entrepot.md](entrepot.md).

## Objectif

Mettre les données dans un entrepôt **BigQuery** (Paris, `europe-west9`), les transformer avec **dbt** en trois couches (brut, préparé, prêt à l'analyse), et calculer le **coût d'une livraison ratée** par arrêt, avec sa fourchette basse et haute. C'est la base chiffrée du volet 1 (« chiffrer ») et du dashboard du jalon 5.

Quelques mots de vocabulaire, utilisés dans tout le plan :

- **Entrepôt de données** (data warehouse) : une base pensée pour analyser beaucoup de lignes, pas pour faire tourner une application. BigQuery facture surtout les données lues par les requêtes ; à nos volumes, on reste dans la gratuité mensuelle (10 Go stockés, 1 To lu).
- **Dataset** : l'équivalent BigQuery d'un schéma Postgres, un dossier de tables.
- **dbt** (data build tool) : un outil qui transforme des requêtes `SELECT` versionnées en tables et vues, dans le bon ordre, avec des tests et une documentation générée. On écrit du SQL, dbt s'occupe des `CREATE TABLE`.
- **Modèle dbt** : un fichier `.sql` qui contient un `SELECT` ; dbt en fait une vue ou une table du même nom.
- **Seed** : un petit fichier CSV versionné que dbt charge comme une table (ici : les hypothèses de coût).
- **Modèle en étoile** : une table de **faits** au centre (une ligne par événement mesuré, ici un arrêt) reliée à des tables de **dimensions** autour (qui, quand, quoi : l'espace, la date, le créneau, le métier). C'est le format que Power BI lit le mieux.

## Constats de la vérification

Vérification faite le 3 décembre 2026 sur le dépôt (branche `jalon-0-1`) et sur la structure du schéma `analytics` de production (noms et types de colonnes, comptages, aucune ligne lue).

1. **Le contrat est respecté par les vues réelles**, avec trois écarts à intégrer au contrat :
   - `orgs.metier_autre` existe dans la vue réelle, pas dans le contrat ;
   - les vues `stop_status` (dernier statut, avec `redelivery_date`) et `deleted_orgs` existent côté réel, mais ni dans le contrat ni dans le simulateur ;
   - les colonnes `loaded_at` et `scenario_version` ne sont pas dans les vues : elles seront ajoutées par l'extraction (jalon 4). C'est conforme au contrat.
2. **La collecte réelle démarre aujourd'hui** : 19 lignes `stop_facts` et 5 lignes d'historique de statut, toutes du 3 décembre, et 1 espace avec un métier. Le coût des échecs réels ne sera donc lisible que dans quelques semaines. Le jalon 3 se construit et se vérifie sur le simulé ; le réel arrive par le pipeline du jalon 4, sans changer les modèles.
3. **Les métiers ne correspondent pas aux hypothèses de coût.** Le produit propose 23 métiers (`boulangerie`, `epicerie`, `primeur`, `batiment`, `association`…), alors que `hypotheses/couts.yaml` n'a de panier et de taux de perte que pour les 6 métiers du simulateur. Sans correspondance, un échec chez un primeur n'aurait pas de coût. Je propose une table de correspondance métier → famille de coût (décision 3 ci-dessous).
4. **Les hypothèses sont en YAML, dbt lit du CSV.** Pour garder une seule source de vérité, un script convertit `couts.yaml` en seeds CSV, et un test refuse un CSV qui ne correspond plus au YAML.
5. **Le simulateur injecte des anomalies** (doublons de statut, statuts sans tournée connue). Les tests dbt doivent les détecter, et les modèles préparés doivent les écarter sans les cacher (compteur visible).
6. **Les espaces sans métier** (presque tous les espaces réels aujourd'hui) n'ont pas de panier connu. Leur coût d'échec se limite au temps et aux km, et le dashboard affichera la part d'arrêts dans ce cas.

## Ce que Lucas doit faire de son côté

Environ 30 minutes, dans la console Google Cloud. Aucune clé ne doit être collée dans le chat ni commitée.

### 1. Projet et facturation

1. Créer un projet Google Cloud, par exemple `mpt-analytics` (l'identifiant réel peut recevoir un suffixe, me le donner).
2. Lier un compte de facturation. Le **bac à sable BigQuery** (sans carte) supprime les tables au bout de 60 jours, incompatible avec la conservation de 25 mois.
3. **Alerte de budget** : Facturation → Budgets et alertes, budget de 5 € par mois sur le projet, alertes à 50 %, 90 % et 100 %. Une alerte prévient, elle ne coupe rien.
4. Activer l'API BigQuery (activée par défaut sur un nouveau projet, à vérifier).

### 2. Datasets, tous en région `europe-west9`

| Dataset | Contenu | Qui écrit |
| --- | --- | --- |
| `raw_real` | copie des vues `analytics` du produit | pipeline (jalon 4) |
| `raw_simulated` | sorties du simulateur | script de chargement |
| `hypotheses` | seeds dbt (coûts) | dbt |
| `staging` | modèles préparés (vues) | dbt |
| `marts` | étoile et tables de KPI | dbt |
| `marts_public` | vues filtrées sur `source = 'simulated'` | dbt |
| `dev_*` | copies de travail des 4 précédents | dbt en développement |

Je fournis un script `scripts/bq_setup.sh` (commandes `bq mk`) qui les crée d'un coup : Lucas le lance depuis **Cloud Shell** (le terminal intégré à la console, rien à installer sur Windows).

### 3. Comptes de service

Un **compte de service** est un compte technique, sans humain derrière, avec des droits limités. Deux pour ce jalon :

| Compte | Rôles | Usage |
| --- | --- | --- |
| `dbt-runner` | « Utilisateur de job BigQuery » sur le projet, « Éditeur de données » sur `raw_simulated`, `hypotheses`, `staging`, `marts`, `marts_public`, `dev_*`, « Lecteur de données » sur `raw_real` | dbt en production, depuis GitHub Actions (jalon 4) |
| `claude-dev` | « Utilisateur de job BigQuery » sur le projet, « Éditeur de données » sur `raw_simulated`, `hypotheses` et `dev_*` uniquement. **Aucun accès à `raw_real`** | me permettre de lancer dbt sur le simulé depuis ce fil |

Le script `bq_setup.sh` attribue aussi ces droits.

### 4. Me donner accès (recommandé, facultatif)

Pour que je puisse lancer `dbt build` et corriger les erreurs moi-même :

1. Créer une clé JSON pour `claude-dev` (IAM → Comptes de service → Clés → Ajouter une clé). Sur un compte Gmail sans organisation, c'est autorisé ; si Google le refuse, on fera sans.
2. L'ajouter dans les réglages de l'environnement cloud du projet ([Project settings](#project-settings/environment), menu Cloud environment, roue dentée) comme variable d'environnement `GCP_SA_KEY_B64` (la clé encodée en base64 sur une ligne, voir le guide), et `GCP_PROJECT_ID`.
3. Un nouveau fil reprend ces variables : je continuerai dans un fil neuf, ou Lucas lance les commandes que je donne.

Sans cette clé, j'écris et je vérifie tout ce qui ne demande pas BigQuery (`dbt parse`, tests Python), et Lucas lance `dbt build` chez lui (ou dans Cloud Shell) en me renvoyant la sortie.

### 5. Sur son poste (pour Power BI plus tard et pour explorer)

`gcloud auth application-default login` dans Cloud Shell ou sur Windows suffit pour lancer dbt avec son propre compte Google : pas de clé à manipuler pour lui.

## Le plan technique

### Arborescence ajoutée

```
dbt/
  dbt_project.yml
  profiles.example.yml        # modèle de profil, sans secret
  macros/                     # schémas par cible, conversion HH:MM, tests génériques
  seeds/                      # générés depuis hypotheses/couts.yaml
  models/
    staging/                  # 1 modèle par table brute, réel ∪ simulé
    intermediate/             # premier passage, coût par arrêt
    marts/                    # étoile + KPI
    marts_public/             # vues simulées seulement
  tests/                      # tests SQL spécifiques
scripts/
  bq_setup.sh                 # création des datasets et droits (Cloud Shell)
  load_simulated.py           # simulateur → raw_simulated
  yaml_to_seeds.py            # couts.yaml → seeds CSV
```

### Couche brute (`raw_real`, `raw_simulated`)

Les tables suivent `contracts/raw_tables.yaml`, mis à jour avec les écarts du constat 1. `load_simulated.py` génère une année simulée et la charge (remplacement complet, la graine est fixe). Côté réel, je crée les tables **vides** avec le bon schéma : dbt fonctionne dès maintenant, le jalon 4 les remplira.

Les tables brutes ne sont pas partitionnées : `stop_facts` et l'historique n'ont pas de colonne de date propre, et les volumes sont faibles. Le partitionnement (découpage physique par date) est appliqué aux tables de faits `fct_stops` et `fct_routes`, les plus lues.

### Couche `staging` : nettoyer sans interpréter

Un modèle par table brute (`stg_orgs`, `stg_drivers`, `stg_routes`, `stg_stop_facts`, `stg_stop_status_history`, `stg_feedback`, `stg_product_events`, plus `stg_stop_status` et `stg_deleted_orgs` côté réel) :

- `UNION ALL` explicite de `raw_real` et `raw_simulated`, avec une variable dbt `include_real` (vraie en production, fausse pour `claude-dev` et la CI publique) ;
- types corrigés, heures `HH:MM` converties en minutes depuis minuit, horodatages en heure de Paris ;
- dédoublonnage de l'historique des statuts, et mise à l'écart des statuts sans tournée connue. Les lignes écartées sont comptées dans un modèle de contrôle `stg_quality_issues`, pas supprimées en silence.

Matérialisation en **vues** : rien n'est stocké, la donnée est relue à chaque fois (volumes faibles).

### Couche `intermediate` : les règles métier

- `int_stop_first_pass` : premier statut non `pending` de chaque arrêt, issu de l'historique. Il définit **l'échec** (`absent` ou `deferred` au premier passage, convention de `kpi.md`), et le statut final.
- `int_stop_cost` : le coût d'un arrêt, en trois scénarios (bas, central, haut), selon les formules de `kpi.md` :
  - `cout_passage` = minutes par arrêt de la tournée / 60 × coût horaire + km par arrêt × coût au km ;
  - `cout_echec` = `cout_passage` + minutes de gestion / 60 × coût horaire + panier × taux de perte ;
  - `ca_a_risque` = panier × (1 − taux de reprogrammation).

  Le scénario bas prend toutes les valeurs basses, le haut toutes les hautes : c'est la fourchette la plus large, donc la plus honnête.

### Couche `marts` : le modèle en étoile

```
                 dim_date
                    │
  dim_org ──── fct_stops ──── dim_slot
     │              │
 dim_metier     dim_driver        fct_routes      fct_feedback
```

| Table | Grain (une ligne =) | Contenu principal |
| --- | --- | --- |
| `fct_stops` | un arrêt publié | clés vers les dimensions ; `is_statued`, `is_failure`, `is_absence`, `is_final_delivered`, `is_planned_late`, `has_time_window`, rang ; `failure_cost_eur` (+ `_low`, `_high`), `revenue_at_risk_eur` |
| `fct_routes` | une tournée | arrêts, km, minutes, arrêts statués, échecs, coût des échecs |
| `fct_feedback` | une réponse au questionnaire | notes, panier déclaré, prix maximal, sans texte libre |
| `dim_org` | un espace | métier, famille de coût, offre, semaine de création (cohorte), taille (nombre de livreurs) |
| `dim_driver` | un livreur | véhicule, horaires |
| `dim_date` | un jour | jour de semaine, semaine ISO, mois, jour férié français, veille de fête (réutilise `simulator/calendar_fr.py`) |
| `dim_slot` | une tranche de 30 min | libellé « 11:30-12:00 », moment de la journée |
| `dim_metier` | un métier | famille de coût et hypothèses (panier, perte, reprogrammation) |

`fct_stops` est une **table** partitionnée par `route_date` et regroupée (clustering) par `org_key` : c'est la plus grosse et la plus lue.

Tables de KPI prêtes pour Power BI et les jalons suivants, avec les noms techniques de `kpi.md` :

- `kpi_failure_cost_monthly` : par mois, source et métier, `failure_rate`, `absence_rate`, `failure_unit_cost_eur`, `failure_cost_eur`, `failure_cost_per_org_month_eur`, `revenue_at_risk_eur`, `planned_late_failure_share`, chacun avec bas et haut ;
- `kpi_absence_by_slot` : `absence_rate_by_slot` (tranche × jour de semaine × métier) et le coût par créneau, d'où se calcule `failure_cost_top20_slots_share` ;
- `kpi_status_coverage` : `status_coverage_rate`, condition de fiabilité de tout le volet 1.

Chaque table de KPI porte `org_count` et une colonne `is_publishable` (au moins 5 espaces dans le groupe, règle RGPD) ; `marts_public` ne garde que les lignes simulées et publiables.

Les KPI de contexte (activation, rétention, adoption) attendront le jalon 5, où l'on verra ce dont le dashboard a vraiment besoin.

### Tests

Un **test dbt** est une requête qui cherche des lignes fautives : zéro ligne = test réussi.

| Ce qui est vérifié | Comment |
| --- | --- |
| `source` jamais nulle, `real` ou `simulated` | `not_null` + `accepted_values`, sur toutes les tables |
| clé préfixée `sim_` si et seulement si `source = 'simulated'` | test générique maison `key_matches_source` |
| clés uniques, non nulles | `unique`, `not_null` sur chaque clé |
| chaque arrêt a une tournée, chaque tournée un espace | `relationships` |
| statuts autorisés | `accepted_values` |
| doublons et orphelins du simulateur détectés | test en `warn` sur `stg_quality_issues` (avertit sans bloquer) |
| `bas ≤ central ≤ haut`, coût d'échec ≥ coût de passage | test SQL dans `tests/` |
| groupes publiés de 5 espaces au moins | test SQL sur `marts_public` |
| seeds conformes à `couts.yaml` | test Python (pytest) |
| **le coût retrouve le scénario** : taux d'absence par métier proche des effets injectés | test SQL en `warn` sur le simulé, avec tolérance |

### Documentation

- Description en français de chaque modèle et colonne, dans des fichiers `.yml` à côté des modèles ; renvois à `kpi.md` pour les définitions.
- `dbt docs generate` produit un site avec le **graphe de lignage** (quel modèle dépend de quel autre). Capture dans le README ; publication du site sur GitHub Pages au jalon 4, avec le pipeline.
- `docs/entrepot.md` : schéma des couches, règles de nommage, procédure pour ajouter un modèle.

### CI (intégration continue)

La CI actuelle (pytest, contrôle des fichiers de données) gagne une étape `dbt parse`, qui vérifie que le projet dbt se compile, sans connexion à BigQuery. Le `dbt build` complet tournera dans le pipeline du jalon 4.

### Dépendances ajoutées au dépôt analytique

`dbt-core` et `dbt-bigquery` (1.12), `google-cloud-bigquery` pour le chargement. Pas de paquet dbt externe (comme `dbt_utils`) : les quelques tests génériques nécessaires sont écrits à la main, ce qui se montre mieux en entretien.

## Déroulé proposé

1. Lucas : projet GCP, facturation, budget, `bq_setup.sh` dans Cloud Shell, et si possible la clé `claude-dev`.
2. Moi, en parallèle : squelette dbt, seeds, staging, `load_simulated.py`, CI `dbt parse`.
3. Chargement du simulé, premier `dbt build`, correction des tests.
4. Intermediate et marts, coût d'un échec, comparaison avec les effets du scénario.
5. Documentation, PR (lien de comparaison et fichier de description, comme d'habitude).

## Décisions à prendre

1. **Accès BigQuery pour moi** : clé `claude-dev` limitée au simulé (recommandé), ou Lucas lance les commandes.
2. **Réel au jalon 3** : tables `raw_real` créées vides, remplies au jalon 4 (recommandé, la collecte réelle commence à peine), ou un premier chargement manuel dès maintenant (il faudrait alors donner un mot de passe à `analytics_reader` maintenant).
3. **Métiers sans hypothèse de coût** : ajouter à `couts.yaml` des familles de coût, toutes au statut `hypothese`, et rattacher chacun des 23 métiers à une famille (recommandé) :

   | Famille | Métiers | Panier, perte, reprogrammation proposés |
   | --- | --- | --- |
   | les 6 existantes | boulangerie, fleuriste, pharmacie, sante_domicile, coursier, traiteur | inchangés |
   | `alimentaire_frais` | epicerie, primeur, boucherie, fromagerie | 35 €, 0,5, 0,5 |
   | `restauration` | restauration | 30 €, 0,9, 0,1 |
   | `commerce` | commerce_detail, vente_en_ligne, grossiste, caviste | 60 €, 0,0, 0,9 |
   | `service_sans_marchandise` | aide_domicile, pressing, batiment, entretien, maintenance, association, collectivite | 0 €, 0,0, 0,9 |
   | `inconnu` | `autre` et métier non renseigné | 0 €, 0,0, 0,9 : seul le temps et les km comptent, borne basse prudente |

   Le panier déclaré dans le questionnaire (tranches) pourra remplacer ces valeurs par espace au jalon 8.
4. **Fourchette** : scénarios bas et haut « tout bas » et « tout haut » (recommandé, simple à expliquer), ou simulation de Monte-Carlo (tirages aléatoires des hypothèses), plus précise mais plus longue ; plutôt au jalon 8 si besoin.

## Compétences à travailler en parallèle

Ce jalon mobilise des compétences qu'il vaut la peine de travailler à côté, parce qu'elles seront testées en entretien :

1. **SQL analytique** : `GROUP BY`, jointures, puis fonctions de fenêtre (`ROW_NUMBER() OVER (PARTITION BY …)`), qui servent à trouver le premier passage d'un arrêt. C'est la compétence la plus demandée en test technique Data Analyst. Exercice proposé : réécrire `int_stop_first_pass` soi-même avant de lire ma version.
2. **Modélisation dimensionnelle** : savoir dire ce qu'est le grain d'une table de faits, et pourquoi une dimension est séparée. Référence classique : *The Data Warehouse Toolkit* de Ralph Kimball (chapitres 1 et 2).
3. **dbt** : le cours gratuit « dbt Fundamentals » (dbt Learn, environ 5 heures) couvre exactement ce que le jalon utilise : modèles, `ref()`, sources, tests, documentation.
4. **Google Cloud, droits IAM** : comprendre la différence entre un rôle sur le projet et un rôle sur un dataset. Les étapes de la section « Ce que Lucas doit faire » en sont un premier exercice.

## Pour l'entretien

Ce que ce jalon permet de raconter, et les traces à garder :

- **Le récit** : « J'ai construit un entrepôt en couches avec dbt, où chaque règle métier (qu'est-ce qu'un échec, combien il coûte) est écrite une seule fois, testée et documentée, et où une donnée simulée ne peut jamais passer pour réelle. »
- **Les preuves** : le graphe de lignage dbt (capture dans le README), la liste des tests et ce qu'ils ont attrapé (les anomalies injectées), le schéma en étoile, ce plan et le journal des décisions.
- **Les questions probables** : pourquoi BigQuery plutôt que Postgres ; pourquoi des vues en staging et des tables en marts ; comment on gère des hypothèses incertaines (fourchettes, seeds versionnées) ; comment on protège les données réelles (HMAC, datasets séparés, compte de service sans accès au réel).

## Décisions de Lucas (4 décembre 2026)

1. **Accès BigQuery** : clé `claude-dev` limitée au simulé et aux datasets de développement. Lucas garde la main pour intervenir lui aussi.
2. **Réel** : tables `raw_real` créées vides, remplies au jalon 4.
3. **Familles de coût** : validées, avec en plus une fourchette (bas, central, haut) pour chaque hypothèse par famille (`couts.yaml` version 1.1.0). Question de Lucas : jusqu'où les estimations sont-elles fiables ? Réponse consignée ci-dessous.
4. **Fourchette** : scénarios « tout bas » / « tout haut » ; Monte-Carlo éventuel au jalon 8.

### Fiabilité des coûts, et comment l'améliorer

Les composantes du coût d'un échec n'ont pas la même solidité :

| Composante | Origine | Fiabilité |
| --- | --- | --- |
| Minutes et km par arrêt | mesurés sur chaque tournée | bonne |
| Coût au km, coût horaire | barème fiscal, SMIC | correcte (sourcée) |
| Panier moyen, taux de perte, reprogrammation, minutes de gestion | hypothèses | faible |

Exemple (boulangerie, 10 min et 2 km par arrêt, valeurs centrales) : passage perdu 3,70 €, gestion 1,20 €, produit perdu 15 €. Le produit perdu pèse environ 75 % du coût : c'est l'hypothèse à fiabiliser en premier (analyse de sensibilité).

Leviers, du plus simple au plus solide :

1. **Panier déclaré** : les réponses au questionnaire (ajout 6 du jalon 2) remplaceront le panier supposé, par métier, dès qu'il y en aura assez (jalon 8).
2. **Taux de reprogrammation mesuré** : les arrêts relivrés après un échec sont marqués (`is_redelivery`, `redelivery_reason`). Le taux réel pourra être calculé quand les données réelles couvriront quelques semaines.
3. **Entretiens de 3 à 5 artisans** : seuls eux connaissent le taux de perte et le temps de gestion réels.

### Écarts au plan, constatés en cours de route

- **dbt Core 1.12 plutôt que dbt v2** : dbt v2 (réécrit en Rust, licence propre) est désormais l'installation par défaut. Le jalon reste sur dbt Core 1.12, open source et maintenu, qui correspond au cours « dbt Fundamentals » ; le projet évite toute fonction dépréciée (`dbt parse --warn-error` en CI) pour pouvoir migrer plus tard.
- **Nom de la variable de la clé** : `GCP_SA_KEY_B64` au lieu de `GCP_SA_KEY_JSON`. Encodée en base64, la clé tient sur une ligne et ses guillemets ne sont pas abîmés par le champ de saisie.
- **Pas de partitionnement des tables brutes** (voir « Couche brute »).
