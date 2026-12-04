"""Copie les vues pseudonymisées du produit (schéma analytics de Supabase) dans BigQuery (raw_real).

    python scripts/extract_real.py --project ID_DU_PROJET            # extraire, contrôler, charger
    python scripts/extract_real.py --project ID_DU_PROJET --dry-run  # extraire et contrôler seulement

Connexion à Supabase : variable SUPABASE_ANALYTICS_DSN, une URI PostgreSQL du rôle en lecture
seule analytics_reader (pooler de session). Connexion à BigQuery : identifiants par défaut de Google.

Déroulé, dans cet ordre : tout est extrait et contrôlé avant le premier chargement, pour ne
jamais laisser raw_real à moitié rempli par une extraction fausse.
  1. contrat : chaque vue a exactement les colonnes de contracts/raw_tables.yaml ;
  2. RGPD : les lignes des espaces supprimés et celles de plus de 25 mois sont retirées ;
  3. contrôles : source = 'real', clés au format HMAC (64 caractères hexadécimaux) ;
  4. chargement : chaque table de raw_real est remplacée en entier.

Le dépôt est public, donc les journaux de GitHub Actions aussi : ce script n'affiche que des comptages.
"""

import argparse
import os
import re
import sys
from datetime import UTC, date, datetime
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from scripts.load_simulated import coerce  # noqa: E402
from scripts.raw_ddl import BQ_TYPES, contract, table_columns  # noqa: E402

LOCATION = "europe-west9"
RETENTION_MONTHS = 25
# Colonnes ajoutées par le chargement, absentes des vues du produit.
ADDED_COLUMNS = ("loaded_at", "scenario_version")
KEY_PATTERN = re.compile(r"^[0-9a-f]{64}$")
# Pour chaque table : la colonne qui date la ligne, pour la durée de conservation.
# orgs et drivers sont des instantanés de l'état courant : ils n'expirent pas.
RETENTION_COLUMN = {
    "routes": "route_date",
    "stop_status_history": "changed_at",
    "stop_status": "updated_at",
    "product_events": "created_at",
    "feedback": "created_at",
}


class ExtractionError(Exception):
    pass


def real_schemas() -> dict[str, dict[str, str]]:
    c = contract()
    return {**table_columns(c, "tables"), **table_columns(c, "real_only")}


def view_columns(schemas: dict[str, dict[str, str]]) -> dict[str, list[str]]:
    return {name: [col for col in cols if col not in ADDED_COLUMNS] for name, cols in schemas.items()}


def check_contract(found: dict[str, list[str]], expected: dict[str, list[str]]) -> list[str]:
    """Compare les colonnes des vues du produit au contrat. Renvoie la liste des écarts."""
    errors = []
    for name, cols in expected.items():
        if name not in found:
            errors.append(f"vue analytics.{name} absente")
            continue
        missing = sorted(set(cols) - set(found[name]))
        extra = sorted(set(found[name]) - set(cols))
        if missing:
            errors.append(f"analytics.{name} : colonnes manquantes {missing}")
        if extra:
            errors.append(f"analytics.{name} : colonnes hors contrat {extra}")
    return errors


def apply_privacy_rules(tables: dict[str, pd.DataFrame], today: date) -> dict[str, int]:
    """Retire les espaces supprimés et les lignes de plus de 25 mois. Modifie tables, renvoie les lignes retirées."""
    removed = {name: 0 for name in tables}

    def keep(name: str, mask: pd.Series) -> None:
        removed[name] += int((~mask).sum())
        tables[name] = tables[name][mask].reset_index(drop=True)

    deleted = set(tables["deleted_orgs"]["org_key"].dropna())
    deleted |= set(tables["orgs"].loc[tables["orgs"]["deleted_at"].notna(), "org_key"])
    for name in ("orgs", "drivers", "routes", "product_events", "feedback"):
        keep(name, ~tables[name]["org_key"].isin(deleted))

    cutoff = pd.Timestamp(today, tz="UTC") - pd.DateOffset(months=RETENTION_MONTHS)
    for name, col in RETENTION_COLUMN.items():
        keep(name, ~(pd.to_datetime(tables[name][col], errors="coerce", utc=True) < cutoff))

    # Les arrêts n'ont pas d'espace ni de date : ils suivent leur tournée.
    routes = set(tables["routes"]["route_key"])
    for name in ("stop_facts", "stop_status_history", "stop_status"):
        keep(name, tables[name]["route_key"].isin(routes))
    return removed


def key_columns(cols: list[str]) -> list[str]:
    return [c for c in cols if c.endswith("_key") or c in ("event_id", "feedback_id")]


def validate(tables: dict[str, pd.DataFrame]) -> list[str]:
    """Contrôles avant chargement : marquage réel et format des clés."""
    errors = []
    for name, df in tables.items():
        if not (df["source"] == "real").all():
            errors.append(f"{name} : des lignes ne sont pas marquées source = 'real'")
        for col in key_columns(list(df.columns)):
            bad = df[col].dropna().map(lambda v: not KEY_PATTERN.match(str(v))).sum()
            if bad:
                errors.append(f"{name}.{col} : {bad} clés hors format HMAC")
    return errors


def extract(dsn: str, columns: dict[str, list[str]]) -> dict[str, pd.DataFrame]:
    import psycopg

    tables = {}
    with psycopg.connect(dsn, connect_timeout=30) as conn:
        conn.read_only = True
        conn.execute("set statement_timeout = '5min'")
        rows = conn.execute(
            "select table_name, column_name from information_schema.columns "
            "where table_schema = 'analytics' order by table_name, ordinal_position"
        ).fetchall()
        found: dict[str, list[str]] = {}
        for table, col in rows:
            found.setdefault(table, []).append(col)
        errors = check_contract(found, columns)
        if errors:
            raise ExtractionError("le schéma analytics ne respecte plus le contrat :\n  " + "\n  ".join(errors))
        for name, cols in columns.items():
            select = ", ".join(f'"{c}"' for c in cols)
            cur = conn.execute(f'select {select} from analytics."{name}"')
            tables[name] = pd.DataFrame(cur.fetchall(), columns=cols)
    return tables


def finalize(tables: dict[str, pd.DataFrame], schemas: dict[str, dict[str, str]], loaded_at: datetime) -> dict[str, pd.DataFrame]:
    out = {}
    for name, df in tables.items():
        df = df.copy()
        df["loaded_at"] = loaded_at
        df["scenario_version"] = None
        out[name] = coerce(df[list(schemas[name])], schemas[name])
    return out


def load(tables: dict[str, pd.DataFrame], schemas: dict[str, dict[str, str]], project: str, dataset: str) -> None:
    from google.cloud import bigquery

    client = bigquery.Client(project=project, location=LOCATION)
    for name, df in tables.items():
        cols = schemas[name]
        client.load_table_from_dataframe(
            df,
            f"{project}.{dataset}.{name}",
            job_config=bigquery.LoadJobConfig(
                schema=[bigquery.SchemaField(col, BQ_TYPES[typ]) for col, typ in cols.items()],
                write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
            ),
        ).result()


def report(extracted: dict[str, int], removed: dict[str, int], loaded: bool) -> str:
    lines = ["| Table | Extraites | Retirées | Chargées |", "| --- | ---: | ---: | ---: |"]
    for name, n in extracted.items():
        kept = f"{n - removed[name]}" if loaded else "(essai)"
        lines.append(f"| {name} | {n} | {removed[name]} | {kept} |")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--project", default=os.environ.get("GCP_PROJECT_ID"))
    p.add_argument("--dataset", default="raw_real")
    p.add_argument("--dry-run", action="store_true", help="extraire et contrôler sans charger")
    a = p.parse_args(argv)

    dsn = os.environ.get("SUPABASE_ANALYTICS_DSN")
    if not dsn:
        print("ERREUR : variable SUPABASE_ANALYTICS_DSN absente", file=sys.stderr)
        return 1
    if not a.dry_run and not a.project:
        print("ERREUR : --project ou GCP_PROJECT_ID requis", file=sys.stderr)
        return 1

    schemas = real_schemas()
    try:
        tables = extract(dsn, view_columns(schemas))
    except ExtractionError as e:
        print(f"ERREUR : {e}", file=sys.stderr)
        return 1
    extracted = {name: len(df) for name, df in tables.items()}
    removed = apply_privacy_rules(tables, datetime.now(UTC).date())
    errors = validate(tables)
    if errors:
        print("ERREUR : contrôles avant chargement :\n  " + "\n  ".join(errors), file=sys.stderr)
        return 1

    tables = finalize(tables, schemas, datetime.now(UTC))
    if not a.dry_run:
        load(tables, schemas, a.project, a.dataset)

    summary = report(extracted, removed, loaded=not a.dry_run)
    print(summary)
    if path := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(path, "a", encoding="utf-8") as f:
            f.write(f"## Extraction du réel\n\n{summary}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
