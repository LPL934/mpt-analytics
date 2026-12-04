"""Tests de l'extraction du réel, sans Supabase ni BigQuery : contrat, règles RGPD, contrôles."""

from datetime import UTC, date, datetime

import pandas as pd

from scripts.extract_real import (
    apply_privacy_rules,
    check_contract,
    finalize,
    real_schemas,
    validate,
    view_columns,
)

TODAY = date(2026, 12, 4)
OLD = datetime(2024, 10, 1, tzinfo=UTC)  # plus de 25 mois avant TODAY
RECENT = datetime(2026, 12, 1, tzinfo=UTC)


def k(label: str) -> str:
    """Fausse clé HMAC : 64 caractères hexadécimaux, déterministe."""
    return (label.encode().hex() * 64)[:64]


def empty_tables() -> dict[str, pd.DataFrame]:
    return {name: pd.DataFrame(columns=cols) for name, cols in view_columns(real_schemas()).items()}


def make_tables() -> dict[str, pd.DataFrame]:
    t = empty_tables()

    def rows(name, *records):
        cols = t[name].columns
        t[name] = pd.DataFrame([{c: r.get(c) for c in cols} for r in records], columns=cols)

    rows("orgs",
         {"org_key": k("a"), "created_at": OLD, "source": "real"},
         {"org_key": k("b"), "created_at": OLD, "deleted_at": RECENT, "source": "real"},
         {"org_key": k("c"), "created_at": OLD, "source": "real"})
    rows("deleted_orgs", {"org_key": k("c"), "deleted_at": RECENT, "source": "real"})
    rows("drivers",
         {"driver_key": k("d1"), "org_key": k("a"), "source": "real"},
         {"driver_key": k("d2"), "org_key": k("b"), "source": "real"})
    rows("routes",
         {"route_key": k("r1"), "org_key": k("a"), "route_date": date(2026, 12, 1), "source": "real"},
         {"route_key": k("r2"), "org_key": k("a"), "route_date": date(2024, 10, 1), "source": "real"},
         {"route_key": k("r3"), "org_key": k("c"), "route_date": date(2026, 12, 1), "source": "real"})
    for name, extra in (("stop_facts", {}), ("stop_status_history", {"changed_at": RECENT}), ("stop_status", {"updated_at": RECENT})):
        rows(name, *({"stop_key": k(f"s{r}"), "route_key": k(f"r{r}"), "source": "real", **extra} for r in (1, 2, 3)))
    rows("product_events",
         {"event_id": k("e1"), "org_key": None, "created_at": RECENT, "source": "real"},
         {"event_id": k("e2"), "org_key": k("b"), "created_at": RECENT, "source": "real"},
         {"event_id": k("e3"), "org_key": None, "created_at": OLD, "source": "real"})
    rows("feedback",
         {"feedback_id": k("f1"), "org_key": None, "created_at": RECENT, "source": "real"},
         {"feedback_id": k("f2"), "org_key": k("c"), "created_at": RECENT, "source": "real"})
    return t


def test_contract_covers_every_real_table():
    assert set(view_columns(real_schemas())) == {
        "orgs", "drivers", "routes", "stop_facts", "stop_status_history", "product_events", "feedback",
        "stop_status", "deleted_orgs",
    }


def test_view_columns_exclude_load_metadata_but_keep_source():
    for cols in view_columns(real_schemas()).values():
        assert "source" in cols
        assert "loaded_at" not in cols and "scenario_version" not in cols


def test_check_contract_accepts_exact_views():
    expected = view_columns(real_schemas())
    assert check_contract({n: list(reversed(c)) for n, c in expected.items()}, expected) == []


def test_check_contract_reports_missing_extra_and_absent_views():
    expected = view_columns(real_schemas())
    found = {n: list(c) for n, c in expected.items()}
    del found["feedback"]
    found["orgs"].remove("metier")
    found["drivers"].append("email")
    errors = check_contract(found, expected)
    assert len(errors) == 3
    assert any("feedback absente" in e for e in errors)
    assert any("manquantes ['metier']" in e for e in errors)
    assert any("hors contrat ['email']" in e for e in errors)


def test_deleted_orgs_are_purged_everywhere():
    t = make_tables()
    apply_privacy_rules(t, TODAY)
    # b est marqué supprimé dans orgs, c figure dans deleted_orgs : les deux disparaissent.
    assert list(t["orgs"]["org_key"]) == [k("a")]
    assert list(t["drivers"]["driver_key"]) == [k("d1")]
    assert k("r3") not in set(t["routes"]["route_key"])
    assert list(t["feedback"]["feedback_id"]) == [k("f1")]
    assert k("e2") not in set(t["product_events"]["event_id"])


def test_rows_older_than_retention_are_purged_with_their_stops():
    t = make_tables()
    removed = apply_privacy_rules(t, TODAY)
    assert list(t["routes"]["route_key"]) == [k("r1")]
    for name in ("stop_facts", "stop_status_history", "stop_status"):
        assert list(t[name]["route_key"]) == [k("r1")]
        assert removed[name] == 2
    assert list(t["product_events"]["event_id"]) == [k("e1")]
    assert removed["routes"] == 2


def test_null_dates_are_kept():
    t = make_tables()
    t["feedback"].loc[0, "created_at"] = None
    apply_privacy_rules(t, TODAY)
    assert k("f1") in set(t["feedback"]["feedback_id"])


def test_validate_accepts_clean_tables():
    t = make_tables()
    apply_privacy_rules(t, TODAY)
    assert validate(t) == []


def test_validate_rejects_simulated_rows_and_bad_keys():
    t = make_tables()
    t["orgs"].loc[0, "source"] = "simulated"
    t["routes"].loc[0, "route_key"] = "sim_route_0001"
    t["product_events"].loc[0, "event_id"] = "A" * 64
    errors = validate(t)
    assert any(e.startswith("orgs : ") for e in errors)
    assert any(e.startswith("routes.route_key") for e in errors)
    assert any(e.startswith("product_events.event_id") for e in errors)


def test_finalize_matches_contract_order_and_adds_metadata():
    t = make_tables()
    apply_privacy_rules(t, TODAY)
    schemas = real_schemas()
    loaded_at = datetime(2026, 12, 5, 4, tzinfo=UTC)
    out = finalize(t, schemas, loaded_at)
    for name, df in out.items():
        assert list(df.columns) == list(schemas[name])
        assert df["scenario_version"].isna().all()
        assert (df["loaded_at"] == loaded_at).all()
