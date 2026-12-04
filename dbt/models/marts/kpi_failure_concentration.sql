-- Concentration des échecs : part du coût portée par les 20 % de créneaux les plus coûteux.
-- Un créneau = métier × tranche de 30 min × jour de semaine (docs/kpi.md, failure_cost_top20_slots_share).
-- Une part élevée veut dire que quelques créneaux bien ciblés concentrent l'essentiel de la perte.
with cells as (
  select source, metier, weekday_num, slot_id, failure_cost_eur
  from {{ ref('kpi_absence_by_slot') }}
  where metier != 'tous' and stops_statued > 0
),

orgs as (
  select source, count(distinct org_key) as org_count
  from {{ ref('fct_stops') }}
  where is_statued
  group by source
),

ranked as (
  select
    *,
    row_number() over (partition by source order by failure_cost_eur desc) as cost_rank,
    count(*) over (partition by source) as cells_count
  from cells
)

select
  source,
  any_value(o.org_count) as org_count,
  any_value(o.org_count) >= {{ var('min_orgs_publishable') }} as is_publishable,
  any_value(cells_count) as cells_count,
  cast(ceil(any_value(cells_count) * 0.2) as int64) as top_cells_count,
  sum(failure_cost_eur) as failure_cost_eur,
  sum(if(cost_rank <= ceil(cells_count * 0.2), failure_cost_eur, 0)) as failure_cost_top20_eur,
  safe_divide(sum(if(cost_rank <= ceil(cells_count * 0.2), failure_cost_eur, 0)), sum(failure_cost_eur)) as failure_cost_top20_slots_share
from ranked
inner join orgs as o using (source)
group by source
