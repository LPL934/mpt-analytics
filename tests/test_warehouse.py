"""Tests de ce qui alimente l'entrepôt sans avoir besoin de BigQuery : seeds, DDL, chargement."""

from datetime import date

import pandas as pd
import yaml

from scripts import build_seeds, raw_ddl
from scripts.load_simulated import coerce
from simulator.calendar_fr import jours_feries
from simulator.generate import generate, load_scenario

COUTS = yaml.safe_load(open("hypotheses/couts.yaml", encoding="utf-8"))

# Liste des métiers du produit (contrainte organizations_metier_check, vérifiée le 3 décembre 2026).
PRODUCT_METIERS = {
    "boulangerie", "fleuriste", "pharmacie", "sante_domicile", "aide_domicile", "coursier", "traiteur",
    "restauration", "epicerie", "primeur", "boucherie", "fromagerie", "caviste", "pressing",
    "commerce_detail", "vente_en_ligne", "grossiste", "batiment", "entretien", "maintenance",
    "association", "collectivite", "autre",
}


def test_seeds_are_up_to_date():
    assert build_seeds.main(["--check"]) == 0


def test_hypotheses_are_consistent():
    assert build_seeds.check_hypotheses(COUTS) == []


def test_every_product_metier_has_a_cost_family():
    assert PRODUCT_METIERS | {"non_renseigne"} == set(COUTS["metiers"])


def test_simulated_metiers_keep_their_own_family():
    for metier in load_scenario()["metiers"]:
        assert COUTS["metiers"][metier] == metier


def test_raw_ddl_is_up_to_date():
    assert raw_ddl.main(["--check"]) == 0


def test_real_and_simulated_raw_tables_have_the_same_columns():
    c = raw_ddl.contract()
    for name, cols in raw_ddl.table_columns(c, "tables").items():
        assert list(cols)[-3:] == ["source", "loaded_at", "scenario_version"], name


def test_french_holidays():
    feries = jours_feries(2027)
    assert date(2027, 3, 29) in feries  # lundi de Pâques 2027
    assert date(2027, 5, 6) in feries   # Ascension 2027
    assert len(feries) == 11


def test_coerce_matches_contract_types():
    tables = generate(load_scenario(), date(2026, 11, 23), date(2026, 11, 23))
    c = raw_ddl.contract()
    schemas = {**raw_ddl.table_columns(c, "tables"), **raw_ddl.table_columns(c, "simulated_only")}
    fb = coerce(tables["routes"], schemas["routes"])
    assert str(fb["stops_count"].dtype) == "Int64"
    assert isinstance(fb["route_date"].iloc[0], date)
    assert isinstance(fb["published_at"].dtype, pd.DatetimeTZDtype)
    orgs = coerce(tables["orgs"], schemas["orgs"])
    assert orgs["metier_autre"].isna().all()
