#!/usr/bin/env bash
# Prépare BigQuery pour MPT Analytics : datasets, comptes de service, droits, tables brutes.
# À lancer une fois dans Cloud Shell, depuis la racine du dépôt. Relançable sans risque :
# chaque étape vérifie ce qui existe déjà.
#
#   bash scripts/bq_setup.sh <identifiant-du-projet-gcp>
set -euo pipefail

PROJECT="${1:?usage : bash scripts/bq_setup.sh ID_DU_PROJET}"
LOCATION="europe-west9"
q() { bq query --quiet --project_id="$PROJECT" --location="$LOCATION" --use_legacy_sql=false "$1" >/dev/null; }

echo "1/5 API BigQuery"
gcloud services enable bigquery.googleapis.com iam.googleapis.com --project="$PROJECT"

echo "2/5 Datasets (région $LOCATION)"
declare -A DATASETS=(
  [raw_real]="Réel : copie des vues analytics du produit. Accès restreint, jamais public."
  [raw_simulated]="Simulé : sorties du simulateur."
  [hypotheses]="Seeds dbt : hypothèses de coût et calendrier."
  [staging]="dbt : modèles préparés et règles métier (vues)."
  [marts]="dbt : modèle en étoile et tables de KPI."
  [marts_public]="dbt : vues publiques, données simulées uniquement."
  [dev_hypotheses]="dbt, développement : hypotheses."
  [dev_staging]="dbt, développement : staging."
  [dev_marts]="dbt, développement : marts."
  [dev_marts_public]="dbt, développement : marts_public."
)
for ds in "${!DATASETS[@]}"; do
  q "CREATE SCHEMA IF NOT EXISTS \`$PROJECT.$ds\` OPTIONS (location = '$LOCATION', description = '${DATASETS[$ds]}')"
done

echo "3/5 Comptes de service"
for sa in dbt-runner claude-dev; do
  email="$sa@$PROJECT.iam.gserviceaccount.com"
  gcloud iam service-accounts describe "$email" --project="$PROJECT" >/dev/null 2>&1 \
    || gcloud iam service-accounts create "$sa" --project="$PROJECT" --display-name="$sa"
  # Le droit de lancer des requêtes se donne au niveau du projet ; l'accès aux données, dataset par dataset.
  gcloud projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$email" \
    --role="roles/bigquery.jobUser" --condition=None >/dev/null
done

echo "4/5 Droits par dataset"
grant() { q "GRANT \`$2\` ON SCHEMA \`$PROJECT.$3\` TO 'serviceAccount:$1@$PROJECT.iam.gserviceaccount.com'"; }
for ds in raw_simulated hypotheses staging marts marts_public dev_hypotheses dev_staging dev_marts dev_marts_public; do
  grant dbt-runner roles/bigquery.dataEditor "$ds"
done
# Écriture : le pipeline quotidien (jalon 4) remplace raw_real chaque nuit.
grant dbt-runner roles/bigquery.dataEditor raw_real
# claude-dev : simulé et développement seulement, aucun droit sur raw_real ni sur la production.
for ds in raw_simulated dev_hypotheses dev_staging dev_marts dev_marts_public; do
  grant claude-dev roles/bigquery.dataEditor "$ds"
done

echo "5/5 Tables brutes (contrat)"
sed "s/__PROJECT__/$PROJECT/g" scripts/sql/raw_tables.sql | bq query --quiet --project_id="$PROJECT" \
  --location="$LOCATION" --use_legacy_sql=false >/dev/null

echo "Terminé. Datasets :"
bq ls --project_id="$PROJECT"
