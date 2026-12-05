{{ config(alias='kpi_retention_cohort') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_retention_cohort') }}
where source = 'simulated' and is_publishable
