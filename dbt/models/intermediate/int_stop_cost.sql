-- Coût de chaque arrêt, en trois scénarios (bas, central, haut), selon les formules de docs/kpi.md :
--   coût d'un passage = minutes par arrêt / 60 × coût horaire + km par arrêt × coût au km
--   coût d'un échec   = coût d'un passage + minutes de gestion / 60 × coût horaire + panier × taux de perte
--   CA à risque       = panier × (1 − taux de reprogrammation)       (commande annulée)
-- Minutes et km par arrêt viennent de la tournée elle-même ; le reste des hypothèses (seeds).
-- Le scénario bas prend toutes les valeurs qui baissent le coût, le haut toutes celles qui l'augmentent.
with stops as (
  select
    s.*,
    r.org_key,
    r.driver_key,
    r.route_date,
    safe_divide(r.duration_min, r.stops_count) as minutes_per_stop,
    safe_divide(r.distance_km, r.stops_count) as km_per_stop,
    coalesce(o.metier, 'non_renseigne') as metier
  from {{ ref('stg_stop_facts') }} as s
  inner join {{ ref('stg_routes') }} as r using (route_key)
  left join {{ ref('stg_orgs') }} as o on o.org_key = r.org_key
),

with_hypotheses as (
  select
    s.*,
    p.first_status,
    p.first_status_at,
    p.final_status,
    p.final_status_at,
    p.status_changes,
    coalesce(h.famille, u.famille) as famille,
    coalesce(h.hypotheses_version, u.hypotheses_version) as hypotheses_version,
    -- Métier absent de la table de correspondance : famille « inconnu » (temps et km seulement).
    coalesce(h.cout_horaire_bas, u.cout_horaire_bas) as cout_horaire_bas,
    coalesce(h.cout_horaire, u.cout_horaire) as cout_horaire,
    coalesce(h.cout_horaire_haut, u.cout_horaire_haut) as cout_horaire_haut,
    coalesce(h.cout_km_bas, u.cout_km_bas) as cout_km_bas,
    coalesce(h.cout_km, u.cout_km) as cout_km,
    coalesce(h.cout_km_haut, u.cout_km_haut) as cout_km_haut,
    coalesce(h.minutes_gestion_bas, u.minutes_gestion_bas) as minutes_gestion_bas,
    coalesce(h.minutes_gestion, u.minutes_gestion) as minutes_gestion,
    coalesce(h.minutes_gestion_haut, u.minutes_gestion_haut) as minutes_gestion_haut,
    coalesce(h.panier_moyen_bas, u.panier_moyen_bas) as panier_bas,
    coalesce(h.panier_moyen, u.panier_moyen) as panier,
    coalesce(h.panier_moyen_haut, u.panier_moyen_haut) as panier_haut,
    coalesce(h.taux_perte_produit_bas, u.taux_perte_produit_bas) as perte_bas,
    coalesce(h.taux_perte_produit, u.taux_perte_produit) as perte,
    coalesce(h.taux_perte_produit_haut, u.taux_perte_produit_haut) as perte_haut,
    coalesce(h.taux_reprogrammation_bas, u.taux_reprogrammation_bas) as reprog_bas,
    coalesce(h.taux_reprogrammation, u.taux_reprogrammation) as reprog,
    coalesce(h.taux_reprogrammation_haut, u.taux_reprogrammation_haut) as reprog_haut
  from stops as s
  left join {{ ref('int_stop_first_pass') }} as p using (stop_key)
  left join {{ ref('int_hypotheses') }} as h on h.metier = s.metier
  cross join (select * from {{ ref('int_hypotheses') }} where metier = 'non_renseigne') as u
),

flags as (
  select
    *,
    first_status is not null as is_statued,
    coalesce(first_status in ('absent', 'deferred'), false) as is_failure,
    coalesce(first_status = 'absent', false) as is_absence,
    coalesce(first_status = 'deferred', false) as is_deferred,
    coalesce(final_status = 'delivered', false) as is_final_delivered,
    minutes_per_stop / 60 * cout_horaire_bas + km_per_stop * cout_km_bas as passage_cost_eur_low,
    minutes_per_stop / 60 * cout_horaire + km_per_stop * cout_km as passage_cost_eur,
    minutes_per_stop / 60 * cout_horaire_haut + km_per_stop * cout_km_haut as passage_cost_eur_high
  from with_hypotheses
)

select
  stop_key,
  route_key,
  org_key,
  driver_key,
  route_date,
  metier,
  famille,
  stop_rank,
  planned_arrival_min,
  tw_start_min,
  tw_end_min,
  has_time_window,
  is_planned_late,
  travel_min_from_prev,
  geocode_approximate,
  is_redelivery,
  redelivery_reason,
  first_status,
  first_status_at,
  final_status,
  final_status_at,
  coalesce(status_changes, 0) as status_changes,
  is_statued,
  is_failure,
  is_absence,
  is_deferred,
  is_final_delivered,
  is_failure and is_final_delivered as is_recovered,
  minutes_per_stop,
  km_per_stop,
  passage_cost_eur_low,
  passage_cost_eur,
  passage_cost_eur_high,
  if(is_failure, passage_cost_eur_low + minutes_gestion_bas / 60 * cout_horaire_bas + panier_bas * perte_bas, 0) as failure_cost_eur_low,
  if(is_failure, passage_cost_eur + minutes_gestion / 60 * cout_horaire + panier * perte, 0) as failure_cost_eur,
  if(is_failure, passage_cost_eur_high + minutes_gestion_haut / 60 * cout_horaire_haut + panier_haut * perte_haut, 0) as failure_cost_eur_high,
  if(is_failure, panier_bas * (1 - reprog_haut), 0) as revenue_at_risk_eur_low,
  if(is_failure, panier * (1 - reprog), 0) as revenue_at_risk_eur,
  if(is_failure, panier_haut * (1 - reprog_bas), 0) as revenue_at_risk_eur_high,
  hypotheses_version,
  source,
  loaded_at,
  scenario_version
from flags
