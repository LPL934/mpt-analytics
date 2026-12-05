# Projet MPT Analytics — document de référence

> Version 2, 3 décembre 2026 (recentrage sur une problématique business). Ce document fixe le point de départ du projet : contexte, constats, projet et décisions. Il est complété à chaque jalon (section « Journal des décisions » en fin de fichier).

## 1. Contexte

**Ma Petite Tournée** ([mapetitetournee.com](https://mapetitetournee.com)) est un outil gratuit d'optimisation de tournées de livraison pour artisans et PME françaises : boulangers, fleuristes, pharmacies, coursiers, soignants à domicile. Il fonctionne sans compte et sans installation. Les fonctions principales sont les suivantes :

- adresses géocodées (BAN, Photon) et créneaux horaires par arrêt ;
- répartition entre plusieurs livreurs, calcul d'itinéraires (OSRM, OpenRouteService) ;
- plannings par date, publication des tournées aux livreurs via un lien permanent `/d/{token}` ;
- statuts d'arrêt saisis par le livreur : livré, absent, reporté ;
- comptes et espaces entreprise optionnels (Clerk), questionnaire de satisfaction.

**Ce projet** est un cas d'apprentissage et de démonstration pour des postes alliant **Data/BI Analyst** et **AI/GenAI/LLM Engineer**. Il construit, à côté du produit, une plateforme analytique quotidienne et des briques IA sur des données réelles d'un produit en ligne, complétées par des données simulées tant que le volume réel est faible.

Plan détaillé : document « Plan du projet portfolio Data & IA » (projet Claude « PROJET DATA IA »).

## 1 bis. Problématique

> **Les livraisons ratées coûtent cher aux artisans. Ma Petite Tournée peut-elle les réduire, et en faire une offre payante ?**

Le projet ne produit pas un catalogue de KPI : il répond à cette question, en trois volets qui forment le récit présenté en entretien (problème, mesure, solution IA, valeur, décision).

| Volet | Question | Méthode | Livrable |
| --- | --- | --- | --- |
| 1. Chiffrer | Combien coûtent les livraisons ratées, à qui, où et quand ? | BI : coût d'un échec (temps, km, produit perdu) par métier, créneau et jour, à partir des hypothèses de `hypotheses/couts.yaml` | pages « Coût des échecs » du dashboard |
| 2. Réduire | Peut-on prédire les arrêts à risque et éviter une partie des échecs ? Pour quel gain net ? | IA : modèle de risque d'absence, alerte sur les arrêts les plus à risque, gain mesuré par un test A/B (simulé, puis réel si l'alerte est construite) | modèle, model card, courbe gain net / seuil d'alerte |
| 3. Monétiser | Quels segments gagnent le plus, combien paieraient-ils, l'offre « Pro » est-elle rentable ? | Business : segments, disposition à payer (questionnaire), prix, revenu potentiel, point mort | business case d'une offre Pro |

**Indicateur de référence** : euros de livraisons ratées évités par mois. Les définitions sont dans `docs/kpi.md`. Les autres indicateurs (activation, rétention, efficacité du moteur, satisfaction) deviennent du **contexte** : ils vérifient que les espaces utilisent réellement l'outil, condition pour que le business case tienne.

**Place des LLM** : ils servent le récit au lieu d'en être le centre. La classification des retours fait ressortir les plaintes liées aux créneaux et les objections de prix. Le rapport hebdomadaire rédigé par LLM est conçu comme une fonction de l'offre Pro : « vos livraisons ratées cette semaine : X €, les créneaux à éviter ». L'assistant question → SQL est un bonus pour l'éditeur.

**Limites assumées** : les coûts reposent sur des hypothèses (affichées avec fourchettes), la disposition à payer sur un questionnaire déclaratif, et le gain de l'alerte sur un test A/B simulé tant que l'alerte n'existe pas dans le produit.

## 2. Constats de départ

### 2.1 Stack du produit

Next.js 15 sur Vercel, Supabase PostgreSQL avec RLS, Clerk avec Organizations, état Zustand persisté en `localStorage` pour les utilisateurs sans compte. Le moteur d'optimisation tourne entièrement dans le navigateur.

### 2.2 Où sont les données

| Source | Contenu utile | Lisible pour l'analyse ? |
| --- | --- | --- |
| `localStorage` (sans compte) | entrepôt, livreurs, arrêts, réglages | Non : jamais envoyé au serveur |
| `planning_sessions` | une session par date et par compte | Non : arrêts et tournées chiffrés (AES) |
| `published_routes` | une tournée publiée par livreur et par date | Oui pour `stops_count`, `distance_km`, `duration_min` ; détail chiffré |
| `stop_status` | statut par arrêt : `pending`, `delivered`, `absent`, `deferred` | Oui, mais une seule ligne par arrêt, écrasée à chaque changement |
| `organizations`, `org_audit_log` | espaces entreprise, membres, actions | Oui |
| `product_events` | événements produit (liste blanche, sans donnée personnelle) | Oui |
| `feedback` | notes 1 à 5, métier, outil précédent, texte libre | Oui ; e-mail et texte libre potentiellement personnels |

### 2.3 Volumes réels au 3 décembre 2026

Comptage en lecture seule sur la base de production, sans lecture de donnée personnelle.

| Indicateur | Valeur |
| --- | --- |
| Espaces entreprise actifs (premier créé le 29/09/2026) | 250 |
| Espaces ayant publié au moins une tournée | 84 |
| Tournées publiées (dont 30 derniers jours) | 220 (100) |
| Arrêts publiés | 5 145 |
| Statuts d'arrêt saisis (dont absents) | 1 135 (30) |
| Sessions de planning / comptes distincts | 504 / 163 |
| Livreurs enregistrés | 651 |
| Événements produit (depuis le 25/09/2026) | 12 910 |
| Optimisations `route_optimized` (toutes sur 30 jours) | 1 999 |
| Réponses au questionnaire (dont avec texte libre) | 64 (7) |

**Ce que ça implique.** Le réel suffit pour les KPI d'usage, d'activation et d'efficacité (km et minutes par arrêt). Il est trop mince pour trois usages, qui s'appuieront d'abord sur le simulé :

- le modèle de risque d'absence (30 absences au total) ;
- la classification des retours (7 textes libres) ;
- les tendances saisonnières, avec moins de 3 mois d'historique.

### 2.4 Écarts entre l'idée de départ et le code

1. **Absences par créneau** : impossibles aujourd'hui. Le créneau et l'heure prévue de chaque arrêt ne sont stockés que dans le payload chiffré.
2. **Historique des statuts** : `stop_status` garde le dernier statut. Un arrêt « absent » puis « livré » perd son premier passage.
3. **Rétention des utilisateurs sans compte** : aucun identifiant stable, donc la rétention n'est mesurable que pour les comptes.
4. **Métier de l'entreprise** : non saisi, connu seulement par le questionnaire.
5. **Région Supabase** : le projet de production est en `eu-west-1` (Irlande), alors que `docs/rapport-securite-rgpd.md` du produit indique Francfort. C'est à corriger dans ce rapport. Les données restent dans l'UE dans les deux cas.

## 3. Le projet

### 3.1 Architecture

```
Produit (Supabase)                 Simulateur Python
  tables + product_events            scenario.yaml, graine fixe
  + 5 ajouts (jalon 2)                       │
        │                                    │
  schéma analytics                           │
  (vues, clés HMAC, lecture seule)           │
        │                                    │
        └──── GitHub Actions, chaque nuit ───┘
                       │
        BigQuery (europe-west9, Paris)
        raw_real · raw_simulated → staging → marts   (dbt)
                       │
   Power BI · classification des retours · risque d'absence
   rapport hebdo LLM · assistant question → SQL
```

### 3.2 Volets

- **BI** : dashboard Power BI en 4 pages, dans l'ordre du récit : (1) Coût des livraisons ratées, (2) Où et quand elles échouent (métier × créneau × jour), (3) Gain de l'alerte et business case Pro, (4) Contexte : santé du produit.
- **IA** : modèle de risque d'absence (ML classique, cœur du volet 2), mesure du gain par test A/B, puis LLM : classification des retours, rapport hebdomadaire rédigé avec contrôle des chiffres, assistant question → SQL en bonus.

### 3.3 Jalons

| # | Jalon | Durée (semaines) |
| --- | --- | --- |
| # | Jalon | Volet | Durée (semaines) |
| --- | --- | --- | --- |
| 0 | Cadrage : problématique, dictionnaire des KPI, hypothèses de coût, inventaire des données, fiche RGPD | tous | 1 |
| 1 | Simulateur Python + exploration | tous | 2 |
| 2 | Ajouts au produit pour la collecte, dont panier moyen et disposition à payer dans le questionnaire (en parallèle de 1 et 3) | 1 et 3 | 2 |
| 3 | Entrepôt BigQuery + dbt, hypothèses de coût en seed, modèle de coût d'un échec | 1 | 2-3 |
| 4 | Pipeline quotidien GitHub Actions | 1 | 1-2 |
| 5 | Dashboard Power BI : coût des échecs, où et quand, contexte | 1 | 2-3 |
| 6 | Modèle de risque d'absence (scikit-learn, LightGBM), model card | 2 | 2-3 |
| 7 | Gain de l'alerte : test A/B simulé (scénario 1.2), courbe gain net / seuil | 2 | 1-2 |
| 8 | Business case de l'offre Pro : segments, disposition à payer, prix, revenu, point mort | 3 | 1-2 |
| 9 | LLM : classification des retours et rapport hebdomadaire « coût des échecs » | 2 et 3 | 2 |
| 10 | Bonus : assistant question → SQL | — | 2 |
| 11 | Portfolio : README, étude de cas, vidéo, slides | tous | 1 |

Version courte (environ 12 semaines) : jalons 0, 1, 3, 5, 6, 7, 8 et 11 sur données simulées. Elle couvre déjà les trois volets.

## 4. Données réelles et simulées : séparation et identification

Principe : **une donnée simulée ne doit jamais pouvoir passer pour une donnée réelle, et une donnée réelle ne doit jamais sortir de l'espace privé.** Les deux sources ont le même format, mais restent séparées à chaque étage et visibles comme telles.

### 4.1 Où vit chaque source

| Étage | Données réelles | Données simulées |
| --- | --- | --- |
| Ce dépôt GitHub | jamais : ni fichier, ni extrait, ni capture | code du simulateur, `scenario.yaml`, échantillons dans `data/sample_simulated/` |
| Secrets | identifiants Supabase et BigQuery dans les secrets GitHub Actions uniquement | aucun secret nécessaire |
| BigQuery, couche brute | dataset `raw_real` (accès restreint) | dataset `raw_simulated` |
| BigQuery, couches dbt | `staging` et `marts`, colonne `source` sur chaque ligne | idem |
| BigQuery, exposition publique | aucune | dataset `marts_public` : vues filtrées sur `source = 'simulated'` |
| Power BI | fichier privé (`marts`), hors du dépôt, non publié | projet PBIP de démo (`marts_public`) versionné dans `powerbi/mpt-demo/`, avec PDF et captures (pas de lien public : voir jalon 5) |
| App Streamlit publique | non connectée | connectée à `marts_public` seulement |

### 4.2 Conventions d'identification

- **Colonne `source`** sur toutes les tables brutes, staging et marts, valeurs `real` ou `simulated`, jamais nulle. Un test dbt (`not_null` + `accepted_values`) bloque le pipeline sinon.
- **Clés préfixées** : les identifiants simulés commencent par `sim_` (par exemple `sim_org_0042`). Les identifiants réels sont des HMAC hexadécimaux. Les deux ne peuvent pas se confondre, et un test dbt vérifie la cohérence entre préfixe et `source`.
- **Datasets nommés par source** à l'entrée (`raw_real`, `raw_simulated`), réunis seulement dans `staging` par un `UNION ALL` explicite.
- **Fichiers** : tout fichier de données dans ce dépôt est sous `data/sample_simulated/` et son nom commence par `sim_`. Le `.gitignore` exclut tout autre dossier de données, et une vérification en CI refuse un commit qui contiendrait un fichier de données hors de ce dossier.
- **Métadonnées** : chaque ligne porte aussi `loaded_at` et, pour le simulé, `scenario_version` (version de `scenario.yaml`).

### 4.3 Identification dans les analyses

- **Dashboard** : un segment « Source » en haut de chaque page (Réel / Simulé / Les deux), et un bandeau calculé qui affiche « Données simulées » ou « Données réelles » selon le filtre actif. Le fichier publié est verrouillé sur Simulé.
- **Rapports IA et évaluations** : chaque rapport indique en en-tête la source et la période des données utilisées.
- **Portfolio et entretiens** : chaque chiffre cité précise sa source. Les effets injectés par le simulateur sont documentés dans `scenario.yaml`, ce qui permet de montrer qu'un modèle retrouve un effet connu.

## 5. Décisions de départ

Décisions prises par Lucas le 3 décembre 2026.

| # | Question | Décision |
| --- | --- | --- |
| 1 | Dépôt séparé, public, avec données simulées seules ? | Oui : `mpt-analytics`. Séparation réel/simulé décrite en section 4. |
| 2 | Entrepôt : BigQuery ou DuckDB ? | BigQuery directement, région `europe-west9` (Paris). |
| 3 | Les 5 ajouts au produit ? | Oui : migrations testées d'abord sur `mpt-staging`, puis PR, et mise à jour de la politique de confidentialité. |
| 4 | Identifiant d'appareil anonyme | Derrière le consentement existant. |
| 5 | Fournisseur LLM et budget | Claude (API Anthropic), plafond 10 € par mois. |
| 6 | Comptage des volumes réels | Autorisé, fait le 3 décembre 2026 (section 2.3). |
| 7 | Outil BI | Power BI Desktop (poste Windows disponible). |
| 8 | Ordre de démarrage | D'abord ce document, puis jalons 0 et 1, avec le jalon 2 en parallèle. |

### Les ajouts au produit (jalon 2)

1. Table `stop_facts` remplie à la publication : rang, heure prévue, début et fin de créneau, retard prévu, minutes depuis l'arrêt précédent, géocodage approché, re-livraison. Aucune adresse ni coordonnée.
2. Table append-only `stop_status_history`, écrite à chaque changement de statut.
3. Champ facultatif « métier » sur l'espace entreprise, et classification LLM côté produit pour les espaces existants.
4. Identifiant d'appareil anonyme (UUID en `localStorage`) ajouté à `route_optimized`, derrière le consentement.
5. Schéma `analytics` de vues pseudonymisées (HMAC avec un sel secret côté produit) et rôle Postgres en lecture seule.
6. Ajouté le 3 décembre 2026 avec la problématique : deux questions facultatives dans le questionnaire de satisfaction, la valeur moyenne d'une livraison (tranches) et le prix mensuel maximal accepté pour une offre d'alertes anti-absence. Sans elles, le volet 3 ne repose que sur le simulé.

### Règles RGPD

- Pseudonymisation par HMAC : les données restent personnelles au sens du RGPD. Elles sont traitées comme telles : accès restreint, durée de conservation fixée, purge propagée.
- Aucune adresse, coordonnée, nom, e-mail ni téléphone dans l'entrepôt.
- Texte libre des retours filtré (e-mails, téléphones, noms) avant export.
- Agrégats publiés : aucun groupe de moins de 5 espaces.
- L'API LLM ne reçoit que du texte filtré et des chiffres agrégés.

## 6. Points ouverts

- **Hypothèses de coût** : panier moyen, taux de perte produit et effet d'une alerte sont des estimations (`hypotheses/couts.yaml`). Les confronter à 3 à 5 artisans utilisateurs serait le meilleur renfort du business case.
- **Compte Google Cloud** : à créer pour BigQuery, avec une alerte de budget (pas à pas : `docs/guide-mise-en-route-gcp.md`).

## Journal des décisions

| Date | Décision | Raison |
| --- | --- | --- |
| 2026-12-03 | Décisions de départ (section 5) | Validation du plan par Lucas |
| 2026-12-03 | Dépôt passé en public, `mpt-staging` réactivé, rapport RGPD du site corrigé (Irlande) | Points ouverts de la version 1 |
| 2026-12-03 | Recentrage sur la problématique « livraisons ratées : réduire et monétiser » ; KPI cœur et KPI de contexte ; jalons réordonnés ; ajout 6 au jalon 2 | Un récit business se défend mieux en entretien qu'un catalogue de KPI |
| 2026-12-04 | Jalon 3 : plan validé ; familles de coût pour les 23 métiers du produit, fourchettes par famille ; clé `claude-dev` limitée au simulé ; `raw_real` vide jusqu'au jalon 4 ; dbt Core 1.12 | Voir `docs/plan-jalon-3.md` |
| 2026-12-04 | Jalon 4 : plan validé ; fédération d'identité GitHub → Google Cloud (aucune clé stockée) ; dépendance `psycopg` ; chargement complet chaque nuit avec purge RGPD à l'extraction ; « espaces inconnus » pour les clés orphelines | Voir `docs/plan-jalon-4.md` et `docs/pipeline.md` |
| 2026-12-04 | Pipeline en production : premier run complet réussi (147 tests, 0 erreur) | Voir `docs/pipeline.md`, « Premier lancement » |
| 2026-12-05 | Jalon 5 : plan validé ; page 3 réservée jusqu'aux jalons 7-8 ; démo en PBIP versionné avec captures et PDF (le service Power BI refuse les adresses personnelles) ; visuels montés par Lucas avec un guide ; 3 modèles dbt pour la page Contexte ; `portal_org_rate` remplace `portal_open_rate`, non mesurable | Voir `docs/plan-jalon-5.md` et `docs/dashboard.md` |
