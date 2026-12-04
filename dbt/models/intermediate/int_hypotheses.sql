-- Hypothèses de coût sur une ligne par métier : paramètres globaux (coût horaire, coût au km,
-- minutes de gestion) et paramètres de la famille de coût du métier, chacun en bas / central / haut.
with global as (
  select
    max(if(parametre = 'cout_horaire_livreur', bas, null)) as cout_horaire_bas,
    max(if(parametre = 'cout_horaire_livreur', valeur, null)) as cout_horaire,
    max(if(parametre = 'cout_horaire_livreur', haut, null)) as cout_horaire_haut,
    max(if(parametre = 'cout_km', bas, null)) as cout_km_bas,
    max(if(parametre = 'cout_km', valeur, null)) as cout_km,
    max(if(parametre = 'cout_km', haut, null)) as cout_km_haut,
    max(if(parametre = 'minutes_gestion_echec', bas, null)) as minutes_gestion_bas,
    max(if(parametre = 'minutes_gestion_echec', valeur, null)) as minutes_gestion,
    max(if(parametre = 'minutes_gestion_echec', haut, null)) as minutes_gestion_haut,
    any_value(hypotheses_version) as hypotheses_version
  from {{ ref('hyp_global') }}
)

select
  m.metier,
  m.famille,
  f.panier_moyen_bas,
  f.panier_moyen,
  f.panier_moyen_haut,
  f.taux_perte_produit_bas,
  f.taux_perte_produit,
  f.taux_perte_produit_haut,
  f.taux_reprogrammation_bas,
  f.taux_reprogrammation,
  f.taux_reprogrammation_haut,
  g.* except (hypotheses_version),
  g.hypotheses_version
from {{ ref('hyp_metiers') }} as m
inner join {{ ref('hyp_familles') }} as f using (famille)
cross join global as g
