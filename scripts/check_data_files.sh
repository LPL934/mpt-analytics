#!/usr/bin/env bash
# Refuse tout fichier de données versionné hors de data/sample_simulated/ ou sans préfixe sim_.
# Les données réelles ne doivent jamais entrer dans ce dépôt public (docs/PROJET.md, section 4).
set -euo pipefail
bad=$(git ls-files | grep -Ei '\.(csv|parquet|json|jsonl|xlsx|pbix|db|duckdb)$' \
  | grep -Ev '^data/sample_simulated/sim_[^/]+$' || true)
if [ -n "$bad" ]; then
  echo "Fichiers de données interdits hors de data/sample_simulated/sim_* :"
  echo "$bad"
  exit 1
fi
echo "OK : aucun fichier de données hors de data/sample_simulated/."
