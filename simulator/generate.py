"""Point d'entrée du simulateur : génère une plage de jours et écrit les tables brutes.

Exemples :
    python -m simulator --start 2026-11-23 --end 2026-11-29 --out data/sample_simulated --format csv
    python -m simulator --day yesterday --out /tmp/sim --format parquet
"""

import argparse
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path

import pandas as pd
import yaml

from .day import PARIS, generate_day
from .population import Population, build_population

SCENARIO = Path(__file__).with_name("scenario.yaml")
CONTRACT = Path(__file__).parent.parent / "contracts" / "raw_tables.yaml"
DAILY_TABLES = ("routes", "stop_facts", "stop_status_history", "product_events", "feedback", "feedback_labels")


def load_scenario(path: Path = SCENARIO) -> dict:
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


def load_contract(path: Path = CONTRACT) -> dict[str, list[str]]:
    """Colonnes attendues de chaque table, dans l'ordre du contrat, colonnes communes à la fin."""
    with open(path, encoding="utf-8") as f:
        c = yaml.safe_load(f)
    common = list(c["common_columns"])
    tables = {**c["tables"], **c["simulated_only"]}
    return {name: list(t["columns"]) + common for name, t in tables.items()}


def _ts(d: date) -> datetime:
    return datetime.combine(d, time(9, 0), tzinfo=PARIS).astimezone(timezone.utc)


def snapshot(pop: Population, d: date) -> dict[str, pd.DataFrame]:
    """État des espaces et des livreurs à la fin du jour d, comme l'extraction réelle quotidienne."""
    orgs = pop.orgs[pop.orgs["created_at"] <= d].copy()
    orgs["deleted_at"] = orgs["deleted_at"].map(lambda x: _ts(x) if x is not None and not pd.isna(x) and x <= d else None)
    orgs["created_at"] = orgs["created_at"].map(_ts)
    drivers = pop.drivers[pop.drivers["org_key"].isin(orgs["org_key"])].copy()
    drivers["created_at"] = drivers["created_at"].map(_ts)
    public = lambda df: df[[c for c in df.columns if not c.startswith("h_")]]
    return {"orgs": public(orgs), "drivers": public(drivers)}


def generate(cfg: dict, start: date, end: date) -> dict[str, pd.DataFrame]:
    pop = build_population(cfg)
    rows: dict[str, list[dict]] = {t: [] for t in DAILY_TABLES}
    d = start
    while d <= end:
        for table, day_rows in generate_day(cfg, pop, d).items():
            rows[table].extend(day_rows)
        d += timedelta(days=1)

    tables = {t: pd.DataFrame(r) for t, r in rows.items()}
    tables.update(snapshot(pop, end))
    loaded_at = datetime.combine(end + timedelta(days=1), time(3, 0), tzinfo=timezone.utc)
    contract = load_contract()
    for name, df in tables.items():
        df["source"] = "simulated"
        df["loaded_at"] = loaded_at
        df["scenario_version"] = cfg["version"]
        tables[name] = df.reindex(columns=contract[name])
    return tables


def write(tables: dict[str, pd.DataFrame], out: Path, start: date, end: date, fmt: str) -> list[Path]:
    out.mkdir(parents=True, exist_ok=True)
    paths = []
    for name, df in tables.items():
        path = out / f"sim_{name}_{start:%Y%m%d}_{end:%Y%m%d}.{fmt}"
        if fmt == "csv":
            df.to_csv(path, index=False)
        else:
            df.to_parquet(path, index=False)
        paths.append(path)
    return paths


def main(argv: list[str] | None = None) -> None:
    p = argparse.ArgumentParser(description="Simulateur de données MPT Analytics")
    p.add_argument("--start", type=date.fromisoformat)
    p.add_argument("--end", type=date.fromisoformat)
    p.add_argument("--day", help="un seul jour : AAAA-MM-JJ ou « yesterday »")
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--format", choices=["csv", "parquet"], default="parquet")
    p.add_argument("--scenario", type=Path, default=SCENARIO)
    a = p.parse_args(argv)

    if a.day:
        day = date.today() - timedelta(days=1) if a.day == "yesterday" else date.fromisoformat(a.day)
        start = end = day
    elif a.start and a.end:
        start, end = a.start, a.end
    else:
        p.error("indiquer --day, ou --start et --end")
    if start > end:
        p.error("--start doit précéder --end")

    tables = generate(load_scenario(a.scenario), start, end)
    for path in write(tables, a.out, start, end, a.format):
        print(f"{path}  ({len(tables[path.stem.split('_', 1)[1].rsplit('_', 2)[0]]):,} lignes)")


if __name__ == "__main__":
    main()
