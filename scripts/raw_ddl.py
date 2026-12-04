"""Génère le SQL de création des tables brutes BigQuery à partir de contracts/raw_tables.yaml.

    python scripts/raw_ddl.py          # écrit scripts/sql/raw_tables.sql
    python scripts/raw_ddl.py --check  # échoue si le fichier ne correspond plus au contrat (CI)

Le fichier généré contient un marqueur __PROJECT__, remplacé par bq_setup.sh. Les tables
réelles et simulées ont exactement les mêmes colonnes, dans le même ordre : les modèles staging
les réunissent par UNION ALL.
"""

import argparse
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "scripts" / "sql" / "raw_tables.sql"
BQ_TYPES = {"string": "STRING", "timestamp": "TIMESTAMP", "date": "DATE", "int": "INT64", "float": "FLOAT64", "bool": "BOOL"}


def contract() -> dict:
    return yaml.safe_load((ROOT / "contracts" / "raw_tables.yaml").read_text(encoding="utf-8"))


def table_columns(c: dict, group: str) -> dict[str, dict[str, str]]:
    return {name: {**t["columns"], **c["common_columns"]} for name, t in c[group].items()}


def ddl(dataset: str, name: str, cols: dict[str, str], description: str) -> str:
    body = ",\n".join(f"  {col} {BQ_TYPES[typ]}" for col, typ in cols.items())
    return (f"CREATE TABLE IF NOT EXISTS `__PROJECT__.{dataset}.{name}` (\n{body}\n)\n"
            f"OPTIONS (description = \"{description}\");\n")


def render() -> str:
    c = contract()
    parts = ["-- Généré par scripts/raw_ddl.py depuis contracts/raw_tables.yaml : ne pas modifier à la main.\n"]
    for name, cols in table_columns(c, "tables").items():
        grain = c["tables"][name]["grain"]
        parts.append(ddl("raw_real", name, cols, f"Réel. Grain : {grain}"))
        parts.append(ddl("raw_simulated", name, cols, f"Simulé. Grain : {grain}"))
    for name, cols in table_columns(c, "real_only").items():
        parts.append(ddl("raw_real", name, cols, f"Réel. Grain : {c['real_only'][name]['grain']}"))
    for name, cols in table_columns(c, "simulated_only").items():
        parts.append(ddl("raw_simulated", name, cols, f"Simulé. Grain : {c['simulated_only'][name]['grain']}"))
    return "\n".join(parts)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--check", action="store_true")
    a = p.parse_args(argv)
    sql = render()
    if a.check:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != sql:
            print("ERREUR : scripts/sql/raw_tables.sql ne correspond plus au contrat : lancer python scripts/raw_ddl.py", file=sys.stderr)
            return 1
        return 0
    OUT.write_text(sql, encoding="utf-8")
    print(f"écrit {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
