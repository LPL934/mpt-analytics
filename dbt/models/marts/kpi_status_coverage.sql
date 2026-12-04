{{ config(materialized='view') }}
-- Contexte : taux de suivi (arrêts statués / arrêts publiés) par mois, source et métier.
-- Il conditionne la fiabilité de tout le volet 1 : un taux faible veut dire que les échecs sont sous-observés.
select
  month_start,
  source,
  metier,
  stops_published,
  stops_statued,
  status_coverage_rate,
  org_count,
  is_publishable
from {{ ref('kpi_failure_cost_monthly') }}
