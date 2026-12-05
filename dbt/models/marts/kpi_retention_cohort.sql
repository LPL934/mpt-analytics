-- Contexte : rétention par cohorte. Une cohorte = les espaces créés la même semaine (lundi).
-- Une ligne par cohorte, semaine N (0 = semaine de création) et source : combien d'espaces de la
-- cohorte ont publié au moins une tournée pendant la semaine N. Les espaces inconnus, sans date
-- de création, n'entrent dans aucune cohorte.
with orgs as (
  select org_key, source, cohort_week
  from {{ ref('dim_org') }}
  where cohort_week is not null
),

cohorts as (
  select source, cohort_week, count(*) as cohort_size
  from orgs
  group by source, cohort_week
),

last_week as (
  select source, max(date_trunc(route_date, isoweek)) as last_week_start
  from {{ ref('fct_routes') }}
  group by source
),

grid as (
  select c.source, c.cohort_week, c.cohort_size, week_n
  from cohorts as c
  inner join last_week as l using (source)
  cross join unnest(generate_array(0, greatest(date_diff(l.last_week_start, c.cohort_week, week), 0))) as week_n
),

publishing as (
  select distinct
    o.source,
    o.cohort_week,
    o.org_key,
    date_diff(date_trunc(r.route_date, isoweek), o.cohort_week, week) as week_n
  from orgs as o
  inner join {{ ref('fct_routes') }} as r using (source, org_key)
  where r.route_date >= o.cohort_week
)

select
  g.source,
  g.cohort_week,
  g.week_n,
  date_add(g.cohort_week, interval g.week_n week) as week_start,
  g.cohort_size,
  count(p.org_key) as orgs_retained,
  safe_divide(count(p.org_key), g.cohort_size) as retention_week_n,
  {{ is_publishable('g.cohort_size') }} as is_publishable
from grid as g
left join publishing as p using (source, cohort_week, week_n)
group by g.source, g.cohort_week, g.week_n, g.cohort_size
