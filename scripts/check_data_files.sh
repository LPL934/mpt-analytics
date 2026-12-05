#!/usr/bin/env bash
# Refuse tout fichier de données versionné hors de data/sample_simulated/sim_*, à part les seeds dbt
# de référence (dbt/seeds/hyp_* et cal_* : hypothèses et calendrier, aucune donnée d’usage).
# Les données réelles ne doivent jamais entrer dans ce dépôt public (docs/PROJET.md, section 4).
set -euo pipefail
bad=$(git ls-files | grep -Ei '\.(csv|parquet|json|jsonl|xlsx|pbix|abf|db|duckdb)$' \
  | grep -Ev '^data/sample_simulated/sim_[^/]+$' \
  | grep -Ev '^dbt/seeds/(hyp|cal)_[^/]+\.csv$' \
  | grep -Ev '^powerbi/theme-mpt\.json$' \
  | grep -Ev '^powerbi/mpt-demo/[^.][^/]*\.(Report|SemanticModel)/.+\.json$' \
  | grep -Ev '^powerbi/mpt-demo/[^/]+\.(Report|SemanticModel)/\.pbi/editorSettings\.json$' || true)
if [ -n "$bad" ]; then
  echo "Fichiers de données interdits hors de data/sample_simulated/sim_* :"
  echo "$bad"
  exit 1
fi
echo "OK : aucun fichier de données hors de data/sample_simulated/."

# Projet Power BI : seul powerbi/mpt-demo/ est versionné, et il doit lire marts_public (simulé seulement).
stray=$(git ls-files | grep -Ei '\.(pbip|pbir|pbism|tmdl)$' | grep -Ev '^powerbi/mpt-demo/' || true)
if [ -n "$stray" ]; then
  echo "Fichiers Power BI hors de powerbi/mpt-demo/ :"
  echo "$stray"
  exit 1
fi
expr=$(git ls-files 'powerbi/mpt-demo/*expressions.tmdl')
if [ -n "$expr" ] && ! grep -Eq 'expression Dataset = "marts_public"' $expr; then
  echo "Le projet de démo doit lire le dataset marts_public (paramètre Dataset), jamais marts."
  exit 1
fi
echo "OK : projet Power BI de démo limité à marts_public."
