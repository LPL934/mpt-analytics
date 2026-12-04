-- Une réponse au questionnaire de satisfaction. Les textes libres arrivent déjà filtrés du produit ;
-- ils restent dans staging et ne descendent jamais dans les marts.
with raw as (
  {{ union_raw('feedback') }}
)

select
  feedback_id,
  org_key,
  metier,
  outil_precedent,
  frequence,
  rating_global,
  rating_optim,
  rating_ui,
  rating_geocoding,
  comment_optim,
  comment_ui,
  manque,
  panier_moyen_tranche,
  prix_max_mensuel,
  created_at,
  source,
  loaded_at,
  scenario_version
from raw
qualify row_number() over (partition by feedback_id order by loaded_at desc) = 1
