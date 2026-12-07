{{ config(alias='fct_product_events') }}
-- Version publique : données simulées uniquement (docs/PROJET.md, section 4.1).
select * from {{ ref('fct_product_events') }}
where source = 'simulated'
