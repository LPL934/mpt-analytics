{{ config(
    partition_by={'field': 'event_date', 'data_type': 'date', 'granularity': 'month'},
    cluster_by=['source', 'event']
) }}
-- Un événement produit. Seules les propriétés utiles aux KPI de contexte sont extraites du JSON :
-- les props brutes ne descendent pas dans les marts (liste fermée, comme côté produit).
select
  event_id,
  org_key,
  device_key,
  event,
  created_at,
  event_date,
  date_trunc(event_date, isoweek) as week_start,
  safe.int64(props.stops) as optim_stops,
  safe.int64(props.unplanned) as optim_unplanned,
  safe.bool(props.cached) as optim_cached,
  safe.string(props.feature) as team_feature,
  safe.bool(props.first_visit) as portal_first_visit,
  source,
  scenario_version
from {{ ref('stg_product_events') }}
