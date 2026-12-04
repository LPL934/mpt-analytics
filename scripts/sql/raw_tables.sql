-- Généré par scripts/raw_ddl.py depuis contracts/raw_tables.yaml : ne pas modifier à la main.

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.orgs` (
  org_key STRING,
  metier STRING,
  metier_autre STRING,
  plan STRING,
  working_days STRING,
  created_at TIMESTAMP,
  deleted_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un espace entreprise (instantané quotidien)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.orgs` (
  org_key STRING,
  metier STRING,
  metier_autre STRING,
  plan STRING,
  working_days STRING,
  created_at TIMESTAMP,
  deleted_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un espace entreprise (instantané quotidien)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.drivers` (
  driver_key STRING,
  org_key STRING,
  vehicle_type STRING,
  work_start_time STRING,
  work_end_time STRING,
  has_email BOOL,
  has_phone BOOL,
  is_active BOOL,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un livreur (instantané quotidien)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.drivers` (
  driver_key STRING,
  org_key STRING,
  vehicle_type STRING,
  work_start_time STRING,
  work_end_time STRING,
  has_email BOOL,
  has_phone BOOL,
  is_active BOOL,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un livreur (instantané quotidien)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.routes` (
  route_key STRING,
  org_key STRING,
  driver_key STRING,
  route_date DATE,
  stops_count INT64,
  distance_km FLOAT64,
  duration_min INT64,
  published_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : une tournée publiée (livreur × jour)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.routes` (
  route_key STRING,
  org_key STRING,
  driver_key STRING,
  route_date DATE,
  stops_count INT64,
  distance_km FLOAT64,
  duration_min INT64,
  published_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : une tournée publiée (livreur × jour)");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.stop_facts` (
  stop_key STRING,
  route_key STRING,
  stop_rank INT64,
  planned_arrival STRING,
  tw_start STRING,
  tw_end STRING,
  is_planned_late BOOL,
  travel_min_from_prev FLOAT64,
  geocode_approximate BOOL,
  is_redelivery BOOL,
  redelivery_reason STRING,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un arrêt d'une tournée publiée");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.stop_facts` (
  stop_key STRING,
  route_key STRING,
  stop_rank INT64,
  planned_arrival STRING,
  tw_start STRING,
  tw_end STRING,
  is_planned_late BOOL,
  travel_min_from_prev FLOAT64,
  geocode_approximate BOOL,
  is_redelivery BOOL,
  redelivery_reason STRING,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un arrêt d'une tournée publiée");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.stop_status_history` (
  stop_key STRING,
  route_key STRING,
  status STRING,
  changed_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un changement de statut");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.stop_status_history` (
  stop_key STRING,
  route_key STRING,
  status STRING,
  changed_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un changement de statut");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.product_events` (
  event_id STRING,
  org_key STRING,
  device_key STRING,
  event STRING,
  props STRING,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un événement produit");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.product_events` (
  event_id STRING,
  org_key STRING,
  device_key STRING,
  event STRING,
  props STRING,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un événement produit");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.feedback` (
  feedback_id STRING,
  org_key STRING,
  metier STRING,
  outil_precedent STRING,
  frequence STRING,
  rating_global INT64,
  rating_optim INT64,
  rating_ui INT64,
  rating_geocoding INT64,
  comment_optim STRING,
  comment_ui STRING,
  manque STRING,
  panier_moyen_tranche STRING,
  prix_max_mensuel INT64,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : une réponse au questionnaire");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.feedback` (
  feedback_id STRING,
  org_key STRING,
  metier STRING,
  outil_precedent STRING,
  frequence STRING,
  rating_global INT64,
  rating_optim INT64,
  rating_ui INT64,
  rating_geocoding INT64,
  comment_optim STRING,
  comment_ui STRING,
  manque STRING,
  panier_moyen_tranche STRING,
  prix_max_mensuel INT64,
  created_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : une réponse au questionnaire");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.stop_status` (
  stop_key STRING,
  route_key STRING,
  status STRING,
  updated_at TIMESTAMP,
  redelivery_date DATE,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : dernier statut d'un arrêt");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_real.deleted_orgs` (
  org_key STRING,
  deleted_at TIMESTAMP,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Réel. Grain : un espace supprimé");

CREATE TABLE IF NOT EXISTS `__PROJECT__.raw_simulated.feedback_labels` (
  feedback_id STRING,
  field STRING,
  topic STRING,
  sentiment STRING,
  source STRING,
  loaded_at TIMESTAMP,
  scenario_version STRING
)
OPTIONS (description = "Simulé. Grain : un thème présent dans une réponse simulée");
