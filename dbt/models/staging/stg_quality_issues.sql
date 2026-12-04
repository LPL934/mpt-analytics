-- Contrôle qualité : combien de lignes brutes la couche staging a écartées, et pourquoi.
-- Rien n'est supprimé en silence : ce modèle les compte, et un test avertit dès qu'un compteur est positif.
with status_raw as (
  {{ union_raw('stop_status_history') }}
),

status_duplicates as (
  select source, 'statut_en_double' as issue, count(*) - count(distinct format('%s|%s|%t', stop_key, status, changed_at)) as row_count
  from status_raw
  group by source
),

status_orphans as (
  select h.source, 'statut_arret_inconnu' as issue, count(distinct format('%s|%s|%t', h.stop_key, h.status, h.changed_at)) as row_count
  from status_raw as h
  left join {{ ref('stg_stop_facts') }} as s using (stop_key)
  where s.stop_key is null
  group by h.source
),

stops_raw as (
  {{ union_raw('stop_facts') }}
),

stop_orphans as (
  select s.source, 'arret_tournee_inconnue' as issue, count(distinct s.stop_key) as row_count
  from stops_raw as s
  left join {{ ref('stg_routes') }} as r using (route_key)
  where r.route_key is null
  group by s.source
),

unknown_orgs as (
  select source, 'espace_inconnu' as issue, countif(is_unknown_org) as row_count
  from {{ ref('stg_orgs') }}
  group by source
)

select source, issue, row_count from status_duplicates
union all
select source, issue, row_count from status_orphans
union all
select source, issue, row_count from stop_orphans
union all
select source, issue, row_count from unknown_orgs
