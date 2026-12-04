{{ config(alias='kpi_status_coverage') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_status_coverage') }}
where source = 'simulated' and is_publishable
