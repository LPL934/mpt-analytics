-- Un espace entreprise. La table brute est un instantané quotidien : on garde la version la plus récente.
-- Une clé d'espace citée par un livreur, une tournée, un événement ou un retour, mais absente de
-- la table des espaces, devient un « espace inconnu » (is_unknown_org) : aucune ligne n'est perdue
-- et les relations restent vérifiables. stg_quality_issues les compte.
with raw as (
  {{ union_raw('orgs') }}
),

latest as (
  select * from raw
  qualify row_number() over (partition by org_key order by loaded_at desc) = 1
),

referenced as (
  {%- for table in ['drivers', 'routes', 'product_events', 'feedback'] %}
  select org_key, source, loaded_at from ({{ union_raw(table) }}) where org_key is not null
  {%- if not loop.last %}
  union all
  {%- endif %}
  {%- endfor %}
),

unknown as (
  select org_key, any_value(source) as source, max(loaded_at) as loaded_at
  from referenced
  where org_key not in (select org_key from latest)
  group by org_key
)

select
  org_key,
  metier,
  metier_autre,
  plan,
  working_days,
  created_at,
  date(created_at, 'Europe/Paris') as created_date,
  deleted_at,
  false as is_unknown_org,
  source,
  loaded_at,
  scenario_version
from latest

union all

select
  org_key,
  cast(null as string) as metier,
  cast(null as string) as metier_autre,
  cast(null as string) as plan,
  cast(null as string) as working_days,
  cast(null as timestamp) as created_at,
  cast(null as date) as created_date,
  cast(null as timestamp) as deleted_at,
  true as is_unknown_org,
  source,
  loaded_at,
  cast(null as string) as scenario_version
from unknown
