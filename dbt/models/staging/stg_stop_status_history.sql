-- Un changement de statut d'un arrêt. Deux nettoyages, tous deux comptés dans stg_quality_issues :
--   - doublons exacts (même arrêt, même statut, même horodatage) ramenés à une ligne ;
--   - statuts d'un arrêt inconnu (orphelins) écartés.
with raw as (
  {{ union_raw('stop_status_history') }}
),

deduplicated as (
  select *
  from raw
  qualify row_number() over (partition by stop_key, status, changed_at order by loaded_at desc) = 1
)

select
  h.stop_key,
  h.route_key,
  h.status,
  h.changed_at,
  h.source,
  h.loaded_at,
  h.scenario_version
from deduplicated as h
inner join {{ ref('stg_stop_facts') }} as s using (stop_key)
