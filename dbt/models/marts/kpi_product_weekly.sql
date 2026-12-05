-- Contexte : santé du produit, une ligne par semaine (lundi) et par source. Noms des KPI : docs/kpi.md.
-- Numérateurs et dénominateurs sont gardés pour que Power BI ré-agrège sans faire la moyenne de taux.
-- Espace actif : tournées publiées sur au moins 3 jours distincts. Le produit (get_org_kpis) applique
-- cette règle aux 7 derniers jours glissants ; ici, par semaine calendaire, pour tracer une courbe.
with routes as (
  select
    source,
    date_trunc(route_date, isoweek) as week_start,
    org_key,
    count(*) as routes_published,
    count(distinct route_date) as publish_days,
    sum(stops_count) as stops_published,
    sum(distance_km) as distance_km,
    sum(duration_min) as duration_min
  from {{ ref('fct_routes') }}
  group by source, week_start, org_key
),

org_events as (
  select
    source,
    week_start,
    org_key,
    countif(event = 'team_feature_used') > 0 as used_team,
    countif(event = 'portal_opened') > 0 as opened_portal
  from {{ ref('fct_product_events') }}
  where org_key is not null
  group by source, week_start, org_key
),

optim as (
  select
    source,
    week_start,
    count(*) as optimizations,
    sum(optim_stops) as optim_stops,
    sum(optim_unplanned) as optim_unplanned
  from {{ ref('fct_product_events') }}
  where event = 'route_optimized' and not coalesce(optim_cached, false)
  group by source, week_start
),

weekly as (
  select
    r.source,
    r.week_start,
    count(*) as orgs_publishing,
    countif(r.publish_days >= 3) as orgs_active,
    countif(r.publish_days >= 3 and coalesce(e.used_team, false)) as orgs_active_using_team,
    countif(coalesce(e.opened_portal, false)) as orgs_publishing_portal_opened,
    sum(r.routes_published) as routes_published,
    sum(r.stops_published) as stops_published,
    sum(r.distance_km) as distance_km,
    sum(r.duration_min) as duration_min
  from routes as r
  left join org_events as e using (source, week_start, org_key)
  group by r.source, r.week_start
),

weeks as (
  select source, week_start from weekly
  union distinct
  select source, week_start from optim
),

data_end as (
  select source, max(route_date) as last_data_date
  from {{ ref('fct_routes') }}
  group by source
)

select
  w.source,
  w.week_start,
  coalesce(k.orgs_publishing, 0) as orgs_publishing,
  coalesce(k.orgs_active, 0) as orgs_active,
  coalesce(k.orgs_active_using_team, 0) as orgs_active_using_team,
  coalesce(k.orgs_publishing_portal_opened, 0) as orgs_publishing_portal_opened,
  coalesce(k.routes_published, 0) as routes_published,
  coalesce(k.stops_published, 0) as stops_published,
  coalesce(k.distance_km, 0) as distance_km,
  coalesce(k.duration_min, 0) as duration_min,
  coalesce(o.optimizations, 0) as optimizations,
  coalesce(o.optim_stops, 0) as optim_stops,
  coalesce(o.optim_unplanned, 0) as optim_unplanned,
  safe_divide(k.orgs_active_using_team, k.orgs_active) as team_adoption_rate,
  safe_divide(k.orgs_publishing_portal_opened, k.orgs_publishing) as portal_org_rate,
  safe_divide(k.distance_km, k.stops_published) as km_per_stop,
  safe_divide(k.duration_min, k.stops_published) as minutes_per_stop,
  safe_divide(o.optim_unplanned, o.optim_stops) as unplanned_rate,
  date_add(w.week_start, interval 6 day) <= de.last_data_date as is_complete_week,
  {{ is_publishable('coalesce(k.orgs_publishing, 0)') }} as is_publishable
from weeks as w
left join data_end as de using (source)
left join weekly as k using (source, week_start)
left join optim as o using (source, week_start)
