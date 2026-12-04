{{ config(alias='kpi_failure_cost_monthly') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_failure_cost_monthly') }}
where source = 'simulated' and is_publishable
