-- Un espace entreprise : métier, famille de coût, cohorte et taille. Sans texte libre.
with drivers as (
  select org_key, countif(is_active) as active_drivers
  from {{ ref('stg_drivers') }}
  group by org_key
),

routes as (
  select org_key, min(route_date) as first_route_date, max(route_date) as last_route_date, count(*) as routes_count
  from {{ ref('stg_routes') }}
  group by org_key
)

select
  o.org_key,
  coalesce(o.metier, 'non_renseigne') as metier,
  coalesce(m.famille, 'inconnu') as famille,
  o.plan,
  o.working_days,
  o.created_date,
  date_trunc(o.created_date, isoweek) as cohort_week,
  coalesce(d.active_drivers, 0) as active_drivers,
  case
    when coalesce(d.active_drivers, 0) <= 1 then '1 livreur'
    when d.active_drivers <= 3 then '2 à 3 livreurs'
    else '4 livreurs et plus'
  end as size_class,
  r.first_route_date,
  r.last_route_date,
  coalesce(r.routes_count, 0) as routes_count,
  o.deleted_at is not null as is_deleted,
  o.is_unknown_org,
  o.source,
  o.scenario_version
from {{ ref('stg_orgs') }} as o
left join {{ ref('hyp_metiers') }} as m on m.metier = coalesce(o.metier, 'non_renseigne')
left join drivers as d using (org_key)
left join routes as r using (org_key)
