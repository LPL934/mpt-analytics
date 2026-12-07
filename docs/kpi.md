# Dictionnaire des KPI

> Jalon 0, version 2 (3 décembre 2026) : recentrée sur la problématique business du projet. Chaque KPI est défini une seule fois ici. Les mesures DAX de Power BI et les modèles dbt portent le même nom (colonne « Nom technique »). Toute modification passe par ce fichier, puis par le journal des décisions de `docs/PROJET.md`. Version 2.1 (5 décembre 2026, jalon 5) : précisions sur `orgs_active`, `activation_rate_7d`, `unplanned_rate`, ajout de `portal_org_rate`. Mesures DAX : `powerbi/mesures.dax`.

## Problématique

**Les livraisons ratées coûtent cher aux artisans. Ma Petite Tournée peut-elle les réduire, et en faire une offre payante ?**

Trois questions, dans l'ordre :

1. **Chiffrer** : combien coûtent les livraisons ratées, à qui, et où se concentrent-elles (métier, créneau, jour) ?
2. **Réduire** : peut-on prédire les arrêts à risque et éviter une partie des échecs avec une alerte avant la tournée ? Pour quel gain net ?
3. **Monétiser** : quels segments gagnent le plus, combien sont-ils prêts à payer, et une offre « Pro » est-elle rentable ?

**Indicateur de référence** (north star) : **euros de livraisons ratées évités par mois**, pour les espaces qui utiliseraient l'offre. Il relie les trois volets : le volet 1 donne la base, le volet 2 la part évitable, le volet 3 la part que l'éditeur peut facturer.

## Conventions

- **Fuseau** : heure de Paris. Le jour d'une tournée est `route_date`.
- **Source** : chaque KPI se calcule sur une seule source (`real` ou `simulated`), affichée.
- **Arrêt statué** : arrêt d'une tournée publiée avec au moins un statut autre que `pending`. Seuls les arrêts statués entrent dans les taux.
- **Premier passage** : premier statut non `pending` d'un arrêt (`stop_status_history`, après jalon 2).
- **Échec** : premier passage `absent` ou `deferred`.
- **Hypothèses économiques** : lues dans `hypotheses/couts.yaml`, jamais écrites en dur. Chaque métier du produit est rattaché à une famille de coût ; un espace sans métier relève de la famille `inconnu` (temps et km seulement). Tout montant en euros est affiché avec sa fourchette basse et haute : le scénario bas prend toutes les valeurs qui baissent le coût, le haut toutes celles qui l'augmentent.
- **Seuil de diffusion** : un groupe de moins de 5 espaces n'est jamais affiché (RGPD).

## Volet 1 : chiffrer le coût des livraisons ratées

### Formules

Le coût d'un passage est ce que coûte un arrêt de la tournée, en temps et en kilomètres :

```latex
\text{coût\_passage} = \frac{\text{minutes par arrêt}}{60} \times \text{coût horaire} + \text{km par arrêt} \times \text{coût au km}
```

Un échec coûte un passage perdu, du temps de gestion et une part du produit :

```latex
\text{coût\_échec} = \text{coût\_passage} + \frac{\text{minutes de gestion}}{60} \times \text{coût horaire} + \text{panier moyen} \times \text{taux de perte produit}
```

Les minutes et km par arrêt viennent de la tournée elle-même (`duration_min / stops_count`, `distance_km / stops_count`). Le panier, le taux de perte, le coût horaire et le coût au km viennent des hypothèses.

### KPI

| KPI | Nom technique | Définition | Disponible |
| --- | --- | --- | --- |
| Taux d'échec | `failure_rate` | arrêts en échec au premier passage / arrêts statués | après jalon 2 |
| Taux d'absence | `absence_rate` | arrêts `absent` au premier passage / arrêts statués | après jalon 2 |
| Taux d'absence par créneau | `absence_rate_by_slot` | taux d'absence par tranche de 30 min de l'arrivée prévue × jour de semaine | après jalon 2 |
| Coût unitaire d'un échec | `failure_unit_cost_eur` | `coût_échec` moyen, par métier | après jalon 2 |
| Coût des échecs | `failure_cost_eur` | somme des `coût_échec` sur la période | après jalon 2 |
| Coût des échecs par espace et par mois | `failure_cost_per_org_month_eur` | `failure_cost_eur` / espaces actifs / mois | après jalon 2 |
| Chiffre d'affaires à risque | `revenue_at_risk_eur` | échecs × panier moyen × (1 − taux de reprogrammation) : commandes annulées | après jalon 2 |
| Concentration des échecs | `failure_cost_top20_slots_share` | part du coût des échecs portée par les 20 % de créneaux (métier × tranche × jour) les plus coûteux | après jalon 2 |
| Échecs liés au planning | `planned_late_failure_share` | part des échecs sur des arrêts dont l'arrivée prévue dépasse le créneau | après jalon 2 |

Le dernier KPI est le pont vers le volet 2 : une partie des échecs vient du planning lui-même, donc elle est évitable par le produit.

## Volet 2 : réduire les échecs avec l'IA

| KPI | Nom technique | Définition | Disponible |
| --- | --- | --- | --- |
| Pouvoir discriminant du modèle | `risk_model_auc` | AUC du modèle de risque d'absence sur les semaines de test (découpage temporel) | jalon 6 |
| Calibration | `risk_model_brier` | score de Brier sur les semaines de test | jalon 6 |
| Échecs captés par l'alerte | `alert_capture_rate` | échecs parmi les k % d'arrêts au risque le plus élevé / échecs totaux (courbe pour k = 5 à 50 %) | jalon 6 |
| Précision de l'alerte | `alert_precision` | échecs parmi les arrêts alertés / arrêts alertés | jalon 6 |
| Échecs évités estimés | `failures_avoided_est` | échecs captés × réduction relative d'une alerte (hypothèse) | jalon 7 |
| Gain net estimé | `net_saving_est_eur` | échecs évités × coût unitaire − arrêts alertés × coût d'une alerte | jalon 7 |
| Gain mesuré (test A/B) | `ab_absence_rate_delta` | taux d'absence du groupe alerté − taux du groupe témoin, avec intervalle de confiance | jalon 7 (simulé), puis réel si l'alerte est construite dans le produit |

Le seuil k optimal est celui qui maximise `net_saving_est_eur` : on le présente comme une courbe, pas comme un chiffre unique.

## Volet 3 : monétiser avec une offre « Pro »

| KPI | Nom technique | Définition | Disponible |
| --- | --- | --- | --- |
| Taille des segments | `segment_active_orgs` | espaces actifs par métier et par taille (livreurs) | oui |
| Valeur par segment | `segment_saving_per_org_month_eur` | gain net estimé par espace et par mois, par segment | jalon 8 |
| Disposition à payer | `wtp_median_eur` | médiane du prix mensuel maximal déclaré, par segment (questionnaire) | après jalon 2 |
| Acceptation d'un prix | `wtp_acceptance_rate` | part des répondants dont le prix maximal ≥ prix testé (courbe de demande) | après jalon 2 |
| Ratio valeur / prix | `value_to_price_ratio` | gain net par espace et par mois / prix de l'offre ; on vise au moins 3 (repère courant en tarification, à discuter, pas une norme) | jalon 8 |
| Revenu mensuel potentiel | `pro_mrr_potential_eur` | espaces actifs du segment × acceptation au prix choisi × prix | jalon 8 |
| Point mort | `pro_breakeven_orgs` | nombre d'abonnés qui couvrent les coûts de l'offre (SMS, API LLM, hébergement) | jalon 8 |

Ce volet produit un **business case** : segments cibles, prix recommandé, revenu potentiel en fourchette, et les risques (taille d'échantillon, hypothèses non vérifiées).

## Contexte : santé du produit

Ces KPI ne répondent pas directement à la problématique. Ils servent de contexte (une page du dashboard) et de contrôle : un business case n'a de sens que si les espaces utilisent réellement l'outil.

| KPI | Nom technique | Définition | Disponible |
| --- | --- | --- | --- |
| Taux de suivi | `status_coverage_rate` | arrêts statués / arrêts publiés. Conditionne la fiabilité de tout le volet 1 | partiel |
| Taux de livraison final | `delivery_final_rate` | arrêts dont le dernier statut est `delivered` / arrêts statués | oui |
| Km par arrêt | `km_per_stop` | somme des km / somme des arrêts | oui |
| Minutes par arrêt | `minutes_per_stop` | somme des minutes / somme des arrêts | oui |
| Taux d'arrêts non planifiables | `unplanned_rate` | arrêts non planifiés / arrêts soumis au moteur, hors résultats servis par le cache | oui (depuis le 16/11/2026) |
| Taux d'activation à 7 jours | `activation_rate_7d` | espaces ayant publié dans les 7 jours suivant leur création / espaces créés depuis au moins 7 jours | oui |
| Espaces actifs | `orgs_active` | espaces ayant publié sur au moins 3 jours distincts d'une semaine calendaire (lundi-dimanche). `get_org_kpis()` applique la même règle aux 7 derniers jours glissants : les chiffres peuvent différer légèrement | oui |
| Rétention hebdomadaire par cohorte | `retention_week_n` | part d'une cohorte de création ayant publié en semaine N | oui |
| Adoption des fonctions équipe | `team_adoption_rate` | espaces actifs utilisant au moins une fonction équipe / espaces actifs | oui |
| Taux d'ouverture du portail livreur | `portal_open_rate` | tournées dont le lien a été ouvert / tournées publiées | non : `portal_opened` ne porte pas la tournée |
| Espaces dont le portail est ouvert | `portal_org_rate` | espaces ayant publié dont un livreur a ouvert le portail dans la semaine / espaces ayant publié. Approximation de `portal_open_rate` | oui (jalon 5) |
| Satisfaction | `satisfaction_avg` | moyenne de `rating_global` | oui |
| Thèmes des retours | `feedback_topic_share` | part des retours par thème (classification LLM) ; le thème « créneaux » alimente le volet 1 | jalon 9 |
