{{ config(alias='dim_slot') }}
-- Version publique : table de référence, sans donnée d'espace.
select * from {{ ref('dim_slot') }}
