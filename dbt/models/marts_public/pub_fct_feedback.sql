{{ config(alias='fct_feedback') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('fct_feedback') }}
where source = 'simulated'
