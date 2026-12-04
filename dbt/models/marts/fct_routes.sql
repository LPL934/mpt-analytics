{{ config(
    partition_by={'field': 'route_date', 'data_type': 'date', 'granularity': 'month'},
    cluster_by=['source', 'org_key']
) }}
-- Une tournée publiée, avec ses arrêts statués, ses échecs et leur coût.
with stops as (
  select
    route_key,
    count(*) as stops_published,
    countif(is_statued) as stops_statued,
    countif(is_failure) as failures,
    countif(is_absence) as absences,
    sum(failure_cost_eur_low) as failure_cost_eur_low,
    sum(failure_cost_eur) as failure_cost_eur,
    sum(failure_cost_eur_high) as failure_cost_eur_high,
    sum(revenue_at_risk_eur) as revenue_at_risk_eur
  from {{ ref('fct_stops') }}
  group by route_key
)

select
  r.route_key,
  r.org_key,
  r.driver_key,
  r.route_date,
  r.published_at,
  r.stops_count,
  r.distance_km,
  r.duration_min,
  coalesce(s.stops_published, 0) as stops_published,
  coalesce(s.stops_statued, 0) as stops_statued,
  coalesce(s.failures, 0) as failures,
  coalesce(s.absences, 0) as absences,
  coalesce(s.failure_cost_eur_low, 0) as failure_cost_eur_low,
  coalesce(s.failure_cost_eur, 0) as failure_cost_eur,
  coalesce(s.failure_cost_eur_high, 0) as failure_cost_eur_high,
  coalesce(s.revenue_at_risk_eur, 0) as revenue_at_risk_eur,
  r.source,
  r.scenario_version
from {{ ref('stg_routes') }} as r
left join stops as s using (route_key)
