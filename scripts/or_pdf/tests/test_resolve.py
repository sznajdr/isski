"""Offline tests for identity resolution, HTML cross-check and classification."""
import os
import sys

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
from or_pdf import resolve as rs  # noqa: E402


def test_normalize_name_folds_umlauts():
    assert rs.normalize_name("Hörl Jan") == "HOERL JAN"
    assert rs.normalize_name("Åström") == "AASTROEM"
    assert rs.name_tokens("Hoerl Jan") == rs.name_tokens("HÖRL Jan")


def _ref(rows):
    return pd.DataFrame(rows, columns=["race_id", "bib", "fis_code", "name", "nation", "pts1", "pts2", "status"])


def _jump(**kw):
    base = {"race_id": "1", "document_id": "d", "round": "1", "bib": "10", "nation": "NOR",
            "name_club_raw": "SUNDAL Kristoffer", "round_points": "153.9", "arithmetic_ok": "True"}
    base.update(kw)
    return base


def test_bib_primary_resolution_and_html_ok():
    ref = _ref([("1", "10", "6645", "SUNDAL Kristoffer", "NOR", "153.9", "150.1", "OK")])
    jumps = pd.DataFrame([_jump()])
    out = rs.resolve_and_check(jumps, ref, {})
    r = out.iloc[0]
    assert r["fis_code"] == "6645" and r["identity_status"] == "resolved_bib"
    assert r["html_ok"] == "yes" and r["validation_class"] == "validated"


def test_nation_mismatch_unresolved():
    ref = _ref([("1", "10", "6645", "SUNDAL Kristoffer", "GER", "153.9", "", "OK")])
    out = rs.resolve_and_check(pd.DataFrame([_jump(nation="NOR")]), ref, {})
    assert out.iloc[0]["validation_class"] == "unresolved_identity"


def test_html_mismatch_failed_html():
    ref = _ref([("1", "10", "6645", "SUNDAL Kristoffer", "NOR", "999.9", "", "OK")])
    out = rs.resolve_and_check(pd.DataFrame([_jump()]), ref, {})
    assert out.iloc[0]["html_ok"] == "no" and out.iloc[0]["validation_class"] == "failed_html"


def test_bib_missing_name_fallback():
    ref = _ref([("1", "99", "1234", "SUNDAL Kristoffer", "NOR", "153.9", "", "OK")])
    out = rs.resolve_and_check(pd.DataFrame([_jump(bib="10")]), ref, {})
    r = out.iloc[0]
    assert r["identity_status"] == "resolved_name" and r["fis_code"] == "1234"


def test_ambiguous_name_unresolved():
    ref = _ref([("1", "99", "1", "SUNDAL Kristoffer", "NOR", "1", "", "OK"),
                ("1", "98", "2", "SUNDAL Kristoffer", "NOR", "2", "", "OK")])
    out = rs.resolve_and_check(pd.DataFrame([_jump(bib="10")]), ref, {})
    assert out.iloc[0]["identity_status"] == "ambiguous"
    assert out.iloc[0]["validation_class"] == "unresolved_identity"


def test_arithmetic_fail_precedes_identity():
    ref = _ref([("1", "10", "6645", "SUNDAL Kristoffer", "NOR", "153.9", "", "OK")])
    out = rs.resolve_and_check(pd.DataFrame([_jump(arithmetic_ok="False")]), ref, {})
    assert out.iloc[0]["validation_class"] == "failed_arithmetic"


def test_duplicate_reference_bib_is_ambiguous():
    ref = _ref([('1', '10', '1', 'A', 'NOR', '153.9', '', 'OK'),
                ('1', '10', '2', 'B', 'NOR', '153.9', '', 'OK')])
    out = rs.resolve_and_check(pd.DataFrame([_jump()]), ref, {})
    assert out.iloc[0]['identity_status'] == 'ambiguous'
    assert out.iloc[0]['validation_class'] == 'unresolved_identity'


def test_missing_html_points_not_validated():
    ref = _ref([('1', '10', '6645', 'A', 'NOR', '', '', 'OK')])
    out = rs.resolve_and_check(pd.DataFrame([_jump()]), ref, {})
    assert out.iloc[0]['validation_class'] == 'unverified_html'


def test_duplicate_identity_not_validated():
    ref = _ref([('1', '10', '6645', 'A', 'NOR', '153.9', '', 'OK')])
    out = rs.resolve_and_check(pd.DataFrame([_jump(), _jump()]), ref, {})
    assert set(out['validation_class']) == {'duplicate_identity'}


def test_completeness_dns_reported():
    ref = _ref([("1", "10", "6645", "A", "NOR", "153.9", "", "OK"),
                ("1", "5", "2813", "VASSILIEV Dmitriy", "RUS", "", "", "DNS")])
    jumps = pd.DataFrame([_jump()])  # only bib 10 parsed
    diags = rs.completeness_diags(jumps, ref)
    assert any(d["issue"] == "no_pdf_jump" and d["bib"] == "5" and "DNS" in d["detail"] for d in diags)