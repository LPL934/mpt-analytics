# Dictionnaire des KPI

> Jalon 0. Chaque KPI est défini une seule fois ici. Les mesures DAX de Power BI et les modèles dbt portent le même nom (colonne « Nom technique »). Toute modification passe par ce fichier, puis par le journal des décisions de `docs/PROJET.md`.

## Conventions

- **Fuseau** : toutes les dates et heures sont en heure de Paris (`Europe/Paris`). Un jour de tournée est la colonne `route_date`, pas la date de publication.
- **Source** : chaque KPI se calcule par défaut sur une seule source (`real` ou `simulated`), jamais sur les deux mélangées sans que ce soit affiché.
- **Espace** : un espace entreprise (`org_key`). Les utilisateurs sans compte n'ont pas d'espace : ils n'apparaissent que dans les KPI issus de `route_optimized`.
- **Arrêt statué** : arrêt d'une tournée publiée dont le livreur a saisi au moins un statut autre que `pending`. Les arrêts jamais statués sont exclus des taux de livraison (on ne sait pas ce qui s'est passé), mais comptés à part dans le KPI « Taux de suivi ».
- **Premier passage** : le premier statut non `pending` d'un arrêt, d'après `stop_status_history`. Avant le jalon 2, seul le dernier statut est connu ; les KPI concernés sont marqués « après jalon 2 ».
- **Seuil de diffusion** : un KPI ventilé n'est affiché que si le groupe compte au moins 5 espaces (règle RGPD, voir `docs/rgpd.md`).

## 1. Opérations

| KPI | Nom technique | Définition | Grain de calcul | Source | Disponible |
| --- | --- | --- | --- | --- | --- |
| Taux de livraison réussie | `delivery_success_rate` | arrêts dont le premier passage est `delivered` / arrêts statués | arrêt | `stop_facts` + `stop_status_history` | après jalon 2 |
| Taux de livraison final | `delivery_final_rate` | arrêts dont le dernier statut est `delivered` / arrêts statués | arrêt | `stop_status` | oui |
| Taux d'absence | `absence_rate` | arrêts dont le premier passage est `absent` / arrêts statués | arrêt | idem | après jalon 2 |
| Taux d'absence par créneau | `absence_rate_by_slot` | taux d'absence ventilé par tranche de 30 min de l'heure d'arrivée prévue et par jour de semaine | arrêt | `stop_facts` | après jalon 2 |
| Taux de report | `deferral_rate` | arrêts dont le premier passage est `deferred` / arrêts statués | arrêt | idem | après jalon 2 |
| Taux de re-livraison réussie | `redelivery_success_rate` | arrêts `absent` ou `deferred` au premier passage puis `delivered` / arrêts `absent` ou `deferred` au premier passage | arrêt | `stop_status_history` | après jalon 2 |
| Taux de suivi | `status_coverage_rate` | arrêts statués / arrêts publiés | arrêt | `stop_facts` + `stop_status` | partiel (arrêts publiés via `stops_count`) |
| Arrivées prévues hors créneau | `planned_late_rate` | arrêts avec créneau dont l'arrivée prévue est après la fin du créneau / arrêts avec créneau | arrêt | `stop_facts` | après jalon 2 |

## 2. Efficacité

| KPI | Nom technique | Définition | Grain | Source | Disponible |
| --- | --- | --- | --- | --- | --- |
| Km par arrêt | `km_per_stop` | somme des km / somme des arrêts (ratio des sommes, pas moyenne des ratios) | tournée | `published_routes` | oui |
| Minutes par arrêt | `minutes_per_stop` | somme des minutes de tournée / somme des arrêts | tournée | `published_routes` | oui |
| Arrêts par tournée | `stops_per_route` | moyenne et médiane du nombre d'arrêts par tournée publiée | tournée | `published_routes` | oui |
| Taux d'arrêts non planifiables | `unplanned_rate` | somme des arrêts non planifiés / somme des arrêts soumis au moteur | calcul | `route_optimized` | oui (depuis le 16/11/2026) |
| Temps de calcul médian | `compute_ms_p50` | médiane de `compute_ms` par version du moteur | calcul | `route_optimized` | oui |
| Taux de retouche manuelle | `manual_edit_rate` | calculs suivis d'au moins un `route_manually_edited` le même jour pour le même espace / calculs | calcul | `product_events` | oui (comptes seulement) |

## 3. Croissance

| KPI | Nom technique | Définition | Grain | Source | Disponible |
| --- | --- | --- | --- | --- | --- |
| Nouveaux espaces | `orgs_created` | espaces créés sur la période | espace | `organizations` | oui |
| Taux d'activation à 7 jours | `activation_rate_7d` | espaces ayant publié au moins une tournée dans les 7 jours suivant leur création / espaces créés (cohorte complète seulement : créés il y a plus de 7 jours) | espace | `organizations` + `published_routes` | oui |
| Délai d'activation | `time_to_first_publish_days` | médiane du nombre de jours entre création et première publication, espaces activés | espace | idem | oui |
| Espace actif (semaine) | `org_active_week` | espace ayant publié des tournées sur au moins 3 jours distincts dans une semaine ISO. Même règle que `get_org_kpis()` du produit | espace × semaine | `published_routes` | oui |
| Espaces actifs | `orgs_active` | nombre d'espaces actifs sur la semaine | semaine | idem | oui |
| Rétention hebdomadaire par cohorte | `retention_week_n` | part des espaces d'une cohorte (semaine de création) ayant publié au moins une tournée en semaine N après création | cohorte × N | idem | oui |
| Rétention des utilisateurs sans compte | `anon_retention_week_n` | même définition sur l'identifiant d'appareil anonyme, utilisateurs ayant consenti seulement | appareil | `route_optimized` | après jalon 2 |
| Entonnoir d'activation | `activation_funnel` | espaces créés → au moins un calcul → au moins une publication → au moins un lien livreur ouvert → actif une semaine | espace | `organizations`, `product_events`, `published_routes` | oui |

## 4. Produit

| KPI | Nom technique | Définition | Grain | Source | Disponible |
| --- | --- | --- | --- | --- | --- |
| Adoption des fonctions équipe | `team_adoption_rate` | espaces actifs ayant au moins un `team_feature_used` ou au moins un membre non administrateur / espaces actifs | espace × semaine | `product_events`, `org_member_roles` | oui |
| Taux d'ouverture du portail livreur | `portal_open_rate` | tournées publiées dont le lien a été ouvert au moins une fois le jour de la tournée / tournées publiées | tournée | `product_events` (`portal_opened`) | partiel : l'événement ne porte pas la tournée |
| Livreurs joignables | `drivers_reachable_rate` | livreurs actifs avec e-mail ou téléphone / livreurs actifs | livreur | `drivers` (indicateurs booléens seulement) | oui |
| Satisfaction moyenne | `satisfaction_avg` | moyenne de `rating_global` (1 à 5) | réponse | `feedback` | oui |
| Part de satisfaits | `satisfaction_top2` | réponses avec `rating_global` ≥ 4 / réponses | réponse | `feedback` | oui |
| Thèmes des retours | `feedback_topic_share` | part des retours mentionnant chaque thème de la taxonomie (classification LLM) | réponse × thème | `fct_feedback` | après jalon 6 |

## 5. Questions métier auxquelles ces KPI répondent

1. Les livraisons échouent-elles plus à certaines heures ou certains jours, et les créneaux trop serrés y sont-ils pour quelque chose ?
2. Le moteur produit-il des tournées efficaces, et les utilisateurs les retouchent-ils ?
3. Les nouveaux espaces trouvent-ils la valeur vite (activation) et restent-ils (rétention) ?
4. Les fonctions équipe, futures fonctions payantes, sont-elles adoptées, et les espaces qui les utilisent restent-ils davantage ?
5. Qu'est-ce qui revient le plus dans les retours des utilisateurs, par métier ?
