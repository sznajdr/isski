"""Offline unit tests for the under-reaction diagnostics (research code).

Run: py -m pytest scripts/pdfdiag/tests -q
"""

import numpy as np
import pandas as pd
import pytest

from pdfdiag import underreaction as U


def _frame(rows):
    """Frame skeleton: one row per (athlete, race) with the columns Q1 needs."""
    return pd.DataFrame(rows, columns=["fis_code", "race_id", "date", "season", "gender", "split"])


def _jumps(rows):
    return pd.DataFrame(rows, columns=["race_id", "fis_code", "round", "date", "z"]).assign(
        date=lambda d: pd.to_datetime(d["date"]))


def test_last_jumps_are_newest_first_and_never_from_a_later_date():
    jumps = _jumps([
        ("r1", "A", 1, "2026-01-01", 1.0),
        ("r1", "A", 2, "2026-01-01", 1.5),      # same-date second round is seen
        ("r2", "A", 1, "2026-01-08", 2.0),      # the row's own race
        ("r3", "A", 1, "2026-01-20", 9.9),      # later date must never leak
    ])
    frame = _frame([("A", "r2", "2026-01-08", 2026, "M", "dev")])
    got = U.attach_last_jumps(frame, jumps, k=3)
    assert got.loc[0, "j1"] == pytest.approx(2.0)
    assert got.loc[0, "j2"] == pytest.approx(1.5)
    assert got.loc[0, "j3"] == pytest.approx(1.0)
    assert got.loc[0, "n_jumps"] == 3


def test_last_jumps_missing_history_stays_nan_not_zero():
    jumps = _jumps([("r1", "A", 1, "2026-01-01", 1.0)])
    frame = _frame([("A", "r1", "2026-01-01", 2026, "M", "dev")])
    got = U.attach_last_jumps(frame, jumps, k=3)
    assert got.loc[0, "j1"] == pytest.approx(1.0)
    assert np.isnan(got.loc[0, "j2"]) and np.isnan(got.loc[0, "j3"])
    assert got.loc[0, "n_jumps"] == 1


def test_last_jumps_are_per_athlete():
    jumps = _jumps([
        ("r1", "A", 1, "2026-01-01", 1.0),
        ("r1", "B", 1, "2026-01-01", -1.0),
        ("r2", "B", 1, "2026-01-08", -2.0),
    ])
    frame = _frame([("A", "r1", "2026-01-01", 2026, "M", "dev"),
                    ("B", "r2", "2026-01-08", 2026, "M", "dev")])
    got = U.attach_last_jumps(frame, jumps, k=3)
    assert got.loc[0, "j1"] == pytest.approx(1.0)
    assert got.loc[1, "j1"] == pytest.approx(-2.0)
    assert got.loc[1, "j2"] == pytest.approx(-1.0)
    assert np.isnan(got.loc[1, "j3"])


def _fit(beta, se):
    n = len(beta)
    b = np.asarray(beta, float)
    s = np.asarray(se, float)
    return {"names": ["j1", "j2", "j3"][:n], "beta": b, "se": s, "t": b / s,
            "V": np.diag(s ** 2), "n_clusters": 10, "n": 100}


def test_lincomb_is_the_contrast_with_its_cluster_se():
    fit = _fit([0.10, 0.02, 0.00], [0.02, 0.02, 0.02])
    val, se, t = U._lincomb(fit, [1.0, -0.5, -0.5])
    assert val == pytest.approx(0.09)
    assert se == pytest.approx(np.sqrt(0.02 ** 2 + 2 * (0.5 * 0.02) ** 2))
    assert t == pytest.approx(val / se)


def test_decide_equal_positive_is_the_level_branch():
    fit = _fit([0.10, 0.09, 0.08], [0.02, 0.02, 0.02])
    lines, branch = U.decide([("M", "three_jumps", fit, 100, {"p": 0.80, "stat": 0.4})],
                            [], [])
    assert branch["q1"]["M"]["reading"] == "equal-positive"
    assert any("global gain" in x for x in branch["lever"])


def test_decide_fresh_concentration_is_the_decay_branch():
    fit = _fit([0.20, 0.01, 0.00], [0.03, 0.02, 0.02])
    _, branch = U.decide([("M", "three_jumps", fit, 100, {"p": 0.001, "stat": 12.0})],
                         [], [])
    assert branch["q1"]["M"]["reading"] == "fresh-concentrated"
    assert any("halflife_days DOWN" in x for x in branch["lever"])


def test_decide_probably_flat_is_inconclusive_and_stops():
    fit = _fit([0.05, 0.04, 0.03], [0.04, 0.04, 0.04])   # not significant
    _, branch = U.decide([("M", "three_jumps", fit, 100, {"p": 0.90, "stat": 0.2})],
                         [], [])
    assert branch["q1"]["M"]["reading"] == "inconclusive"
    assert branch["lever"][0].startswith("STOP")


def test_decide_q2_prior_only_with_a_negative_significant_interaction():
    fit = _fit([0.12, -0.06], [0.03, 0.02])
    fit["names"] = ["t", "t_x"]
    _, branch = U.decide([], [("M", "pdf_total", fit, 500)], [])
    assert any("skill_n0 DOWN" in x for x in branch["lever"])
