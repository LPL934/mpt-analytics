{{ config(alias='kpi_product_weekly') }}
-- Version publique : données simulées uniquement, et seulement les groupes d'au moins 5 espaces.
select * from {{ ref('kpi_product_weekly') }}
where source = 'simulated' and is_publishable
