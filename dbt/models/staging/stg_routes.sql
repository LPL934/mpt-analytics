-- Une tournée publiée (livreur × jour). Une republication remplace la précédente : on garde la plus récente.
with raw as (
  {{ union_raw('routes') }}
)

select
  route_key,
  org_key,
  driver_key,
  route_date,
  stops_count,
  distance_km,
  duration_min,
  published_at,
  source,
  loaded_at,
  scenario_version
from raw
qualify row_number() over (partition by route_key order by loaded_at desc, published_at desc) = 1
