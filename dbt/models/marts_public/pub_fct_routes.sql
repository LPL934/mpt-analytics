{{ config(alias='fct_routes') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('fct_routes') }}
where source = 'simulated'
