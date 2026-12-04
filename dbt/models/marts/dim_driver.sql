-- Un livreur : véhicule et horaires. Ni nom, ni e-mail, ni téléphone (seulement leur présence).
select
  driver_key,
  org_key,
  vehicle_type,
  work_start_min,
  work_end_min,
  has_email,
  has_phone,
  is_active,
  source,
  scenario_version
from {{ ref('stg_drivers') }}
