"""Offline tests for the OR PDF parser. Fixtures are saved layout-mode text snapshots;
no PDF reads, no network. Run: py -m pytest scripts/or_pdf/tests -q
"""
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
from or_pdf import or_parser as op  # noqa: E402

FX = os.path.join(os.path.dirname(__file__), "fixtures")


def fx(name):
    with open(os.path.join(FX, name), encoding="utf-8") as fh:
        return fh.read()


def meta(rid="1", session="competition"):
    return {"race_id": rid, "document_id": "d", "session_type": session, "season": "2019",
            "gender": "M", "hill_type": "Large", "is_qual": session == "qualification"}


# --- pure helpers -----------------------------------------------------------
def test_overprinted_club_dob_round2_recovery():
    line = (' KPSLSK (Klub priatelov skoku na lyziach a severskej kombinacie)'
            '13 APR 200990.9112.040.214.014.014.514.0   14.0 42.0 12 2.39 -23.7 58.5 29.')
    tail = op._numeric_tail_of(line)
    hill = {'hill_k': 123.0, 'meter_value': 1.8, 'wind_head': 9.9, 'wind_tail': 14.85}
    f = op.parse_round(op.Cursor(tail), 'comp_new', hill)
    assert f['speed_kmh'] == 90.9
    assert f['distance_m'] == 112.0
    assert f['round_points'] == 58.5
    assert f['_errors'] == []


def test_middle3_sum():
    assert op._middle3_sum([18.5, 18.0, 18.0, 18.0, 18.0]) == 54.0
    assert op._middle3_sum([16.0, 16.0, 16.0, 16.0, 16.5]) == 48.0
    assert op._middle3_sum([17.0, 17.0, 17.0, 17.0, 17.0]) == 51.0  # all tied


def test_split_total_speed():
    assert op._split_total_speed("241.486.4") == (241.4, 86.4)
    assert op._split_total_speed("431.2101.1") == (431.2, 101.1)
    with pytest.raises(ValueError):
        op._split_total_speed("1906")  # a club year, not total+speed


def test_dropped_positions_tie():
    assert len(op._dropped_positions([17.0] * 5)) == 2


def test_parse_identity_club_number_and_nation_year():
    # club contains an integer ("1906"); nation fused with a DOB year ("1993GER")
    toks = "1. 57 SC 1906 OberstdorfGEIGER Karl 11 FEB 1993GER 88.7 137.0 90.6".split()
    ident = op.parse_identity(toks)
    assert ident["bib"] == 57
    assert ident["nation"] == "GER"
    assert "1906" in ident["name_club_raw"]
    assert "FEB" not in ident["name_club_raw"]  # inline DOB stripped
    assert ident["numeric_tokens"][0] == "88.7"


# --- header / variant detection --------------------------------------------
def test_variant_old():
    h = op.parse_header(fx("comp_old_page1.txt"))
    assert op.detect_variant(h) == "comp_old"
    assert h["hill_k"] == 120.0 and h["meter_value"] == 1.8
    assert h["wind_head"] == 10.8 and h["wind_tail"] == 13.07
    assert set(h["judges"]) == set("ABCDE")


def test_variant_new():
    h = op.parse_header(fx("comp_new_page1.txt"))
    assert op.detect_variant(h) == "comp_new"
    assert h["hill_k"] == 123.0 and h["wind_head"] == 9.9 and h["wind_tail"] == 14.85


def test_variant_qual():
    h = op.parse_header(fx("qual_page1.txt"))
    assert op.detect_variant(h) == "qual"
    assert h["session_type"] == "qualification"


# --- targeted round parsing (measured tokens) ------------------------------
def test_gate_change_round():
    hill = {"hill_k": 200.0, "meter_value": 1.2, "wind_head": 14.4, "wind_tail": 21.6}
    toks = "431.2101.1 202.0 122.4 18.5 16.5 17.0 17.0 17.0 51.018→©17 22.2 -0.77 16.6212.2 1.".split()
    f = op.parse_round(op.Cursor(toks), "comp_old", hill, total_prefix=True, has_round_rank=True)
    assert f["gate"] == 18 and f["gate_change"] == "18->17"
    assert f["gate_points"] == 22.2 and f["style_points"] == 51.0
    assert f["round_points"] == 212.2 and f["overall_points"] == 431.2
    assert f["_errors"] == []


def test_flying_base120():
    hill = {"hill_k": 200.0, "meter_value": 1.2, "wind_head": 14.4, "wind_tail": 17.42}
    toks = "430.1102.5 220.0 144.0 19.0 18.5 18.5 19.0 18.5 56.022 -0.43 7.5207.5 6.".split()
    f = op.parse_round(op.Cursor(toks), "comp_old", hill, total_prefix=True, has_round_rank=True)
    assert f["distance_points"] == 144.0  # 120 + (220-200)*1.2, flying base 120
    assert f["round_points"] == 207.5 and f["_errors"] == []


# --- integration on saved page snapshots -----------------------------------
def _by_bib(res, bib, rnd=1):
    return [j for j in res.jumps if j["bib"] == bib and j["round"] == rnd][0]


def test_integration_comp_old():
    res = op.parse_document_text([fx("comp_old_page1.txt")], meta("5229"))
    assert res.document["layout_variant"] == "comp_old"
    assert res.jumps and all(j["arithmetic_ok"] for j in res.jumps)
    j = _by_bib(res, 8)  # rank 1 on page 1
    assert j["speed_kmh"] == 88.4 and j["distance_m"] == 127.5
    assert j["round_points"] == 130.0 and j["style_points"] == 51.0
    assert len(res.judges) == 5 * len(res.jumps)


def test_integration_comp_new():
    res = op.parse_document_text([fx("comp_new_page1.txt")], meta("7797"))
    assert res.document["layout_variant"] == "comp_new"
    assert all(j["arithmetic_ok"] for j in res.jumps)
    j = _by_bib(res, 5)
    assert j["speed_kmh"] == 89.5 and j["round_points"] == 153.9 and j["overall_points"] == 304.0
    assert j["gate"] == 7 and j["gate_points"] == 13.5


def test_integration_qual():
    res = op.parse_document_text([fx("qual_page1.txt")], meta("5227", "qualification"))
    assert res.document["layout_variant"] == "qual"
    assert all(j["round"] == 1 for j in res.jumps)  # single round
    assert all(j["arithmetic_ok"] for j in res.jumps)
    j = _by_bib(res, 23)
    assert j["speed_kmh"] == 88.7 and j["distance_m"] == 137.0 and j["round_points"] == 137.7
    assert j["round_rank"] is None


def test_not_quarantined_rows_are_reported():
    # a malformed numeric tail must land in diagnostics, never silently vanish
    bad = "1. 99 SomeClubNAME First NAT 12.3 notanumber"
    res = op.parse_document_text([fx("comp_old_page1.txt"), bad], meta("5229"))
    assert any(d["issue"] in ("failed_parse", "parse_error") for d in res.diagnostics)