#!/usr/bin/env bash
# Prépare Google Cloud pour le pipeline quotidien (jalon 4), sans aucune clé de compte de service.
#
# Fédération d'identité (Workload Identity Federation) : Google fait confiance aux jetons OIDC que
# GitHub délivre à chaque exécution d'un workflow. Seuls les jobs de CE dépôt, sur la branche main
# et dans l'environnement GitHub « production », peuvent emprunter l'identité de dbt-runner, pour
# une heure au plus. Il n'y a donc aucun secret Google à stocker, ni à faire tourner.
#
# À lancer une fois dans Cloud Shell, depuis la racine du dépôt, après scripts/bq_setup.sh.
# Relançable sans risque.
#
#   bash scripts/gcp_pipeline_setup.sh <identifiant-du-projet-gcp>
set -euo pipefail

PROJECT="${1:?usage : bash scripts/gcp_pipeline_setup.sh ID_DU_PROJET}"
REPO="LPL934/mpt-analytics"
# Identifiant numérique du dépôt : il ne change pas si le dépôt est renommé, et un dépôt recréé
# sous le même nom en aurait un autre. C'est lui que Google vérifie.
REPO_ID="1481918573"
POOL="github"
PROVIDER="mpt-analytics"
SA="dbt-runner@$PROJECT.iam.gserviceaccount.com"
LOCATION="europe-west9"

echo "1/4 API nécessaires"
gcloud services enable iamcredentials.googleapis.com sts.googleapis.com --project="$PROJECT"
NUMBER="$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')"

echo "2/4 Pool d'identités « $POOL » et fournisseur GitHub « $PROVIDER »"
gcloud iam workload-identity-pools describe "$POOL" --project="$PROJECT" --location=global >/dev/null 2>&1 \
  || gcloud iam workload-identity-pools create "$POOL" --project="$PROJECT" --location=global \
       --display-name="GitHub Actions"
CONDITION="assertion.repository_id == '$REPO_ID' && assertion.ref == 'refs/heads/main' && assertion.environment == 'production'"
if gcloud iam workload-identity-pools providers describe "$PROVIDER" --project="$PROJECT" --location=global \
     --workload-identity-pool="$POOL" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers update-oidc "$PROVIDER" --project="$PROJECT" --location=global \
    --workload-identity-pool="$POOL" --attribute-condition="$CONDITION" >/dev/null
else
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" --project="$PROJECT" --location=global \
    --workload-identity-pool="$POOL" --display-name="$REPO" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id,attribute.repository=assertion.repository" \
    --attribute-condition="$CONDITION"
fi

echo "3/4 Le dépôt peut emprunter l'identité de dbt-runner"
gcloud iam service-accounts add-iam-policy-binding "$SA" --project="$PROJECT" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/attribute.repository_id/$REPO_ID" \
  >/dev/null

echo "4/4 dbt-runner peut écrire dans raw_real (il ne pouvait que lire)"
bq query --quiet --project_id="$PROJECT" --location="$LOCATION" --use_legacy_sql=false \
  "GRANT \`roles/bigquery.dataEditor\` ON SCHEMA \`$PROJECT.raw_real\` TO 'serviceAccount:$SA'" >/dev/null

cat <<OUT

Terminé. À recopier dans GitHub : Settings → Environments → production → Environment variables

  GCP_PROJECT_ID     $PROJECT
  GCP_WIF_PROVIDER   projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/providers/$PROVIDER
  GCP_SERVICE_ACCOUNT $SA

Ce ne sont pas des secrets : sans un jeton GitHub de ce dépôt, ils ne permettent rien.
OUT
