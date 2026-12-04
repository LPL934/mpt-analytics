# %% [markdown]
# # Exploration des données simulées (jalon 1)
#
# Objectif : vérifier que le simulateur produit des données plausibles et que les effets injectés
# dans `simulator/scenario.yaml` sont bien visibles. C'est un contrôle du simulateur, pas encore
# une analyse : les vraies analyses se feront dans l'entrepôt (jalon 3) et Power BI (jalon 5).
#
# Ce fichier s'ouvre comme un notebook dans VS Code (cellules `# %%`) ou se lance d'un bloc :
#
#     python -m simulator --start 2026-01-01 --end 2026-12-02 --out data/local --format parquet
#     python analyses/01_exploration_simulee.py data/local
#
# Il écrit un résumé dans `docs/exploration-simulee.md`.

# %%
import sys
from pathlib import Path

import pandas as pd

DATA = Path(sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("-") else "data/local")


def load(table: str) -> pd.DataFrame:
    files = sorted(DATA.glob(f"sim_{table}_2*.parquet")) or sorted(DATA.glob(f"sim_{table}_2*.csv"))
    if not files:
        raise SystemExit(f"Aucun fichier sim_{table}_* dans {DATA}")
    return pd.concat(pd.read_parquet(f) if f.suffix == ".parquet" else pd.read_csv(f) for f in files)


routes, stops, hist, orgs = load("routes"), load("stop_facts"), load("stop_status_history"), load("orgs")
events, feedback = load("product_events"), load("feedback")
report: list[str] = []


def section(title: str, df: pd.DataFrame | None = None, text: str = "") -> None:
    report.append(f"\n## {title}\n")
    if text:
        report.append(text + "\n")
    if df is not None:
        report.append(df.to_markdown() + "\n")
    print(f"\n=== {title}\n{text}\n{'' if df is None else df}")


# %% [markdown]
# ## 1. Volumes et qualité

# %%
volumes = pd.DataFrame({
    "lignes": [len(orgs), len(routes), len(stops), len(hist), len(events), len(feedback)],
}, index=["espaces", "tournées", "arrêts", "changements de statut", "événements", "retours"])
section("Volumes", volumes)

dup = hist.duplicated(["stop_key", "status", "changed_at"]).sum()
orphans = (~hist["route_key"].isin(routes["route_key"])).sum()
section("Anomalies injectées", text=f"Doublons de statut : {dup}. Statuts orphelins (tournée inconnue) : {orphans}. "
        "Les tests dbt du jalon 3 devront les détecter.")

# %% [markdown]
# ## 2. Premier passage et taux d'absence
#
# Le premier passage est le premier statut saisi pour un arrêt (définition de `docs/kpi.md`).

# %%
clean = hist[hist["route_key"].isin(routes["route_key"])].drop_duplicates(["stop_key", "status", "changed_at"])
first = clean.sort_values("changed_at").groupby("stop_key").first().reset_index()
df = first.merge(stops, on=["stop_key", "route_key"]).merge(routes[["route_key", "org_key", "route_date"]], on="route_key")
df = df.merge(orgs[["org_key", "metier"]], on="org_key")
df["absent"] = df["status"] == "absent"
df["route_date"] = pd.to_datetime(df["route_date"])
df["hour"] = df["planned_arrival"].str.slice(0, 2).astype(int)
df["has_window"] = df["tw_start"].notna()

section("Taux global", text=f"{len(df):,} arrêts statués, taux d'absence au premier passage : {df['absent'].mean():.1%}. "
        f"Taux de suivi : {len(df) / len(stops):.0%} des arrêts publiés ont un statut.")

# %% [markdown]
# ## 3. Les effets injectés sont-ils visibles ?

# %%
by_hour = df.groupby("hour")["absent"].agg(arrets="size", taux="mean").query("arrets >= 200")
by_hour["taux"] = by_hour["taux"].map("{:.1%}".format)
section("Absence par heure d'arrivée prévue", by_hour,
        "Attendu : pic entre 11 h 30 et 14 h (effet +0,9 en logit), creux avant 8 h et après 17 h 30.")

df["créneau"] = df["has_window"].map({True: "avec créneau", False: "sans créneau"})
df.loc[df["is_planned_late"].astype(bool), "créneau"] = "arrivée prévue hors créneau"
by_window = df.groupby("créneau")["absent"].agg(arrets="size", taux="mean")
by_window["taux"] = by_window["taux"].map("{:.1%}".format)
section("Absence selon le créneau", by_window,
        "Attendu : hors créneau nettement au-dessus (+1,1), sans créneau un peu au-dessus (+0,25).")

by_metier = df.groupby("metier")["absent"].agg(arrets="size", taux="mean").sort_values("taux")
by_metier["taux"] = by_metier["taux"].map("{:.1%}".format)
section("Absence par métier", by_metier, "Attendu : soins à domicile le plus bas (-1,2), fleuristes le plus haut (+0,35).")

# %% [markdown]
# ## 4. Saisonnalité

# %%
r = routes.merge(orgs[["org_key", "metier"]], on="org_key")
r["route_date"] = pd.to_datetime(r["route_date"])
flo = r[r["metier"] == "fleuriste"]
peak = flo[flo["route_date"].between("2026-02-12", "2026-02-14")]["stops_count"]
normal = flo[~flo["route_date"].dt.month.isin([2, 5])]["stops_count"]
section("Saint-Valentin chez les fleuristes",
        text=f"Arrêts moyens par tournée du 12 au 14 février : {peak.mean():.1f} ({len(peak)} tournées), contre "
             f"{normal.mean():.1f} hors février et mai (facteur injecté : 2,5). Peu de fleuristes sont actifs en "
             "début d'année simulée : l'effet se lira mieux sur deux saisons.")

# %% [markdown]
# ## 5. Efficacité et croissance

# %%
eff = r.groupby("metier").agg(tournees=("route_key", "size"), km=("distance_km", "sum"),
                              minutes=("duration_min", "sum"), arrets=("stops_count", "sum"))
eff["km_par_arret"] = (eff["km"] / eff["arrets"]).round(2)
eff["min_par_arret"] = (eff["minutes"] / eff["arrets"]).round(1)
section("Km et minutes par arrêt (ratio des sommes)", eff[["tournees", "km_par_arret", "min_par_arret"]])

weekly = r.groupby(r["route_date"].dt.to_period("W").astype(str))["org_key"].nunique()
section("Espaces ayant publié, par semaine (8 dernières)", weekly.tail(8).to_frame("espaces"))

# %% [markdown]
# ## 6. Aperçu du volet 1 : ce que coûtent les échecs
#
# Formule de `docs/kpi.md`, hypothèses de `hypotheses/couts.yaml` (valeurs centrales). C'est un
# aperçu : le calcul de référence sera fait dans dbt au jalon 3.

# %%
import yaml

H = yaml.safe_load(Path("hypotheses/couts.yaml").read_text(encoding="utf-8"))
g = H["global"]
per_route = routes.assign(min_stop=routes["duration_min"] / routes["stops_count"],
                          km_stop=routes["distance_km"] / routes["stops_count"])[["route_key", "min_stop", "km_stop"]]
fail = df[df["status"].isin(["absent", "deferred"])].merge(per_route, on="route_key")
hyp = pd.DataFrame({m: {k: v[1] for k, v in H["familles"][f].items() if k != "statut"} for m, f in H["metiers"].items()}).T
fail = fail.join(hyp[["panier_moyen", "taux_perte_produit"]].astype(float), on="metier")
fail["cout"] = (fail["min_stop"] / 60 * g["cout_horaire_livreur"]["valeur"] + fail["km_stop"] * g["cout_km"]["valeur"]
                + g["minutes_gestion_echec"]["valeur"] / 60 * g["cout_horaire_livreur"]["valeur"]
                + fail["panier_moyen"] * fail["taux_perte_produit"])
months = df["route_date"].dt.to_period("M").nunique()
orgs_per_metier = df.groupby("metier")["org_key"].nunique()
cost = fail.groupby("metier").agg(echecs=("stop_key", "size"), cout_unitaire=("cout", "mean"), cout_total=("cout", "sum"))
cost["cout_par_espace_mois"] = cost["cout_total"] / orgs_per_metier / months
cost = cost.sort_values("cout_par_espace_mois", ascending=False).round(1)
section("Coût des échecs par métier (simulé, hypothèses centrales)", cost,
        f"Sur {months} mois simulés. Coût unitaire en euros par échec, coût par espace et par mois en euros. "
        "Les métiers à panier élevé et périssable (traiteur, fleuriste) dominent : ce sont les cibles naturelles de l'offre Pro.")

wtp = feedback.dropna(subset=["prix_max_mensuel"]).groupby("metier")["prix_max_mensuel"].agg(reponses="size", mediane="median")
section("Disposition à payer déclarée (simulé)", wtp,
        "Prix mensuel maximal accepté pour une offre d'alertes. Échantillon petit : à lire comme un ordre de grandeur.")

# %%
out = Path("docs/exploration-simulee.md")
header = ("# Exploration des données simulées\n\n"
          "> Généré par `analyses/01_exploration_simulee.py` sur les données simulées "
          f"(scénario {orgs['scenario_version'].iloc[0]}, du {routes['route_date'].min()} au {routes['route_date'].max()}). "
          "**Toutes les valeurs de ce fichier sont simulées.**\n")
out.write_text(header + "".join(report), encoding="utf-8")
print(f"\nRésumé écrit dans {out}")
