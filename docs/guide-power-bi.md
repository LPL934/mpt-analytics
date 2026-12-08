# Guide pas à pas : construire le dashboard dans Power BI Desktop

> Jalon 5. Pour Lucas, sur le poste Windows. Durée : 4 à 6 heures en plusieurs séances. Plan : [plan-jalon-5.md](plan-jalon-5.md) ; ce que montre chaque page et pourquoi : [dashboard.md](dashboard.md). Les fichiers à copier-coller sont dans [`powerbi/`](../powerbi/).

Tu construis **un seul modèle**, enregistré deux fois :

| Fichier | Lit | Où il vit |
| --- | --- | --- |
| `mpt-demo` (démo publique) | `marts_public` : simulé seulement, groupes d'au moins 5 espaces | dans le dépôt, `powerbi/mpt-demo/`, au format projet (PBIP) |
| `mpt-prive` (usage interne) | `marts` : réel et simulé | sur ton poste, **hors du dossier du dépôt**, jamais publié |

Un paramètre `Dataset` fait basculer l'un vers l'autre. À chaque étape, un encadré **Pourquoi** explique le concept : c'est ce qu'on te demandera en entretien.

---

## Étape 0. Préparer Power BI Desktop (15 min)

1. Installer **Power BI Desktop** depuis le Microsoft Store (gratuit). Pas besoin de te connecter à un compte Microsoft pour ce guide.
2. **Fichier → Options et paramètres → Options**, puis :
   - **Global → Fonctionnalités en préversion** : si elles apparaissent, cocher « Enregistrement de projet Power BI (.pbip) », « Stocker le modèle sémantique au format TMDL » et « Stocker les rapports au format PBIR ». Redémarrer Power BI si demandé. (Si ces options n'y sont plus, c'est qu'elles sont devenues standard.)
   - **Fichier actif → Données chargées** : **décocher** « Détecter automatiquement les nouvelles relations » et « Date/heure automatique ».
   - **Global → Paramètres régionaux** : laisser « Français (France) ».

> **Pourquoi** décocher la détection automatique ? Power BI relierait `fct_stops` à `fct_routes` par `route_key`. Avec deux chemins de filtre possibles entre une dimension et une table de faits, les chiffres deviennent ambigus. On crée les relations nous-mêmes, une par une : c'est le **modèle en étoile**. Et « Date/heure automatique » crée une table de dates cachée par colonne de date : inutile, on a déjà `dim_date`.

## Étape 1. Créer le fichier et l'enregistrer au format projet (10 min)

1. Récupérer le dépôt sur le poste, avec **GitHub Desktop** (le plus simple) : File → Clone repository → `LPL934/mpt-analytics`. Créer une branche `jalon-5-dashboard` (Branch → New branch).
2. Dans Power BI : **Fichier → Enregistrer sous**, type **Fichiers de projet Power BI (*.pbip)**, dans le dossier `powerbi\mpt-demo\` du dépôt, nom `mpt-demo`.

Power BI crée `mpt-demo.pbip`, un dossier `mpt-demo.SemanticModel` (le modèle : tables, relations, mesures) et un dossier `mpt-demo.Report` (les pages et visuels), tous en fichiers texte.

> **Pourquoi** le format projet ? Un `.pbix` est un fichier binaire : GitHub ne peut pas montrer ce qui a changé. Le PBIP écrit le modèle en **TMDL** (Tabular Model Definition Language), un texte lisible : chaque mesure ajoutée apparaît dans le diff de la PR, comme du code. Le cache de données (`cache.abf`) n'est jamais versionné : le `.gitignore` l'exclut.

## Étape 2. Les paramètres et la connexion à BigQuery (20 min)

1. **Accueil → Transformer les données** : l'éditeur Power Query s'ouvre.
2. **Gérer les paramètres → Nouveau paramètre**, deux fois :

   | Nom | Type | Valeurs suggérées | Valeur actuelle |
   | --- | --- | --- | --- |
   | `ProjetGCP` | Texte | N'importe quelle valeur | l'identifiant de ton projet Google Cloud (le même que `GCP_PROJECT_ID`) |
   | `Dataset` | Texte | Liste de valeurs : `marts_public`, `marts`, `dev_marts_public` | `marts_public` |

   Les tables de la page 4 (`kpi_product_weekly`, `kpi_retention_cohort`) n'arrivent dans `marts_public` qu'après la fusion de la PR du jalon 5 et le passage suivant du pipeline (la nuit, ou **Actions → Pipeline quotidien → Run workflow**). Pour commencer avant, mets `Dataset` = `dev_marts_public` : c'est la même chose, construite sur le simulé par la cible de développement. Remets `marts_public` avant d'enregistrer la démo dans le dépôt (étape 8).

3. **Nouvelle source → Requête vide**, puis **Éditeur avancé**. Coller la fonction `LireTable` de [`powerbi/requetes.pq`](../powerbi/requetes.pq) (section 2), valider, renommer la requête `LireTable`.
4. La première exécution demande une connexion : **Modifier les informations d'identification → Compte d'organisation → Se connecter**, avec **ton compte Google** (celui qui est propriétaire du projet Google Cloud). La région `europe-west9` est trouvée seule.
5. Créer une requête par table : **Nouvelle source → Requête vide**, coller `= LireTable("fct_stops")` dans la barre de formule, renommer la requête `fct_stops`. Recommencer pour : `dim_date`, `dim_slot`, `dim_metier`, `dim_org`, `dim_driver`, `fct_stops`, `fct_routes`, `fct_feedback`, `kpi_product_weekly`, `kpi_retention_cohort` (10 tables).
6. Clic droit sur `LireTable` → décocher **Activer le chargement** (c'est une fonction, pas une table).
7. Vérifier les types sur `fct_stops` : `route_date` en Date, `is_failure` en Vrai/Faux, les montants en Nombre décimal. BigQuery les transmet en général correctement.
8. **Fermer et appliquer**. Le chargement prend une à deux minutes (environ 135 000 arrêts simulés).

> **Pourquoi** une fonction et des paramètres ? Les 10 requêtes ne disent pas où sont les données : elles demandent `LireTable("…")`, et c'est le paramètre `Dataset` qui décide. Les vues de `marts_public` portent le même nom que les tables de `marts` (choix fait dans dbt), donc passer de la démo au réel, c'est changer une valeur. C'est le principe **DRY** (ne pas se répéter) appliqué à Power Query.
>
> **Pourquoi le mode Import** (le mode par défaut ici) plutôt que DirectQuery ? Import copie les tables dans le fichier : les visuels sont instantanés, et cliquer sur un filtre ne lance pas de requête BigQuery (donc ne coûte rien). DirectQuery interroge la source à chaque clic : utile pour des milliards de lignes ou du temps réel, pas pour nous. Les données sont à jour à chaque **Actualiser**, et le pipeline les recalcule chaque nuit.

## Étape 3. Les relations : le modèle en étoile (20 min)

1. Vue **Modèle** (troisième icône à gauche). Supprimer toute relation créée automatiquement, s'il y en a.
2. Glisser une colonne sur une autre pour créer chaque relation. Toutes sont **plusieurs à un (*:1)**, **direction du filtre unique** (de la dimension vers la table de faits) :

   | Depuis (plusieurs) | Vers (un) |
   | --- | --- |
   | `fct_stops[route_date]` | `dim_date[date_day]` |
   | `fct_stops[slot_id]` | `dim_slot[slot_id]` |
   | `fct_stops[org_key]` | `dim_org[org_key]` |
   | `fct_stops[metier]` | `dim_metier[metier]` |
   | `fct_stops[driver_key]` | `dim_driver[driver_key]` |
   | `fct_routes[route_date]` | `dim_date[date_day]` |
   | `fct_routes[org_key]` | `dim_org[org_key]` |
   | `fct_feedback[feedback_date]` | `dim_date[date_day]` |
   | `kpi_product_weekly[week_start]` | `dim_date[date_day]` |

3. `dim_date` : clic droit → **Marquer comme table de dates**, colonne `date_day`.
4. Trier les libellés dans le bon ordre : sélectionner `dim_date[weekday_label]` → **Outils de colonne → Trier par colonne → `weekday_num`**. Pareil pour `dim_slot[slot_label]` trié par `slot_id`.
5. Masquer les clés techniques des tables de faits (clic droit → **Masquer dans la vue rapport**) : `org_key`, `route_key`, `driver_key`, `stop_key`. Le volet Données n'affiche plus que ce qui sert à construire un visuel.

> **Pourquoi** une étoile ? Au centre, les **faits** (ce qu'on compte : arrêts, tournées). Autour, les **dimensions** (ce par quoi on filtre : date, métier, créneau, espace). Un filtre descend toujours d'une dimension vers les faits, jamais l'inverse : chaque chiffre a un seul chemin, donc une seule réponse. C'est le schéma de Kimball, la base de la modélisation décisionnelle.

## Étape 4. Les tables calculées et les mesures DAX (45 min)

Tout est dans [`powerbi/mesures.dax`](../powerbi/mesures.dax), commenté.

1. **Modélisation → Nouvelle table**, coller `dim_source = DATATABLE(...)`. Puis une seconde : `Scenario = DATATABLE(...)`.
2. Relier `dim_source[source]` (un) à la colonne `source` de `fct_stops`, `fct_routes`, `fct_feedback`, `kpi_product_weekly` et `kpi_retention_cohort` (plusieurs). **Ne pas** relier `dim_source` aux dimensions, ni `Scenario` à quoi que ce soit.
3. **Accueil → Entrer des données** : une table nommée `_Mesures` avec une colonne quelconque, **Charger**. Elle sert de dossier aux mesures (une fois la première mesure créée, tu peux masquer sa colonne).
4. Sélectionner `_Mesures`, puis **Nouvelle mesure** pour chaque mesure des sections 2 à 5 du fichier, dans l'ordre (certaines utilisent les précédentes). Coller une mesure à la fois, de son nom jusqu'à la ligne vide.
5. Formats (**Outils de mesure → Format**) :
   - taux (`failure_rate`, `absence_rate`, `…_share`, `…_rate`, `retention_week_n`) : **Pourcentage**, 1 décimale ;
   - montants (`failure_cost_eur`, `revenue_at_risk_eur`, `failure_cost_per_org_month_eur`) : **Devise €**, 0 décimale ; `failure_unit_cost_eur` : 2 décimales ;
   - `km_per_stop`, `minutes_per_stop`, `satisfaction_avg` : nombre décimal, 2 décimales.
6. Optionnel mais propre : ranger les mesures en **dossiers d'affichage** (propriété « Dossier d'affichage » dans la vue Modèle) : `1. Base`, `2. Volet 1`, `3. Contexte`, `4. Libellés`.

> **Pourquoi** des mesures plutôt que les taux déjà calculés par dbt ? Un taux ne s'additionne pas. Si janvier a 10 % d'échecs sur 100 arrêts et février 20 % sur 900, le taux des deux mois n'est pas 15 % mais (10 + 180) / 1 000 = 19 %. La mesure `failure_rate = DIVIDE([failures], [stops_statued])` refait la division **après** le filtre : elle est juste quel que soit le découpage. C'est pour ça que les tables dbt gardent numérateurs et dénominateurs.
>
> **Pourquoi** une table Scénario sans relation ? Elle ne filtre aucune donnée : la mesure lit le choix (`SELECTEDVALUE`) et prend la colonne bas, centrale ou haute. C'est le motif de la **table de paramètres** (*disconnected table*), très courant pour des simulations « et si ».
>
> **Pourquoi** `IF([is_publishable], …)` partout ? Le seuil RGPD de 5 espaces s'applique à l'affichage : si un filtre isole 3 espaces, la mesure renvoie vide plutôt qu'un chiffre qui pourrait identifier quelqu'un.

## Étape 5. Le thème et le gabarit de page (15 min)

1. **Affichage → Thèmes → Parcourir les thèmes** → [`powerbi/theme-mpt.json`](../powerbi/theme-mpt.json). Couleurs du produit : bitume, craie, terracotta pour ce qui coûte.
2. Sur la première page, construire l'**en-tête** qui sera copié sur toutes les pages :
   - un **segment** sur `dim_source[Libellé]` : Paramètres du segment → **Sélection unique** activée, valeur **Simulé** sélectionnée ;
   - un **segment** sur `Scenario[Scénario]` : sélection unique, **Central** sélectionné (trier par `ordre` : sélectionner la colonne `Scénario` → Trier par colonne → `ordre`) ;
   - une **carte** (nouvelle carte, ou zone de texte avec valeur dynamique) qui affiche `source_banner`, et une autre, plus petite, pour `scenario_banner` ;
   - un segment de dates sur `dim_date[date_day]` (style **Entre**).
3. **Affichage → Synchroniser les segments** : cocher Source, Scénario et Dates sur toutes les pages, pour qu'un choix fait sur une page suive sur les autres.

## Étape 6. Les pages (2 à 3 h)

Format de page : 16:9 (par défaut). Titre de page en haut à gauche, rédigé comme une **phrase qui répond** plutôt qu'un intitulé (« Les livraisons ratées coûtent X € par mois » plutôt que « Coûts »). Chaque visuel a une **info-bulle « Comment lire »** : Format du visuel → Général → En-tête → icône d'aide, ou une zone de texte courte sous le visuel.

### Page 1 « Coût des livraisons ratées »

Question : combien, et dans quelle fourchette ?

| Visuel | Champs | Réglages |
| --- | --- | --- |
| 4 cartes en ligne | `failure_cost_eur`, `failure_unit_cost_eur`, `revenue_at_risk_eur`, `failure_rate` | sous les deux premières, une carte plus petite avec `failure_cost_eur_range` / `failure_unit_cost_eur_range` |
| Carte | `failure_cost_per_org_month_eur` | libellé « par espace et par mois » |
| Histogramme groupé (courbe) | Axe X `dim_date[month_start]`, Y `failure_cost_eur` ; info-bulle `failure_rate` | une barre par mois |
| Barres horizontales | Axe Y `dim_metier[metier]`, X `failure_unit_cost_eur` | trier par valeur décroissante ; seuls les métiers d'au moins 5 espaces s'affichent |
| Zone de texte | `publishable_note` | apparaît seulement si un filtre masque les chiffres |

### Page 2 « Où et quand »

Question : quels créneaux et quels jours concentrent les échecs ?

| Visuel | Champs | Réglages |
| --- | --- | --- |
| **Matrice** en carte de chaleur | Lignes `dim_slot[slot_label]`, colonnes `dim_date[weekday_label]`, valeurs `absence_rate_by_slot` | Mise en forme conditionnelle → Couleur d'arrière-plan → dégradé (craie → terracotta) ; filtre du visuel : `dim_slot[slot_id]` entre 12 et 41 (6 h - 21 h) pour éviter les lignes vides |
| Carte | `failure_cost_top20_slots_share` | phrase : « 20 % des créneaux portent X % du coût » |
| Carte | `planned_late_failure_share` | « des échecs touchent un arrêt déjà prévu en retard sur son créneau » : le pont vers le volet 2 |
| Barres empilées 100 % | Axe `dim_slot[day_part]`, valeurs `failures` par `fct_stops[first_status]` | absent ou reporté selon le moment de la journée |
| Segment | `dim_metier[metier]` | pour comparer un métier aux autres |

> **Pourquoi** une carte de chaleur ? Deux dimensions ordonnées (jour × heure) et une intensité : l'œil repère en une seconde la tache sombre du vendredi soir. Un graphique en barres demanderait 7 × 30 barres.

### Page 3 « Gain de l'alerte et offre Pro (à venir) »

Une zone de texte, sans visuel : « Cette page sera remplie aux jalons 7 et 8 : combien d'échecs une alerte avant la tournée éviterait, pour quel gain net, et à quel prix vendre cette alerte. » Elle montre que le récit a une suite.

### Page 4 « Contexte : santé du produit »

Question : les espaces utilisent-ils vraiment l'outil ? (Si non, le business case ne tient pas.)

| Visuel | Champs | Réglages |
| --- | --- | --- |
| Cartes | `orgs_active_last_week`, `activation_rate_7d`, `status_coverage_rate`, `satisfaction_avg` | |
| Courbe | Axe X `kpi_product_weekly[week_start]`, Y `orgs_active` | filtre du visuel : `is_complete_week` = Vrai (la dernière semaine, partielle, ferait croire à une chute) |
| Courbe | Axe X `kpi_product_weekly[week_start]`, Y `team_adoption_rate`, `portal_org_rate` | |
| **Matrice** triangle de rétention | Lignes `kpi_retention_cohort[cohort_week]`, colonnes `kpi_retention_cohort[week_n]`, valeurs `retention_week_n` | mise en forme conditionnelle en dégradé ; filtre `week_n` ≤ 12 |
| Cartes | `km_per_stop`, `minutes_per_stop`, `unplanned_rate` | efficacité du moteur |

> **Pourquoi** un triangle de rétention ? Chaque ligne est une cohorte (les espaces créés la même semaine), chaque colonne le nombre de semaines écoulées. On lit en ligne « que deviennent les inscrits de mi-mars » et en colonne « les cohortes récentes retiennent-elles mieux que les anciennes ». C'est l'outil standard de l'analyse produit.

## Étape 7. Vérifier les chiffres (15 min)

Un dashboard faux est pire que pas de dashboard. Avec **Simulé**, scénario **Central**, **sans filtre de date**, tu dois retrouver ces valeurs (calculées directement en SQL sur `marts_public` le 5 décembre 2026) :

| Mesure | Valeur attendue |
| --- | --- |
| `stops_published` | 134 762 |
| `failure_rate` | 10,1 % |
| `failure_cost_eur` (bas · central · haut) | 64 661 · 152 044 · 318 103 € |
| `failure_unit_cost_eur` | 23,75 € |
| `revenue_at_risk_eur` | 122 960 € |
| `failure_cost_per_org_month_eur` | 670 € |
| `failure_cost_top20_slots_share` | 70,2 % |
| `planned_late_failure_share` | 11,6 % |
| `status_coverage_rate` | 46,9 % |
| `delivery_final_rate` | 92,8 % |
| `km_per_stop` · `minutes_per_stop` | 2,44 · 11,27 |
| `unplanned_rate` | 1,3 % |
| `team_adoption_rate` | 27 % |
| `activation_rate_7d` | 33,6 % |
| `satisfaction_avg` | 3,71 |

Un écart ? Le plus souvent : une relation manquante ou à double sens, un segment Source sur « tous », ou une mesure collée avant celle qu'elle utilise. Envoie-moi une capture du visuel et de la vue Modèle.

> **Pourquoi** cette étape ? C'est la **réconciliation** : le même chiffre calculé par deux chemins indépendants (SQL et DAX) doit être identique. dbt le fait déjà dans ses tests (`assert_kpi_totals_match_facts`) ; ici, c'est la dernière marche avant l'utilisateur.

## Étape 8. Enregistrer la démo et l'envoyer sur GitHub (15 min)

1. Remettre les segments sur **Simulé** et **Central**, revenir à la page 1, **Enregistrer** (Ctrl + S).
2. Vérifier que le paramètre `Dataset` vaut bien `marts_public` : la CI refuse le projet sinon.
3. **Fichier → Exporter → Exporter au format PDF** : enregistrer sous `powerbi\mpt-demo.pdf`. Faire aussi une capture de chaque page (Windows + Maj + S) : `docs\img\dashboard-p1.png` … `dashboard-p4.png`.
4. Dans GitHub Desktop : les fichiers ajoutés apparaissent. Vérifier qu'**aucun** `cache.abf` ni `.pbix` ne figure dans la liste (le `.gitignore` les exclut), écrire un message `feat(dashboard): projet Power BI de démo (simulé)`, **Commit**, puis **Publish branch**.
5. Me dire que c'est poussé : je relis le TMDL (relations, mesures), j'intègre les captures au README et je prépare la PR.

Alternative sans GitHub Desktop : compresser le dossier `powerbi\mpt-demo` (clic droit → Compresser) et me l'envoyer dans le fil avec les captures. Je le versionne pour toi.

## Étape 9. Le fichier privé, avec les données réelles (10 min)

1. **Fichier → Enregistrer sous**, type **.pbix**, dans un dossier **hors du dépôt**, par exemple `Documents\mpt-prive\mpt-prive.pbix`.
2. **Transformer les données → Gérer les paramètres** : `Dataset` = `marts`. **Fermer et appliquer** : le réel et le simulé se chargent.
3. Segment Source sur **Réel**. Le bandeau passe à « Données réelles ». Les pages 1 et 2 seront presque vides pendant quelques semaines : la collecte détaillée a démarré le 3 décembre 2026 et le seuil de 5 espaces masque les petits groupes. La page 4 est déjà parlante.
4. Ce fichier ne se publie pas, ne s'envoie pas, ne se capture pas pour le portfolio (section 4 de [PROJET.md](PROJET.md)).

> **Pourquoi** si strict ? Les données réelles sont pseudonymisées, pas anonymes : au sens du RGPD, elles restent personnelles. Une capture d'écran du fichier privé dans un portfolio public serait une fuite.

## Pour aller plus loin

- **Parcours Microsoft Learn** « Créer des calculs DAX dans Power BI » et « Modéliser des données dans Power BI » : ils couvrent tout ce que ce guide utilise.
- **DAX Studio** (gratuit) : voir les requêtes générées par chaque visuel et mesurer leur durée.
- **Certification PL-300** : ce jalon couvre une bonne partie des domaines « Préparer les données », « Modéliser les données » et « Visualiser et analyser les données ».
