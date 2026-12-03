# Exploration des données simulées

> Généré par `analyses/01_exploration_simulee.py` sur les données simulées (scénario 1.0.0, du 2026-01-17 au 2026-12-02). **Toutes les valeurs de ce fichier sont simulées.**

## Volumes
|                       |   lignes |
|:----------------------|---------:|
| espaces               |      140 |
| tournées              |     5599 |
| arrêts                |   134478 |
| changements de statut |    65868 |
| événements            |    14563 |
| retours               |       78 |

## Anomalies injectées
Doublons de statut : 72. Statuts orphelins (tournée inconnue) : 30. Les tests dbt du jalon 3 devront les détecter.

## Taux global
63,717 arrêts statués, taux d'absence au premier passage : 9.0%. Taux de suivi : 47% des arrêts publiés ont un statut.

## Absence par heure d'arrivée prévue
Attendu : pic entre 11 h 30 et 14 h (effet +0,9 en logit), creux avant 8 h et après 17 h 30.
|   hour |   arrets | taux   |
|-------:|---------:|:-------|
|      5 |      485 | 7.4%   |
|      6 |     5464 | 4.7%   |
|      7 |     7645 | 4.7%   |
|      8 |    10072 | 5.9%   |
|      9 |    10493 | 6.6%   |
|     10 |    10299 | 7.8%   |
|     11 |     7939 | 12.7%  |
|     12 |     5219 | 19.8%  |
|     13 |     3247 | 19.6%  |
|     14 |     1613 | 10.9%  |
|     15 |      684 | 8.6%   |
|     16 |      337 | 13.4%  |

## Absence selon le créneau
Attendu : hors créneau nettement au-dessus (+1,1), sans créneau un peu au-dessus (+0,25).
| créneau                     |   arrets | taux   |
|:----------------------------|---------:|:-------|
| arrivée prévue hors créneau |     4652 | 17.0%  |
| avec créneau                |    19894 | 6.9%   |
| sans créneau                |    39171 | 9.1%   |

## Absence par métier
Attendu : soins à domicile le plus bas (-1,2), fleuristes le plus haut (+0,35).
| metier         |   arrets | taux   |
|:---------------|---------:|:-------|
| sante_domicile |    10456 | 2.5%   |
| boulangerie    |    31387 | 8.0%   |
| pharmacie      |      988 | 9.0%   |
| coursier       |     6861 | 13.3%  |
| traiteur       |     8157 | 13.7%  |
| fleuriste      |     5868 | 14.1%  |

## Saint-Valentin chez les fleuristes
Arrêts moyens par tournée du 12 au 14 février : 18.3 (3 tournées), contre 15.1 hors février et mai (facteur injecté : 2,5). Peu de fleuristes sont actifs en début d'année simulée : l'effet se lira mieux sur deux saisons.

## Km et minutes par arrêt (ratio des sommes)
| metier         |   tournees |   km_par_arret |   min_par_arret |
|:---------------|-----------:|---------------:|----------------:|
| boulangerie    |       1691 |           1.72 |             9.3 |
| coursier       |        944 |           2.1  |            10.3 |
| fleuriste      |        601 |           3.76 |            15.2 |
| pharmacie      |        173 |           2.82 |            11.7 |
| sante_domicile |       1415 |           3.47 |            14.5 |
| traiteur       |        775 |           4.74 |            16.8 |

## Espaces ayant publié, par semaine (8 dernières)
| route_date            |   espaces |
|:----------------------|----------:|
| 2026-10-12/2026-10-18 |        17 |
| 2026-10-19/2026-10-25 |        18 |
| 2026-10-26/2026-11-01 |        19 |
| 2026-11-02/2026-11-08 |        17 |
| 2026-11-09/2026-11-15 |        17 |
| 2026-11-16/2026-11-22 |        18 |
| 2026-11-23/2026-11-29 |        20 |
| 2026-11-30/2026-12-06 |        15 |
