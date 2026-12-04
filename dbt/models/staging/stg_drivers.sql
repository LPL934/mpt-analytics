-- Un livreur, version la plus récente de l'instantané quotidien.
with raw as (
  {{ union_raw('drivers') }}
)

select
  driver_key,
  org_key,
  vehicle_type,
  work_start_time,
  work_end_time,
  {{ hhmm_to_min('work_start_time') }} as work_start_min,
  {{ hhmm_to_min('work_end_time') }} as work_end_min,
  has_email,
  has_phone,
  is_active,
  created_at,
  source,
  loaded_at,
  scenario_version
from raw
qualify row_number() over (partition by driver_key order by loaded_at desc) = 1
