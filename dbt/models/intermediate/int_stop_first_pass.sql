-- Premier et dernier statut de chaque arrêt statué (au moins un statut autre que pending).
-- Le premier passage définit l'échec (docs/kpi.md) : un arrêt « absent » puis « livré » le soir
-- reste un échec, car le premier passage a été perdu.
with statuses as (
  select stop_key, status, changed_at
  from {{ ref('stg_stop_status_history') }}
  where status != 'pending'
),

ranked as (
  select
    stop_key,
    status,
    changed_at,
    row_number() over (partition by stop_key order by changed_at asc, status) as rank_first,
    row_number() over (partition by stop_key order by changed_at desc, status) as rank_last
  from statuses
)

select
  stop_key,
  max(if(rank_first = 1, status, null)) as first_status,
  max(if(rank_first = 1, changed_at, null)) as first_status_at,
  max(if(rank_last = 1, status, null)) as final_status,
  max(if(rank_last = 1, changed_at, null)) as final_status_at,
  count(*) as status_changes
from ranked
group by stop_key
