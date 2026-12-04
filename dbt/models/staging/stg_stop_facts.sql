-- Un arrêt d'une tournée publiée. Heures converties en minutes depuis minuit (heure de Paris).
-- Les arrêts dont la tournée est inconnue sont écartés ici et comptés dans stg_quality_issues.
with raw as (
  {{ union_raw('stop_facts') }}
),

deduplicated as (
  select *
  from raw
  qualify row_number() over (partition by stop_key order by loaded_at desc) = 1
)

select
  s.stop_key,
  s.route_key,
  s.stop_rank,
  s.planned_arrival,
  {{ hhmm_to_min('s.planned_arrival') }} as planned_arrival_min,
  {{ hhmm_to_min('s.tw_start') }} as tw_start_min,
  {{ hhmm_to_min('s.tw_end') }} as tw_end_min,
  s.tw_start is not null or s.tw_end is not null as has_time_window,
  s.is_planned_late,
  s.travel_min_from_prev,
  s.geocode_approximate,
  s.is_redelivery,
  s.redelivery_reason,
  s.source,
  s.loaded_at,
  s.scenario_version
from deduplicated as s
inner join {{ ref('stg_routes') }} as r using (route_key)
