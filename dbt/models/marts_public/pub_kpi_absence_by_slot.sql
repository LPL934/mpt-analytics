{{ config(alias='kpi_absence_by_slot') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_absence_by_slot') }}
where source = 'simulated' and is_publishable
