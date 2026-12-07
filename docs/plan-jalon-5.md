# Jalon 5 : le dashboard Power BI

> Plan validé par Lucas le 5 décembre 2026 (page 3 réservée, visuels montés par Lucas, 3 modèles dbt ; publication : PBIP et captures, lien web avec l'adresse du domaine à trancher en fin de jalon). Réalisation : [dashboard.md](dashboard.md) ; manipulations : [guide-power-bi.md](guide-power-bi.md). Contexte : [PROJET.md](PROJET.md), [kpi.md](kpi.md), [entrepot.md](entrepot.md), [pipeline.md](pipeline.md).

## En une phrase

Brancher Power BI Desktop sur les tables `marts` de BigQuery et construire les pages qui racontent le volet 1 (« combien coûtent les livraisons ratées, où et quand ») et la santé du produit, en deux fichiers : une démo publique 100 % simulée, et une version privée qui lit aussi le réel.

```
BigQuery (Paris)                               Power BI Desktop (poste Windows de Lucas)
marts_public  (simulé, groupes ≥ 5) ─────────► mpt-demo     : PBIP versionné dans le dépôt, captures, PDF
marts         (réel + simulé)       ─────────► mpt-prive    : fichier local, jamais dans le dépôt
                    ▲
       dbt build chaque nuit (jalon 4)
```

## 1. Ce que j'ai vérifié

| Point | Constat |
| --- | --- |
| Tables prêtes pour les pages 1 et 2 | `fct_stops` (grain : un arrêt), `fct_routes`, les dimensions `dim_date`, `dim_slot`, `dim_org`, `dim_metier`, `dim_driver`, et les agrégats `kpi_failure_cost_monthly`, `kpi_absence_by_slot`, `kpi_failure_concentration`. Les montants existent en bas, central et haut. Les agrégats gardent numérateurs et dénominateurs |
| Couche publique | `marts_public` n'expose que `fct_stops`, `fct_routes`, `fct_feedback` et les dimensions en simulé, et les KPI publiables. Il manque ce qu'il faut pour la page « Contexte » |
| Page « Contexte » | **Aucune table** pour espaces actifs, activation à 7 jours, rétention par cohorte, adoption des fonctions équipe, ouverture du portail, arrêts non planifiables. Les événements (`route_optimized`, `portal_opened`, `team_feature_used`, `first_visit`) s'arrêtent en staging. Il faut ajouter des modèles dbt |
| Volume réel | 69 arrêts détaillés et 9 changements de statut (collecte démarrée le 3 décembre). **Les pages 1 et 2 seront quasi vides en réel pendant plusieurs semaines** ; la page 4 est déjà riche en réel (227 tournées, 13 312 événements, 65 retours) |
| **Écart 1 : page 3** | `PROJET.md` prévoit 4 pages, dont « Gain de l'alerte et business case Pro ». Ses chiffres viennent des jalons 6 à 8 (modèle, test A/B, prix), qui n'existent pas encore. Le tableau des jalons ne met d'ailleurs dans le jalon 5 que les pages 1, 2 et 4 |
| **Écart 2 : publication** | Le service Power BI (publication en ligne, « Publier sur le web ») exige un compte professionnel ou scolaire : une adresse Gmail ou Outlook personnelle est refusée par Microsoft. « Fichier `.pbix` publié en démo » (`PROJET.md`, section 4.1) n'est donc pas faisable tel quel |

## 2. Le plan, étape par étape

### Étape A. Compléter l'entrepôt pour la page « Contexte » (moi)

Trois modèles dbt, avec leurs tests et leur version publique dans `marts_public` :

| Modèle | Grain | KPI de [kpi.md](kpi.md) |
| --- | --- | --- |
| `kpi_product_weekly` | semaine × source | `orgs_active`, `team_adoption_rate`, `portal_open_rate`, `km_per_stop`, `minutes_per_stop`, `unplanned_rate` (numérateurs et dénominateurs gardés) |
| `kpi_retention_cohort` | semaine de création × semaine N × source | `activation_rate_7d`, `retention_week_n` |
| `fct_product_events` | un événement, sans `props` brutes | sert au détail et aux filtres |

La règle « espace actif = publie sur au moins 3 jours distincts » vient de `get_org_kpis()` dans le produit, qui l'applique aux 7 derniers jours glissants. Pour une courbe hebdomadaire, je l'applique par semaine calendaire (lundi à dimanche) : les chiffres peuvent donc différer légèrement de ceux du tableau de bord du produit, et `kpi.md` le précisera. Je vérifie sur le simulé (`dbt build`, cible `dev`) que tout passe et que les nouveaux KPI se réconcilient avec les tables de faits.

### Étape B. Connecter Power BI à BigQuery (toi, 15 min, guide fourni)

Power BI Desktop → Obtenir des données → Google BigQuery → connexion avec ton compte Google. Mode **Import** (copie des tables dans le fichier, rafraîchie à la demande) plutôt que DirectQuery : nos tables sont petites, le dashboard est rapide, et chaque clic ne coûte pas une requête BigQuery. Un **paramètre Power Query** `Dataset` (`marts_public` ou `marts`) permet d'avoir un seul modèle pour les deux fichiers.

*Concept* : **Import ou DirectQuery**, le premier arbitrage de tout projet Power BI.

### Étape C. Le modèle sémantique et les mesures DAX (moi pour le code, toi pour le montage)

- Relations en étoile : `fct_stops` au centre, filtres à sens unique depuis les dimensions.
- Une table **Scénario** (Bas / Central / Haut) sans relation : un segment choisit la fourchette, et chaque montant suit. Exigence de [kpi.md](kpi.md) : tout montant s'affiche avec sa fourchette.
- Les mesures portent **exactement** les noms techniques de [kpi.md](kpi.md) (`failure_rate`, `failure_cost_eur`…). Chaque taux est un **rapport de sommes** (`DIVIDE(SUM(failures), SUM(stops_statued))`), jamais une moyenne de taux.
- Une mesure `is_publishable` masque tout groupe de moins de 5 espaces, et un bandeau calculé affiche « Données simulées » ou « Données réelles ».

Je fournis toutes les mesures dans `powerbi/mesures.dax`, commentées, et un fichier de thème `powerbi/theme-mpt.json` aux couleurs du produit. Tu les colles dans Power BI en suivant le guide : c'est la partie que tu devras savoir refaire et expliquer en entretien.

### Étape D. Les pages (toi, avec le guide ; je relis tes captures)

| Page | Question | Visuels principaux |
| --- | --- | --- |
| 1. Coût des livraisons ratées | Combien, et en fourchette ? | cartes : coût des échecs, coût unitaire, CA à risque, taux d'échec ; courbe mensuelle ; barres par métier |
| 2. Où et quand | Quels créneaux et quels jours ? | carte de chaleur jour × tranche de 30 min ; part du coût des 20 % de créneaux les plus coûteux ; part des échecs liés au planning |
| 3. Gain de l'alerte et offre Pro | (jalons 6 à 8) | page **réservée**, avec un encart « à venir » qui annonce la suite du récit |
| 4. Contexte : santé du produit | Les espaces utilisent-ils vraiment l'outil ? | espaces actifs, activation, rétention par cohorte (triangle), taux de suivi, satisfaction |

En haut de chaque page : segment Source (Réel / Simulé), segment Scénario, bandeau de source. Une info-bulle « Comment lire » sur chaque visuel.

### Étape E. Versionner et publier la démo (moi et toi)

- Enregistrer la démo au format **PBIP** (« projet Power BI ») : le modèle est écrit en fichiers texte (TMDL), lisibles dans GitHub et comparables d'une version à l'autre. C'est le format des équipes BI qui travaillent avec git.
- Le dépôt reçoit `powerbi/mpt-demo/` (PBIP, simulé seulement), des captures PNG et un export PDF, affichés dans le README.
- Le fichier privé reste sur ton poste. Le `.gitignore` et la vérification CI refuseront tout fichier Power BI hors de `powerbi/mpt-demo/`.

### Étape F. Documentation et portfolio (moi)

`docs/dashboard.md` (pages, mesures, choix de visualisation, limites), guide `docs/guide-power-bi.md`, mise à jour de `PROJET.md`, `kpi.md` (mesures livrées) et README, description de PR dans `/mnt/project-files/pr/`.

## 3. Décisions à prendre

1. **Page 3** : la réserver maintenant et la remplir aux jalons 7 et 8 (recommandé), ou ne livrer que 3 pages et l'ajouter plus tard.
2. **Publication de la démo** : PBIP versionné dans le dépôt, captures et PDF dans le README (recommandé, aucun compte nécessaire) ; ou essayer d'obtenir un compte professionnel (essai Microsoft Fabric avec une adresse pro) pour un lien « Publier sur le web ».
3. **Qui monte les visuels** : toi dans Power BI Desktop avec mon guide pas à pas (recommandé, c'est la compétence évaluée en entretien), ou moi en écrivant directement les fichiers PBIP, plus rapide mais fragile et que tu ne saurais pas refaire.
4. **Page « Contexte »** : ajouter les trois modèles dbt de l'étape A (recommandé), ou se limiter à ce qui existe (taux de suivi et satisfaction).

## 4. Pour l'entretien

- **Un dashboard qui répond à une question**, dans l'ordre d'un récit, pas un catalogue de graphiques.
- **Un modèle en étoile et des mesures justes** : rapports de sommes, fourchettes, seuil RGPD, mêmes noms de KPI de dbt à Power BI.
- **De la BI versionnée** : PBIP et TMDL dans git, comme le code.
- **L'honnêteté sur les données** : chaque page dit si elle montre du réel ou du simulé, et pourquoi le réel est encore mince.

## 5. Compétences à travailler en parallèle

- **DAX de base** : `SUM`, `DIVIDE`, `CALCULATE`, contexte de filtre. Le parcours Microsoft Learn « Créer des calculs DAX dans Power BI » suffit.
- **Power Query** : paramètres, types de colonnes.
- **Visualisation de données** : choisir le bon graphique (le livre *Storytelling with Data*, ou ses articles en ligne).
- À terme, la certification **PL-300 (Power BI Data Analyst)** : très demandée dans les offres BI en France, et ce jalon en couvre une bonne partie.

## 6. Durée estimée

Deux à trois semaines, dont environ 4 à 6 heures de travail dans Power BI pour toi, guidées.
