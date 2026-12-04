# Échantillon simulé

Une semaine de données **entièrement simulées** (du 23 au 29 novembre 2026, scénario 1.0.0), au format des tables brutes décrit dans `contracts/raw_tables.yaml`. Aucune donnée réelle.

Regénérer :

```bash
python -m simulator --start 2026-11-23 --end 2026-11-29 --out data/sample_simulated --format csv
```

Pour une année complète, écrire hors du dépôt (le dossier `data/local/` est ignoré par git) :

```bash
python -m simulator --start 2026-01-01 --end 2026-12-02 --out data/local --format parquet
```
