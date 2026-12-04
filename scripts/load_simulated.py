"""Génère une période simulée et la charge dans BigQuery (dataset raw_simulated).

Chaque table est remplacée en entier : la graine du simulateur est fixe, donc relancer le
chargement sur la même période redonne exactement les mêmes lignes.

    python scripts/load_simulated.py --project ID_DU_PROJET --start 2026-01-01 --end 2026-12-02

Authentification : identifiants par défaut de Google (gcloud auth application-default login,
ou variable GOOGLE_APPLICATION_CREDENTIALS vers la clé d'un compte de service).
"""

import argparse
import sys
from datetime import date, timedelta
from pathlib import Path

import pandas as pd
from google.cloud import bigquery

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from scripts.raw_ddl import BQ_TYPES, contract, table_columns  # noqa: E402
from simulator.generate import generate, load_scenario  # noqa: E402

LOCATION = "europe-west9"


def coerce(df: pd.DataFrame, cols: dict[str, str]) -> pd.DataFrame:
    """Aligne les types pandas sur le contrat (entiers nullables, booléens, dates)."""
    df = df.copy()
    for col, typ in cols.items():
        s = df[col]
        if typ == "int":
            df[col] = pd.to_numeric(s, errors="coerce").astype("Int64")
        elif typ == "float":
            df[col] = pd.to_numeric(s, errors="coerce").astype("float64")
        elif typ == "bool":
            df[col] = s.map(lambda v: None if v is None or pd.isna(v) else bool(v)).astype("boolean")
        elif typ == "date":
            df[col] = pd.to_datetime(s, errors="coerce").dt.date
        elif typ == "timestamp":
            df[col] = pd.to_datetime(s, errors="coerce", utc=True)
        else:
            df[col] = s.map(lambda v: None if v is None or (not isinstance(v, str) and pd.isna(v)) else str(v)).astype("object")
    return df


def main(argv: list[str] | None = None) -> None:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--project", required=True)
    p.add_argument("--dataset", default="raw_simulated")
    p.add_argument("--start", type=date.fromisoformat, default=date(2026, 1, 1))
    p.add_argument("--end", type=date.fromisoformat, default=date.today() - timedelta(days=1))
    a = p.parse_args(argv)

    c = contract()
    schemas = {**table_columns(c, "tables"), **table_columns(c, "simulated_only")}
    print(f"Simulation du {a.start} au {a.end}…")
    tables = generate(load_scenario(), a.start, a.end)

    client = bigquery.Client(project=a.project, location=LOCATION)
    for name, df in tables.items():
        cols = schemas[name]
        job = client.load_table_from_dataframe(
            coerce(df, cols),
            f"{a.project}.{a.dataset}.{name}",
            job_config=bigquery.LoadJobConfig(
                schema=[bigquery.SchemaField(col, BQ_TYPES[typ]) for col, typ in cols.items()],
                write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
            ),
        )
        job.result()
        print(f"{a.dataset}.{name} : {len(df):,} lignes")


if __name__ == "__main__":
    main()
