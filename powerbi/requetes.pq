// Requêtes Power Query (langage M) du dashboard. À coller dans Power BI Desktop :
// Accueil → Transformer les données → Nouvelle source → Requête vide → Éditeur avancé.
// Guide pas à pas : docs/guide-power-bi.md.

// ─── 1. Paramètres (Accueil → Gérer les paramètres → Nouveau paramètre) ─────────────────────────
// ProjetGCP : texte, identifiant du projet Google Cloud (le même que GCP_PROJECT_ID).
// Dataset   : texte, liste de valeurs « marts_public » ou « marts ».
//             marts_public = démo publique, simulé seulement (fichier versionné dans le dépôt).
//             marts        = réel + simulé, fichier privé qui ne quitte jamais ton poste.

// ─── 2. Fonction LireTable (requête vide nommée LireTable) ───────────────────────────────────────
// Lit une table du dataset choisi. Les vues de marts_public portent le même nom que les tables
// de marts (alias dbt) : changer le paramètre Dataset suffit à basculer tout le modèle.
(nom as text) as table =>
let
    Source = GoogleBigQuery.Database([BillingProject = ProjetGCP]),
    Projet = Source{[Name = ProjetGCP]}[Data],
    Donnees = Projet{[Name = Dataset]}[Data],
    Table = Donnees{[Name = nom]}[Data]
in
    Table

// ─── 3. Une requête par table (requête vide, renommée comme la table) ────────────────────────────
// Exemple pour fct_stops ; faire de même pour les 10 autres en changeant le nom :
//   dim_date, dim_slot, dim_metier, dim_org, dim_driver,
//   fct_stops, fct_routes, fct_feedback, kpi_product_weekly, kpi_retention_cohort
let
    Source = LireTable("fct_stops")
in
    Source

// ─── 4. Tables calculées dans Power BI (Modélisation → Nouvelle table), en DAX ───────────────────
// Voir powerbi/mesures.dax, section « Tables » : dim_source, Scenario.
