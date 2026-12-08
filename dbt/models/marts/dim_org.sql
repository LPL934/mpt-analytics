-- Un espace entreprise : métier, famille de coût, cohorte et taille. Sans texte libre.
with drivers as (
  select org_key, countif(is_active) as active_drivers
  from {{ ref('stg_drivers') }}
  group by org_key
),

routes as (
  select
    org_key,
    min(route_date) as first_route_date,
    max(route_date) as last_route_date,
    min(date(published_at, 'Europe/Paris')) as first_published_date,
    count(*) as routes_count
  from {{ ref('stg_routes') }}
  group by org_key
),

data_end as (
  select source, max(route_date) as last_data_date
  from {{ ref('stg_routes') }}
  group by source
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
  r.first_published_date,
  -- Activation (docs/kpi.md, activation_rate_7d) : première publication dans les 7 jours suivant la création.
  -- La fenêtre n'est complète que si la création date d'au moins 7 jours avant la fin des données.
  -- Un espace inconnu a des tournées mais pas de date de création : il n'est jamais compté comme activé.
  coalesce(r.first_published_date <= date_add(o.created_date, interval 7 day), false) as is_activated_7d,
  o.created_date <= date_sub(de.last_data_date, interval 7 day) as is_activation_window_complete,
  o.deleted_at is not null as is_deleted,
  o.is_unknown_org,
  o.source,
  o.scenario_version
from {{ ref('stg_orgs') }} as o
left join {{ ref('hyp_metiers') }} as m on m.metier = coalesce(o.metier, 'non_renseigne')
left join drivers as d using (org_key)
left join routes as r using (org_key)
left join data_end as de on de.source = o.source
