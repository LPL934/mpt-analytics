# MPT Analytics

Plateforme analytique et IA de [Ma Petite Tournée](https://mapetitetournee.com), outil gratuit d'optimisation de tournées de livraison pour artisans et PME.

Projet d'apprentissage et de démonstration Data/BI + AI Engineer : entrepôt BigQuery modélisé avec dbt, dashboard Power BI, classification LLM, prédiction d'absence, rapport hebdo rédigé par LLM, assistant question → SQL.

**Ce dépôt ne contient que des données simulées.** Les données réelles du produit ne quittent jamais l'espace privé (voir [docs/PROJET.md](docs/PROJET.md), section 4). Une vérification en CI refuse tout fichier de données hors de `data/sample_simulated/`.

## Démarrage

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
pytest -q

# une année simulée, hors du dépôt (data/local/ est ignoré par git)
python -m simulator --start 2026-01-01 --end 2026-12-02 --out data/local --format parquet
python analyses/01_exploration_simulee.py data/local
```

## Organisation

| Dossier | Contenu |
| --- | --- |
| `docs/` | [document de référence](docs/PROJET.md), [dictionnaire des KPI](docs/kpi.md), [inventaire des données](docs/inventaire-donnees.md), [fiche RGPD](docs/rgpd.md), [exploration du simulé](docs/exploration-simulee.md) |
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
| 2. Collecte dans le produit | plan en validation |
| 3. Entrepôt BigQuery + dbt | à venir |
| 4. Pipeline quotidien | à venir |
| 5. Dashboard Power BI | à venir |
| 6 à 9. Briques IA | à venir |
| 10. Portfolio | à venir |
