-- Réconciliation : le total « tous métiers » des KPI mensuels égale la somme des arrêts de fct_stops.
-- Protège contre une jointure qui perd ou double des lignes en chemin.
with facts as (
  select source, count(*) as stops, round(sum(failure_cost_eur), 2) as cost
  from {{ ref('fct_stops') }}
  group by source
),

kpis as (
  select source, sum(stops_published) as stops, round(sum(failure_cost_eur), 2) as cost
  from {{ ref('kpi_failure_cost_monthly') }}
  where metier = 'tous'
  group by source
)

select f.source, f.stops as stops_facts, k.stops as stops_kpi, f.cost as cost_facts, k.cost as cost_kpi
from facts as f
full outer join kpis as k using (source)
where f.stops is distinct from k.stops or abs(coalesce(f.cost, 0) - coalesce(k.cost, 0)) > 0.01
