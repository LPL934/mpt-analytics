-- Un espace entreprise. La table brute est un instantané quotidien : on garde la version la plus récente.
with raw as (
  {{ union_raw('orgs') }}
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
  source,
  loaded_at,
  scenario_version
from raw
qualify row_number() over (partition by org_key order by loaded_at desc) = 1
