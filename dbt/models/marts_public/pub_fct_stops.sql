{{ config(alias='fct_stops') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('fct_stops') }}
where source = 'simulated'
