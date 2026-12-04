"""Génère les seeds dbt à partir des sources versionnées, pour qu'il n'y ait qu'une source de vérité.

- hypotheses/couts.yaml  → dbt/seeds/hyp_global.csv, hyp_familles.csv, hyp_metiers.csv
- simulator/calendar_fr  → dbt/seeds/cal_evenements.csv (jours fériés et fêtes commerciales)

    python scripts/build_seeds.py          # écrit les CSV
    python scripts/build_seeds.py --check  # échoue si un CSV ne correspond plus à sa source (CI)
"""

import argparse
import csv
import io
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from simulator.calendar_fr import fete_des_meres, jours_feries, saint_valentin  # noqa: E402

SEEDS = ROOT / "dbt" / "seeds"
YEARS = range(2025, 2030)


def _csv(header: list[str], rows: list[list]) -> str:
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(header)
    w.writerows(rows)
    return buf.getvalue()


def hypotheses(h: dict) -> dict[str, str]:
    version = h["version"]
    glob = [[name, v["valeur"], v["bas"], v["haut"], v.get("unite", ""), v["statut"], version]
            for name, v in h["global"].items()]
    glob += [[f"alerte_{name}", v["valeur"], v["bas"], v["haut"], v.get("unite", ""), v["statut"], version]
             for name, v in h["alerte"].items()]
    params = ("panier_moyen", "taux_perte_produit", "taux_reprogrammation")
    fam_header = ["famille"] + [f"{p}{s}" for p in params for s in ("_bas", "", "_haut")] + ["statut", "hypotheses_version"]
    fam = [[name] + [x for p in params for x in v[p]] + [v["statut"], version] for name, v in h["familles"].items()]
    met = [[m, f, version] for m, f in h["metiers"].items()]
    return {
        "hyp_global.csv": _csv(["parametre", "valeur", "bas", "haut", "unite", "statut", "hypotheses_version"], glob),
        "hyp_familles.csv": _csv(fam_header, fam),
        "hyp_metiers.csv": _csv(["metier", "famille", "hypotheses_version"], met),
    }


def calendar() -> dict[str, str]:
    rows = []
    for y in YEARS:
        rows += [[d.isoformat(), label, "ferie"] for d, label in jours_feries(y).items()]
        rows += [[saint_valentin(y).isoformat(), "Saint-Valentin", "commercial"],
                 [fete_des_meres(y).isoformat(), "Fête des mères", "commercial"]]
    rows.sort()
    return {"cal_evenements.csv": _csv(["event_date", "libelle", "type"], rows)}


def expected() -> dict[str, str]:
    h = yaml.safe_load((ROOT / "hypotheses" / "couts.yaml").read_text(encoding="utf-8"))
    return {**hypotheses(h), **calendar()}


def check_hypotheses(h: dict) -> list[str]:
    errors = []
    for name, v in {**h["global"], **h["alerte"]}.items():
        if not v["bas"] <= v["valeur"] <= v["haut"]:
            errors.append(f"{name} : bas ≤ valeur ≤ haut non respecté")
    for fam, v in h["familles"].items():
        for p in ("panier_moyen", "taux_perte_produit", "taux_reprogrammation"):
            lo, mid, hi = v[p]
            if not lo <= mid <= hi:
                errors.append(f"{fam}.{p} : bas ≤ central ≤ haut non respecté")
            if p != "panier_moyen" and not 0 <= lo <= hi <= 1:
                errors.append(f"{fam}.{p} : un taux est entre 0 et 1")
    for m, f in h["metiers"].items():
        if f not in h["familles"]:
            errors.append(f"métier {m} : famille {f} inconnue")
    return errors


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--check", action="store_true")
    a = p.parse_args(argv)
    h = yaml.safe_load((ROOT / "hypotheses" / "couts.yaml").read_text(encoding="utf-8"))
    errors = check_hypotheses(h)
    for name, content in expected().items():
        path = SEEDS / name
        if a.check:
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                errors.append(f"{path.relative_to(ROOT)} ne correspond plus à sa source : lancer python scripts/build_seeds.py")
        else:
            path.write_text(content, encoding="utf-8")
            print(f"écrit {path.relative_to(ROOT)}")
    for e in errors:
        print(f"ERREUR : {e}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
