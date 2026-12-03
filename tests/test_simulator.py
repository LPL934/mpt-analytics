from datetime import date, timedelta

import pandas as pd
import pytest

from simulator.calendar_fr import easter, fete_des_meres
from simulator.day import generate_day
from simulator.generate import generate, load_contract, load_scenario
from simulator.population import build_population

CFG = load_scenario()
WEEK = (date(2026, 11, 23), date(2026, 11, 29))


@pytest.fixture(scope="module")
def week():
    return generate(CFG, *WEEK)


def test_columns_follow_contract(week):
    contract = load_contract()
    for name, df in week.items():
        assert list(df.columns) == contract[name], name


def test_every_row_is_marked_simulated(week):
    for name, df in week.items():
        assert (df["source"] == "simulated").all(), name
        assert (df["scenario_version"] == CFG["version"]).all(), name


def test_keys_carry_sim_prefix(week):
    for name, df in week.items():
        for col in [c for c in df.columns if c.endswith("_key") or c.endswith("_id")]:
            values = df[col].dropna().astype(str)
            assert values.str.startswith("sim_").all(), f"{name}.{col}"


def test_no_hidden_column_leaks(week):
    for name, df in week.items():
        assert not [c for c in df.columns if c.startswith("h_")], name


def test_generation_is_deterministic():
    a, b = generate(CFG, *WEEK), generate(CFG, *WEEK)
    for name in a:
        pd.testing.assert_frame_equal(a[name], b[name])


def test_a_day_is_the_same_alone_or_in_a_range(week):
    day = WEEK[0] + timedelta(days=3)
    alone = generate(CFG, day, day)["routes"]
    in_range = week["routes"][week["routes"]["route_date"] == day].reset_index(drop=True)
    pd.testing.assert_frame_equal(alone.drop(columns="loaded_at"), in_range.drop(columns="loaded_at"))


def test_lunch_slot_has_more_absences():
    pop = build_population(CFG)
    rows = {"stop_facts": [], "stop_status_history": []}
    d = date(2026, 9, 1)
    for _ in range(90):
        out = generate_day(CFG, pop, d)
        for k in rows:
            rows[k].extend(out[k])
        d += timedelta(days=1)
    stops, hist = pd.DataFrame(rows["stop_facts"]), pd.DataFrame(rows["stop_status_history"])
    first = hist.sort_values("changed_at").groupby("stop_key").first().reset_index()
    df = first.merge(stops, on="stop_key")
    hour = df["planned_arrival"].str.slice(0, 2).astype(int)
    lunch = (df.loc[hour.between(12, 13), "status"] == "absent").mean()
    morning = (df.loc[hour.between(8, 9), "status"] == "absent").mean()
    assert lunch > 1.5 * morning


def test_calendar():
    assert easter(2026) == date(2026, 4, 5)
    assert fete_des_meres(2026) == date(2026, 5, 31)
    assert fete_des_meres(2024) == date(2024, 5, 26)
