{{ config(alias='dim_date') }}
-- Version publique : table de référence, sans donnée d'espace.
select * from {{ ref('dim_date') }}
