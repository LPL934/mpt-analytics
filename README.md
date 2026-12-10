# MPT Analytics

Plateforme analytique et IA de [Ma Petite Tournée](https://mapetitetournee.com), outil gratuit d'optimisation de tournées de livraison pour artisans et PME.

Projet d'apprentissage et de démonstration Data/BI + AI Engineer, construit autour d'une question :

> **Les livraisons ratées coûtent cher aux artisans. Ma Petite Tournée peut-elle les réduire, et en faire une offre payante ?**

1. **Chiffrer** le coût des échecs par métier, créneau et jour (BigQuery, dbt, Power BI).
2. **Réduire** les échecs avec un modèle de risque d'absence et une alerte, gain mesuré par test A/B.
3. **Monétiser** : segments, disposition à payer, business case d'une offre « Pro ».

Les LLM (classification des retours, rapport hebdomadaire, assistant question → SQL) servent ce récit.

**Ce dépôt ne contient que des données simulées.** Les données réelles du produit ne quittent jamais l'espace privé (voir [docs/PROJET.md](docs/PROJET.md), section 4). Une vérification en CI refuse tout fichier de données hors de `data/sample_simulated/`.

## Le dashboard (données simulées)

Quatre pages dans l'ordre du récit : combien coûtent les livraisons ratées, où et quand elles échouent, ce qu'une alerte ferait gagner (jalons 7 et 8), et si les espaces utilisent vraiment l'outil. Projet Power BI : [`powerbi/mpt-demo/`](powerbi/mpt-demo/) ; export : [PDF](powerbi/mpt-demo.pdf) ; explications : [docs/dashboard.md](docs/dashboard.md).

| Coût des livraisons ratées | Où et quand |
| --- | --- |
| ![Page 1](docs/img/dashboard-p1.png) | ![Page 2](docs/img/dashboard-p2.png) |
| **Santé du produit** | **Gain de l'alerte (à venir)** |
| ![Page 4](docs/img/dashboard-p4.png) | ![Page 3](docs/img/dashboard-p3.png) |

Tous les chiffres sont simulés. Ils se réconcilient avec les calculs SQL de l'entrepôt (coût d'un échec 23,75 €, concentration 70,2 %, activation 33,6 % : [guide, étape 7](docs/guide-power-bi.md)).

## Démarrage

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
pytest -q

# une année simulée, hors du dépôt (data/local/ est ignoré par git)
python -m simulator --start 2026-01-01 --end 2026-12-02 --out data/local --format parquet
python analyses/01_exploration_simulee.py data/local

# entrepôt BigQuery (voir docs/guide-mise-en-route-gcp.md pour créer le projet)
export GCP_PROJECT_ID=...
python scripts/load_simulated.py --project $GCP_PROJECT_ID --start 2026-01-01
cd dbt && dbt build --profiles-dir .
```

## Organisation

| Dossier | Contenu |
| --- | --- |
| `docs/` | [document de référence](docs/PROJET.md), [dictionnaire des KPI](docs/kpi.md), [plan du jalon 2](docs/plan-jalon-2.md), [inventaire des données](docs/inventaire-donnees.md), [fiche RGPD](docs/rgpd.md), [exploration du simulé](docs/exploration-simulee.md), [pipeline quotidien](docs/pipeline.md), [dashboard](docs/dashboard.md) |
| `dbt/` | entrepôt BigQuery : staging, intermediate, marts (modèle en étoile), tests et documentation ([description](docs/entrepot.md)) |
| `scripts/` | création des datasets BigQuery, fédération d'identité GitHub, extraction du réel, chargement du simulé, génération des seeds et du SQL des tables brutes |
| `powerbi/` | requêtes Power Query, mesures DAX et thème du dashboard ; projet de démo `mpt-demo/` (simulé seulement) ([description](docs/dashboard.md), [guide](docs/guide-power-bi.md)) |
| `.github/workflows/` | CI (tests, `dbt parse`) et pipeline quotidien ([description](docs/pipeline.md)) |
| `hypotheses/` | hypothèses économiques du coût d'un échec, sourcées ou à valider, avec fourchettes |
| `contracts/` | contrat des tables brutes, commun à l'extraction réelle et au simulateur |
| `simulator/` | générateur de données simulées et son scénario (`scenario.yaml` = effets injectés, vérité terrain) |
| `analyses/` | explorations (cellules `# %%`, ouvrables comme notebooks dans VS Code) |
| `data/sample_simulated/` | une semaine d'exemple, simulée |
| `tests/` | tests du simulateur : contrat, marquage `simulated`, déterminisme, effets injectés |

## Avancement

| Jalon | Statut |
| --- | --- |
| 0. Cadrage | fait |
| 1. Simulateur + exploration | fait |
| 2. Collecte dans le produit | fait (en production depuis le 3 décembre 2026) |
| 3. Entrepôt BigQuery + dbt, coût d'un échec | fait ([plan](docs/plan-jalon-3.md), [description](docs/entrepot.md), [mise en route GCP](docs/guide-mise-en-route-gcp.md)) |
| 4. Pipeline quotidien | fait, en production depuis le 4 décembre 2026 ([plan](docs/plan-jalon-4.md), [fonctionnement](docs/pipeline.md), [mise en route](docs/guide-mise-en-route-pipeline.md)) |
| 5. Dashboard Power BI | fait : 4 pages, projet de démo dans `powerbi/mpt-demo/`, [PDF](powerbi/mpt-demo.pdf) ([plan](docs/plan-jalon-5.md), [description](docs/dashboard.md), [guide](docs/guide-power-bi.md)) |
| 6. Modèle de risque d'absence | à venir |
| 7. Gain de l'alerte (test A/B) | à venir |
| 8. Business case offre Pro | à venir |
| 9. LLM : retours et rapport hebdo | à venir |
| 10. Bonus : question → SQL | à venir |
| 11. Portfolio | à venir |
