-- Une réponse au questionnaire, sans texte libre (seulement sa présence).
select
  f.feedback_id,
  f.org_key,
  date(f.created_at, 'Europe/Paris') as feedback_date,
  coalesce(f.metier, o.metier, 'non_renseigne') as metier,
  f.outil_precedent,
  f.frequence,
  f.rating_global,
  f.rating_optim,
  f.rating_ui,
  f.rating_geocoding,
  coalesce(f.comment_optim, f.comment_ui, f.manque) is not null as has_comment,
  f.panier_moyen_tranche,
  f.prix_max_mensuel,
  f.source,
  f.scenario_version
from {{ ref('stg_feedback') }} as f
left join {{ ref('stg_orgs') }} as o using (org_key)
