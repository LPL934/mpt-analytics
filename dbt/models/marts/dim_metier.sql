-- Un métier, sa famille de coût et les hypothèses associées (bas / central / haut).
select
  metier,
  famille,
  panier_moyen_bas,
  panier_moyen,
  panier_moyen_haut,
  taux_perte_produit_bas,
  taux_perte_produit,
  taux_perte_produit_haut,
  taux_reprogrammation_bas,
  taux_reprogrammation,
  taux_reprogrammation_haut,
  hypotheses_version
from {{ ref('int_hypotheses') }}
