# Le dashboard Power BI

> Jalon 5. Ce que montre chaque page, pourquoi elle le montre ainsi, et ses limites. Construction pas à pas : [guide-power-bi.md](guide-power-bi.md). Plan et décisions : [plan-jalon-5.md](plan-jalon-5.md). Définitions des KPI : [kpi.md](kpi.md).

## Le récit en quatre pages

Le dashboard ne présente pas un catalogue d'indicateurs. Il répond à la problématique du projet, dans l'ordre où on la raconte :

> **Les livraisons ratées coûtent cher aux artisans. Ma Petite Tournée peut-elle les réduire, et en faire une offre payante ?**

| Page | Question | Indicateurs clés | Statut |
| --- | --- | --- | --- |
| 1. Coût des livraisons ratées | Combien, et dans quelle fourchette ? | `failure_cost_eur`, `failure_unit_cost_eur`, `revenue_at_risk_eur`, `failure_rate`, `failure_cost_per_org_month_eur` | jalon 5 |
| 2. Où et quand | Quels créneaux et quels jours concentrent les échecs ? | `absence_rate_by_slot`, `failure_cost_top20_slots_share`, `planned_late_failure_share` | jalon 5 |
| 3. Gain de l'alerte et offre Pro | Combien d'échecs une alerte éviterait, pour quel gain, à quel prix ? | `net_saving_est_eur`, `wtp_median_eur`… | page réservée, jalons 7 et 8 |
| 4. Contexte : santé du produit | Les espaces utilisent-ils vraiment l'outil ? | `orgs_active`, `activation_rate_7d`, `retention_week_n`, `status_coverage_rate`, `satisfaction_avg` | jalon 5 |

Les pages 1 et 2 répondent au volet « chiffrer ». La page 2 se termine sur `planned_late_failure_share`, la part des échecs déjà prévisibles dans le planning : c'est le pont vers le volet « réduire ». La page 4 vérifie la condition du business case : sans usage réel, pas d'offre payante.

## Architecture

```
BigQuery (Paris)                                   Power BI Desktop
                                                    paramètre Dataset
marts_public  (vues, simulé, groupes ≥ 5) ───┐      ┌──────────────┐
                                             ├────► │ LireTable()  │ ──► 10 tables importées
marts         (tables, réel + simulé)    ───┘      └──────────────┘      + dim_source, Scenario
                                                                          + 41 mesures DAX
```

- **Un seul modèle, deux fichiers.** La démo (`powerbi/mpt-demo/`, format PBIP, versionnée) lit `marts_public` ; le fichier privé, hors du dépôt, lit `marts`. Les vues publiques portent le même nom que les tables (alias dbt), donc seul le paramètre `Dataset` change. Le script `scripts/check_data_files.sh`, lancé en CI, refuse un projet de démo qui lirait `marts` et tout cache de données Power BI.
- **Mode Import.** Les tables (environ 135 000 arrêts simulés) sont copiées dans le fichier : visuels instantanés, aucun coût BigQuery par clic. Le pipeline recalcule les marts chaque nuit ; un clic sur **Actualiser** suffit.

## Le modèle sémantique

```
                 dim_date ─────────────┬──────────────┬──────────────┐
                    │                  │              │              │
 dim_slot ──── fct_stops ──── dim_org ── fct_routes   fct_feedback   kpi_product_weekly
                │      │
         dim_metier  dim_driver

 dim_source ──► fct_stops, fct_routes, fct_feedback, kpi_product_weekly, kpi_retention_cohort
 Scenario (sans relation)        kpi_retention_cohort (seule, sauf dim_source)
```

- Relations plusieurs à un, filtre à sens unique, de la dimension vers les faits. Détection automatique désactivée : elle aurait relié `fct_stops` et `fct_routes` et créé deux chemins de filtre.
- `dim_source` n'est reliée qu'aux faits. `dim_org` reçoit la source par `TREATAS` dans la seule mesure qui en a besoin (`activation_rate_7d`).
- `Scenario` est une **table de paramètres** : le segment choisit bas, central ou haut, et chaque montant lit la colonne correspondante de `fct_stops`.

## Les mesures

Toutes dans [`powerbi/mesures.dax`](../powerbi/mesures.dax), avec le même nom que dans [kpi.md](kpi.md) et dans dbt. Trois règles :

1. **Rapport de sommes.** `failure_rate = DIVIDE([failures], [stops_statued])`, recalculé après chaque filtre. Faire la moyenne de taux mensuels donnerait autant de poids à un mois de 100 arrêts qu'à un mois de 10 000.
2. **Fourchettes.** Chaque montant suit le segment Scénario, et les cartes principales affichent aussi la fourchette basse et haute (`failure_cost_eur_range`). Les hypothèses de coût sont des estimations : un chiffre unique serait trompeur.
3. **Seuil de diffusion.** Les mesures renvoient vide pour un groupe de moins de 5 espaces (`is_publishable`), même dans le fichier privé. `publishable_note` explique pourquoi un visuel est vide.

`failure_cost_top20_slots_share` est calculée à la volée en DAX (regroupement par métier × jour × tranche, puis `TOPN` des 20 % les plus coûteux) : elle suit les filtres et le scénario. La table dbt `kpi_failure_concentration` sert de contrôle sur toute la période.

## Ce qui a été ajouté à l'entrepôt pour la page 4

| Modèle | Grain | Contenu |
| --- | --- | --- |
| `fct_product_events` | un événement | propriétés utiles extraites du JSON (arrêts soumis, non planifiés, cache, fonction équipe, première visite du portail), sans les props brutes |
| `kpi_product_weekly` | semaine × source | espaces ayant publié, actifs (3 jours distincts), utilisant une fonction équipe, dont le portail a été ouvert ; km, minutes, arrêts ; optimisations et arrêts non planifiables ; `is_complete_week` |
| `kpi_retention_cohort` | cohorte × semaine N × source | taille de la cohorte, espaces ayant publié en semaine N |
| `dim_org` (colonnes) | un espace | `first_published_date`, `is_activated_7d`, `is_activation_window_complete` |

Chacun a sa vue publique dans `marts_public` (simulé, groupes d'au moins 5 espaces), et un test singulier `assert_context_kpis_consistent` vérifie les bornes (taux entre 0 et 1, sous-ensembles plus petits que leur ensemble) et réconcilie le nombre de tournées avec `fct_routes`.

## Chiffres de contrôle (simulé, scénario central, toute la période)

Calculés en SQL le 5 décembre 2026 sur `marts_public` ; Power BI doit retrouver exactement les mêmes. Liste complète dans le [guide, étape 7](guide-power-bi.md#étape-7-vérifier-les-chiffres-15-min).

| Indicateur | Valeur |
| --- | --- |
| Coût des échecs (bas · central · haut) | 64 661 · 152 044 · 318 103 € |
| Coût d'un échec | 23,75 € |
| Taux d'échec | 10,1 % |
| Part du coût portée par 20 % des créneaux | 70,2 % |
| Activation à 7 jours | 33,6 % |

Ce sont des données **simulées** : elles montrent que la chaîne fonctionne et retrouve les effets injectés, pas ce que vivent les vrais clients.

## Limites

- **Réel encore mince.** Le détail des arrêts n'est collecté que depuis le 3 décembre 2026. En réel, les pages 1 et 2 restent presque vides tant que peu d'espaces saisissent des statuts, et le seuil de 5 espaces masque les petits groupes.
- **Espaces actifs par semaine calendaire.** Le produit (`get_org_kpis()`) compte « 3 jours distincts sur les 7 derniers jours glissants ». Le dashboard applique la même règle du lundi au dimanche, pour tracer une courbe : les chiffres peuvent différer légèrement.
- **Ouverture du portail approchée.** L'événement `portal_opened` ne dit pas quelle tournée a été ouverte. `portal_org_rate` mesure la part des espaces dont un livreur a ouvert le portail dans la semaine, pas la part des tournées ouvertes (`portal_open_rate` de kpi.md).
- **Pas de lien public.** Le service Power BI refuse les adresses personnelles. La démo se consulte via le dépôt (projet PBIP, PDF, captures). Une publication web avec l'adresse du domaine reste possible ; voir [plan-jalon-5.md](plan-jalon-5.md).
- **Tables de dates automatiques.** Le projet de démo contient encore les tables `LocalDateTable_*` créées par l'option « Date/heure automatique ». Elles ne servent à aucune mesure ; les désactiver (Options → Fichier actif → Chargement des données) allège le modèle.
