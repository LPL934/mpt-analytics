-- Cohérence des KPI de contexte : chaque taux est entre 0 et 1, chaque sous-ensemble est plus petit
-- que son ensemble, et le nombre de tournées des KPI hebdomadaires égale celui de fct_routes.
with weekly as (
  select 'kpi_product_weekly' as model, source, format('%t', week_start) as cle
  from {{ ref('kpi_product_weekly') }}
  where orgs_active > orgs_publishing
     or orgs_active_using_team > orgs_active
     or orgs_publishing_portal_opened > orgs_publishing
     or optim_unplanned > optim_stops
     or team_adoption_rate not between 0 and 1
     or portal_org_rate not between 0 and 1
     or unplanned_rate not between 0 and 1
),

cohorts as (
  select 'kpi_retention_cohort', source, format('%t|%d', cohort_week, week_n)
  from {{ ref('kpi_retention_cohort') }}
  where orgs_retained > cohort_size or week_n < 0
),

routes_check as (
  select 'reconciliation_routes', source, format('%d vs %d', k.routes, f.routes)
  from (select source, sum(routes_published) as routes from {{ ref('kpi_product_weekly') }} group by source) as k
  full outer join (select source, count(*) as routes from {{ ref('fct_routes') }} group by source) as f using (source)
  where k.routes is distinct from f.routes
)

select * from weekly
union all select * from cohorts
union all select * from routes_check
