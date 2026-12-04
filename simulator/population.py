"""Population simulée : espaces, livreurs et appareils sans compte.

La population est entièrement déterminée par la graine du scénario : générer le 3 mars puis le
4 mars, ou les deux d'un coup, donne exactement les mêmes espaces. Les colonnes dont le nom
commence par « h_ » sont cachées : elles pilotent la simulation mais ne sont jamais exportées.
"""

from dataclasses import dataclass
from datetime import date, timedelta

import numpy as np
import pandas as pd


@dataclass
class Population:
    orgs: pd.DataFrame
    drivers: pd.DataFrame
    devices: pd.DataFrame


def _dates_between(rng: np.random.Generator, start: date, end: date, n: int) -> list[date]:
    span = (end - start).days
    return sorted(start + timedelta(days=int(x)) for x in rng.integers(0, span + 1, size=n))


def _lifetime_days(rng: np.random.Generator, weekly_churn: float) -> int:
    """Durée de vie en jours : nombre de semaines tiré d'une loi géométrique."""
    return int(rng.geometric(weekly_churn)) * 7 - int(rng.integers(0, 7))


def build_population(cfg: dict) -> Population:
    rng = np.random.default_rng(cfg["seed"])
    pop = cfg["population"]
    life = cfg["lifecycle"]
    start, end = date.fromisoformat(pop["start"]), date.fromisoformat(pop["end"])

    metiers = list(cfg["metiers"])
    weights = np.array([cfg["metiers"][m]["weight"] for m in metiers], dtype=float)
    vehicles = list(cfg["vehicles"])
    v_weights = np.array([cfg["vehicles"][v]["weight"] for v in vehicles], dtype=float)

    orgs, drivers = [], []
    for i, created in enumerate(_dates_between(rng, start, end, pop["orgs"]), start=1):
        org_key = f"sim_org_{i:04d}"
        metier = str(rng.choice(metiers, p=weights / weights.sum()))
        m = cfg["metiers"][metier]
        n_drivers = int(rng.integers(m["drivers"][0], m["drivers"][1] + 1))
        uses_team = n_drivers >= 2 and rng.random() < life["team_rate"]

        activated = rng.random() < life["activation_rate"]
        activation = created + timedelta(days=int(np.ceil(rng.exponential(life["activation_delay_days"]))))
        churn_rate = life["weekly_churn_team"] if uses_team else life["weekly_churn"]
        churn = activation + timedelta(days=_lifetime_days(rng, churn_rate))
        deleted = churn + timedelta(days=30) if rng.random() < 0.2 else None

        orgs.append({
            "org_key": org_key,
            "metier": metier,
            "plan": "free",
            "working_days": ",".join(str(d) for d in m["days"]),
            "created_at": created,
            "deleted_at": deleted,
            "h_n_drivers": n_drivers,
            "h_uses_team": uses_team,
            "h_activated": activated,
            "h_activation_date": activation,
            "h_churn_date": churn,
            "h_tracks_status": rng.random() < life["status_tracking_rate"],
        })

        h, mnt = map(int, m["start"].split(":"))
        for j in range(1, n_drivers + 1):
            drivers.append({
                "driver_key": f"sim_drv_{i:04d}_{j:02d}",
                "org_key": org_key,
                "vehicle_type": str(rng.choice(vehicles, p=v_weights / v_weights.sum())),
                "work_start_time": f"{h:02d}:{mnt:02d}",
                "work_end_time": f"{(h + 8) % 24:02d}:{mnt:02d}",
                "has_email": bool(rng.random() < 0.6),
                "has_phone": bool(rng.random() < 0.5),
                "is_active": True,
                "created_at": created,
            })

    anon = cfg["anonymous"]
    devices = []
    for i, created in enumerate(_dates_between(rng, start, end, pop["devices"]), start=1):
        devices.append({
            "device_key": f"sim_dev_{i:05d}",
            "h_created": created,
            "h_churn": created + timedelta(days=_lifetime_days(rng, anon["weekly_churn"])),
            "h_consented": bool(rng.random() < pop["device_consent_rate"]),
        })

    return Population(pd.DataFrame(orgs), pd.DataFrame(drivers), pd.DataFrame(devices))
