# Exploration des données simulées

> Généré par `analyses/01_exploration_simulee.py` sur les données simulées (scénario 1.1.0, du 2026-01-17 au 2026-12-02). **Toutes les valeurs de ce fichier sont simulées.**

## Volumes
|                       |   lignes |
|:----------------------|---------:|
| espaces               |      140 |
| tournées              |     5568 |
| arrêts                |   134056 |
| changements de statut |    64930 |
| événements            |    14457 |
| retours               |       76 |

## Anomalies injectées
Doublons de statut : 80. Statuts orphelins (tournée inconnue) : 24. Les tests dbt du jalon 3 devront les détecter.

## Taux global
63,010 arrêts statués, taux d'absence au premier passage : 8.1%. Taux de suivi : 47% des arrêts publiés ont un statut.

## Absence par heure d'arrivée prévue
Attendu : pic entre 11 h 30 et 14 h (effet +0,9 en logit), creux avant 8 h et après 17 h 30.
|   hour |   arrets | taux   |
|-------:|---------:|:-------|
|      5 |      453 | 6.4%   |
|      6 |     5424 | 5.1%   |
|      7 |     7586 | 4.2%   |
|      8 |    10065 | 5.6%   |
|      9 |    10510 | 6.3%   |
|     10 |    10088 | 7.0%   |
|     11 |     7884 | 11.3%  |
|     12 |     5109 | 17.0%  |
|     13 |     3132 | 17.4%  |
|     14 |     1567 | 9.8%   |
|     15 |      678 | 8.3%   |
|     16 |      318 | 14.8%  |

## Absence selon le créneau
Attendu : hors créneau nettement au-dessus (+1,1), sans créneau un peu au-dessus (+0,25).
| créneau                     |   arrets | taux   |
|:----------------------------|---------:|:-------|
| arrivée prévue hors créneau |     4502 | 14.5%  |
| avec créneau                |    19774 | 5.8%   |
| sans créneau                |    38734 | 8.6%   |

## Absence par métier
Attendu : soins à domicile le plus bas (-1,2), fleuristes le plus haut (+0,35).
| metier         |   arrets | taux   |
|:---------------|---------:|:-------|
| sante_domicile |    10417 | 2.3%   |
| boulangerie    |    31071 | 7.9%   |
| traiteur       |     7985 | 8.2%   |
| pharmacie      |     1017 | 9.0%   |
| coursier       |     6541 | 13.2%  |
| fleuriste      |     5979 | 14.1%  |

## Saint-Valentin chez les fleuristes
Arrêts moyens par tournée du 12 au 14 février : 24.0 (3 tournées), contre 15.3 hors février et mai (facteur injecté : 2,5). Peu de fleuristes sont actifs en début d'année simulée : l'effet se lira mieux sur deux saisons.

## Km et minutes par arrêt (ratio des sommes)
| metier         |   tournees |   km_par_arret |   min_par_arret |
|:---------------|-----------:|---------------:|----------------:|
| boulangerie    |       1698 |           1.71 |             9.3 |
| coursier       |        928 |           2.11 |            10.3 |
| fleuriste      |        596 |           3.79 |            15.3 |
| pharmacie      |        168 |           2.85 |            11.7 |
| sante_domicile |       1402 |           3.45 |            14.4 |
| traiteur       |        776 |           4.75 |            16.8 |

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

## Coût des échecs par métier (simulé, hypothèses centrales)
Sur 12 mois simulés. Coût unitaire en euros par échec, coût par espace et par mois en euros. Les métiers à panier élevé et périssable (traiteur, fleuriste) dominent : ce sont les cibles naturelles de l'offre Pro.
| metier         |   echecs |   cout_unitaire |   cout_total |   cout_par_espace_mois |
|:---------------|---------:|----------------:|-------------:|-----------------------:|
| traiteur       |      800 |            68.3 |      54655   |                 1138.6 |
| fleuriste      |      962 |            29.2 |      28045.3 |                  584.3 |
| boulangerie    |     3084 |            19.5 |      60159.9 |                  417.8 |
| coursier       |      997 |             5.1 |       5044.6 |                  140.1 |
| sante_domicile |      427 |             6.7 |       2875.7 |                   39.9 |
| pharmacie      |      111 |             6   |        660.7 |                   18.4 |

## Disposition à payer déclarée (simulé)
Prix mensuel maximal accepté pour une offre d'alertes. Échantillon petit : à lire comme un ordre de grandeur.
| metier         |   reponses |   mediane |
|:---------------|-----------:|----------:|
| boulangerie    |         15 |       5   |
| coursier       |         10 |      17.5 |
| fleuriste      |          4 |      15   |
| pharmacie      |          3 |       0   |
| sante_domicile |          5 |      10   |
| traiteur       |          8 |      17.5 |
