"""Génération d'une journée simulée : tournées, arrêts, statuts, événements, retours.

Chaque journée a sa propre graine, dérivée de la graine du scénario et de la date : une journée
donne toujours le même résultat, qu'on la génère seule ou dans une plage.
"""

import json
import math
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

import numpy as np

from .calendar_fr import seasonality_factor
from .feedback_texts import FREQUENCES, FREQUENCES_WEIGHTS, OUTILS, OUTILS_WEIGHTS, TEXTS
from .population import Population

PARIS = ZoneInfo("Europe/Paris")
ENGINE_VERSION = "1.4.0"


def _hhmm(minutes: float) -> str:
    m = int(round(minutes)) % (24 * 60)
    return f"{m // 60:02d}:{m % 60:02d}"


def _minutes(hhmm: str) -> int:
    h, m = map(int, hhmm.split(":"))
    return h * 60 + m


def _paris_to_utc(d: date, minutes: float) -> datetime:
    local = datetime.combine(d, time(0, 0), tzinfo=PARIS) + timedelta(minutes=float(minutes))
    return local.astimezone(timezone.utc)


def _sigmoid(x: float) -> float:
    return 1.0 / (1.0 + math.exp(-x))


def absence_logit(cfg: dict, metier: str, d: date, arrival_min: float, has_window: bool,
                  planned_late: bool, rank: int) -> float:
    """Logit du risque d'absence au premier passage. C'est la formule « vraie » du scénario."""
    a = cfg["absence"]
    x = a["base_logit"] + cfg["metiers"][metier]["absence_logit"]
    for s in a["slots"]:
        if _minutes(s["from"]) <= arrival_min < _minutes(s["to"]):
            x += s["logit"]
    x += a["weekday"].get(d.isoweekday(), 0.0)
    if not has_window:
        x += a["no_window_logit"]
    elif planned_late:
        x += a["planned_late_logit"]
    x += a["rank_logit_per_10"] * (rank / 10)
    return x


def _active_orgs(pop: Population, d: date, rng: np.random.Generator, cfg: dict):
    o = pop.orgs
    alive = (
        o["h_activated"]
        & (o["h_activation_date"] <= d)
        & (o["h_churn_date"] > d)
        & (o["deleted_at"].isna() | (o["deleted_at"] > d))
    )
    working = o["working_days"].map(lambda s: str(d.isoweekday()) in s.split(","))
    candidates = o[alive & working]
    draws = rng.random(len(candidates))
    return candidates[draws < cfg["lifecycle"]["day_activity"]]


def _window(rng, cfg, arrival: float) -> tuple[str | None, str | None, bool]:
    width = int(rng.choice([60, 120, 180]))
    if rng.random() < cfg["absence"]["planned_late_rate"]:
        tw_end = math.floor((arrival - rng.uniform(5, 40)) / 30) * 30
        tw_start = tw_end - width
    else:
        tw_start = math.floor((arrival - rng.uniform(0, width - 10)) / 30) * 30
        tw_end = tw_start + width
    return _hhmm(tw_start), _hhmm(tw_end), arrival > tw_end


def generate_day(cfg: dict, pop: Population, d: date) -> dict[str, list[dict]]:
    rng = np.random.default_rng([cfg["seed"], d.toordinal()])
    life, ab = cfg["lifecycle"], cfg["absence"]
    out: dict[str, list[dict]] = {k: [] for k in (
        "routes", "stop_facts", "stop_status_history", "product_events", "feedback", "feedback_labels")}
    vehicles = cfg["vehicles"]
    evt_n = 0

    def event(org_key, device_key, name, props, at):
        nonlocal evt_n
        evt_n += 1
        out["product_events"].append({
            "event_id": f"sim_evt_{d:%Y%m%d}_{evt_n:06d}",
            "org_key": org_key,
            "device_key": device_key,
            "event": name,
            "props": json.dumps(props, ensure_ascii=False),
            "created_at": at,
        })

    drivers_by_org = pop.drivers.groupby("org_key")
    for org in _active_orgs(pop, d, rng, cfg).itertuples():
        m = cfg["metiers"][org.metier]
        factor = seasonality_factor(org.metier, d, cfg["seasonality"])
        org_drivers = drivers_by_org.get_group(org.org_key)
        present = org_drivers[rng.random(len(org_drivers)) < life["driver_day_presence"]]
        if present.empty:
            continue

        publish_min = -6 * 60 + rng.normal(0, 60)  # la veille vers 18 h
        org_stops = 0
        org_km = 0.0
        for drv in present.itertuples():
            n = max(1, int(round(rng.integers(m["stops"][0], m["stops"][1] + 1) * factor)))
            speed = vehicles[drv.vehicle_type]["speed_kmh"]
            start = _minutes(m["start"]) + rng.normal(0, 15)
            route_key = f"sim_route_{d:%Y%m%d}_{drv.driver_key[8:]}"
            t, km = start, 0.0
            for rank in range(1, n + 1):
                travel = rng.gamma(2.0, m["travel_min"] / 2) * (1.8 if rank == 1 else 1.0)
                t += travel
                km += travel / 60 * speed
                arrival = t
                t += life["service_min"]

                has_window = rng.random() < m["tw_rate"]
                tw_start, tw_end, late = _window(rng, cfg, arrival) if has_window else (None, None, False)
                is_redelivery = rng.random() < 0.03
                stop_key = f"{route_key.replace('sim_route_', 'sim_stop_')}_{rank:03d}"
                out["stop_facts"].append({
                    "stop_key": stop_key,
                    "route_key": route_key,
                    "stop_rank": rank,
                    "planned_arrival": _hhmm(arrival),
                    "tw_start": tw_start,
                    "tw_end": tw_end,
                    "is_planned_late": late,
                    "travel_min_from_prev": round(travel, 1),
                    "geocode_approximate": bool(rng.random() < 0.05),
                    "is_redelivery": is_redelivery,
                    "redelivery_reason": str(rng.choice(["absent", "deferred"])) if is_redelivery else None,
                })

                if not org.h_tracks_status or rng.random() > 0.92:
                    continue
                p_abs = _sigmoid(absence_logit(cfg, org.metier, d, arrival, has_window, late, rank))
                u = rng.random()
                status = "deferred" if u < ab["deferred_rate"] else "absent" if u < ab["deferred_rate"] + p_abs else "delivered"
                seen = arrival + rng.normal(5, 10)
                out["stop_status_history"].append({
                    "stop_key": stop_key, "route_key": route_key, "status": status,
                    "changed_at": _paris_to_utc(d, seen)})
                if status == "absent" and rng.random() < ab["same_day_retry_rate"]:
                    out["stop_status_history"].append({
                        "stop_key": stop_key, "route_key": route_key, "status": "delivered",
                        "changed_at": _paris_to_utc(d, seen + rng.uniform(60, 240))})

            km += 1.5 * m["travel_min"] / 60 * speed  # retour au dépôt
            duration = (t - start) + 1.5 * m["travel_min"]
            out["routes"].append({
                "route_key": route_key,
                "org_key": org.org_key,
                "driver_key": drv.driver_key,
                "route_date": d,
                "stops_count": n,
                "distance_km": round(km, 2),
                "duration_min": int(round(duration)),
                "published_at": _paris_to_utc(d, publish_min),
            })
            org_stops += n
            org_km += km
            if rng.random() < (0.8 if org.h_tracks_status else 0.35):
                event(org.org_key, None, "portal_opened", {"first_visit": False},
                      _paris_to_utc(d, start - rng.uniform(10, 40)))

        for k in range(int(rng.integers(1, 4))):
            unplanned = int(rng.binomial(org_stops, 0.01))
            event(org.org_key, None, "route_optimized", {
                "stops": org_stops, "drivers": len(present), "idle_drivers": 0, "unplanned": unplanned,
                "km": round(org_km, 1), "ms": int(org_km * 60_000 / 25), "compute_ms": int(rng.gamma(2, 400 + 20 * org_stops)),
                "tier": 1 if org_stops < 40 else 2, "requests": len(present) + 1, "cached": bool(k > 0),
                "engine": ENGINE_VERSION,
            }, _paris_to_utc(d, publish_min - 20 + 5 * k))
        event(org.org_key, None, "plan_published",
              {"drivers_count": len(present), "stops_count": org_stops, "channels": ["email"]},
              _paris_to_utc(d, publish_min))
        if org.h_uses_team and rng.random() < 0.5:
            event(org.org_key, None, "team_feature_used",
                  {"feature": str(rng.choice(["pilotage", "roles", "planning_partage"]))},
                  _paris_to_utc(d, publish_min - 30))

        if rng.random() < cfg["feedback"]["daily_rate_per_org"]:
            _feedback(cfg, rng, out, org, d, publish_min)

    _anonymous(cfg, pop, rng, d, event)
    _anomalies(cfg, rng, out)
    return out


def _feedback(cfg, rng, out, org, d, publish_min):
    fid = f"sim_fb_{d:%Y%m%d}_{org.org_key[8:]}"
    base = 4.1 if org.h_uses_team else 3.8
    rating = lambda: int(np.clip(round(rng.normal(base, 0.8)), 1, 5))
    row = {
        "feedback_id": fid, "org_key": org.org_key, "metier": org.metier,
        "outil_precedent": str(rng.choice(OUTILS, p=OUTILS_WEIGHTS)),
        "frequence": str(rng.choice(FREQUENCES, p=FREQUENCES_WEIGHTS)),
        "rating_global": rating(), "rating_optim": rating(), "rating_ui": rating(), "rating_geocoding": rating(),
        "comment_optim": None, "comment_ui": None, "manque": None,
        "panier_moyen_tranche": None, "prix_max_mensuel": None,
        "created_at": _paris_to_utc(d, publish_min + 15),
    }
    fb = cfg["feedback"]
    if rng.random() < fb["answer_rate"]:
        basket = fb["basket_eur"][org.metier] * rng.lognormal(0, 0.3)
        row["panier_moyen_tranche"] = _basket_bracket(basket)
        mu = fb["wtp_eur"][org.metier] + fb["wtp_per_extra_driver"] * (org.h_n_drivers - 1)
        wish = rng.normal(mu, fb["wtp_sd"])
        row["prix_max_mensuel"] = max(o for o in fb["wtp_options"] if o <= max(wish, 0))
    if rng.random() < cfg["feedback"]["text_rate"]:
        for field, topics in TEXTS.items():
            if rng.random() < 0.5:
                continue
            topic = str(rng.choice(list(topics)))
            text, sentiment = topics[topic][int(rng.integers(len(topics[topic])))]
            row[field] = text
            out["feedback_labels"].append({"feedback_id": fid, "field": field, "topic": topic, "sentiment": sentiment})
    out["feedback"].append(row)


def _basket_bracket(eur: float) -> str:
    if eur <= 0:
        return "0"
    for limit, label in ((20, "<20"), (50, "20-50"), (100, "50-100")):
        if eur < limit:
            return label
    return ">100"


def _anonymous(cfg, pop, rng, d, event):
    dev = pop.devices
    active = dev[(dev["h_created"] <= d) & (dev["h_churn"] > d)]
    rate = cfg["anonymous"]["daily_sessions_per_100_devices"] / 100
    for row in active[rng.random(len(active)) < rate].itertuples():
        stops = int(rng.integers(5, 40))
        event(None, row.device_key if row.h_consented else None, "route_optimized", {
            "stops": stops, "drivers": int(rng.integers(1, 3)), "idle_drivers": 0,
            "unplanned": int(rng.binomial(stops, 0.02)), "km": round(stops * rng.uniform(1.0, 3.0), 1),
            "ms": int(stops * 600_000), "compute_ms": int(rng.gamma(2, 400 + 20 * stops)),
            "tier": 1, "requests": 2, "cached": False, "engine": ENGINE_VERSION,
        }, _paris_to_utc(d, rng.uniform(7 * 60, 21 * 60)))


def _anomalies(cfg, rng, out):
    q = cfg["quality_anomalies"]
    hist = out["stop_status_history"]
    dupes = [dict(r) for r in hist if rng.random() < q["duplicate_status_rate"]]
    orphans = [dict(r, route_key="sim_route_orphan", stop_key="sim_stop_orphan")
               for r in hist if rng.random() < q["orphan_status_rate"]]
    hist.extend(dupes + orphans)
