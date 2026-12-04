-- Un événement produit (liste blanche du produit, sans donnée personnelle).
with raw as (
  {{ union_raw('product_events') }}
)

select
  event_id,
  org_key,
  device_key,
  event,
  safe.parse_json(props) as props,
  created_at,
  date(created_at, 'Europe/Paris') as event_date,
  source,
  loaded_at,
  scenario_version
from raw
qualify row_number() over (partition by event_id order by loaded_at desc) = 1
