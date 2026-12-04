{{ config(alias='kpi_failure_concentration') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_failure_concentration') }}
where source = 'simulated' and is_publishable
