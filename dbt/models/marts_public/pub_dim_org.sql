{{ config(alias='dim_org') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('dim_org') }}
where source = 'simulated'
