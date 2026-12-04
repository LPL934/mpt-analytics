{{ config(alias='dim_driver') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('dim_driver') }}
where source = 'simulated'
