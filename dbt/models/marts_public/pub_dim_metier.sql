{{ config(alias='dim_metier') }}
-- Version publique : table de référence, sans donnée d'espace.
select * from {{ ref('dim_metier') }}
