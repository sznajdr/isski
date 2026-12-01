"""Offline unit tests for the PDF diagnostic feature maths.

Run: py -m pytest scripts/pdfdiag/tests -q
"""

import numpy as np
import pandas as pd
import pytest

from pdfdiag import features as F
from pdfdiag import stats


def _jumps(n=8, race="1", rnd=1):
    """Synthetic jump rows whose components sum exactly to round points."""
    rng = np.random.default_rng(7)
    dist = rng.normal(60, 15, n)
    style = rng.normal(50, 2, n)
    gate = rng.choice([0.0, 0.0, -6.0, 5.0], n)
    wind = rng.normal(0, 4, n)
    return pd.DataFrame({
        "race_id": race, "round": rnd, "fis_code": np.arange(100, 100 + n),
        "distance_points": dist, "style_points": style, "gate_points": gate, "wind_points": wind,
        "round_points": dist + style + gate + wind,
        "speed_kmh": rng.normal(90, 4, n), "distance_m": rng.normal(120, 20, n),
        "gate": 12,
    })


def test_components_sum_to_total_exactly():
    j = _jumps()
    out = F.pdf_components(j)
    lhs = out[["x_distance", "x_style", "x_gate", "x_wind"]].sum(axis=1)
    assert np.allclose(lhs, out["x_total"], atol=1e-12)
    # x_total is the jump's own within-round deviation in round point-SD units
    sd = j["round_points"].std()
    expected = (j["round_points"] - j["round_points"].mean()) / sd
    assert np.allclose(out["x_total"].sort_values().to_numpy(), expected.sort_values().to_numpy(), atol=1e-10)


def test_components_need_minimum_round_size():
    j = _jumps(n=4)
    assert len(F.pdf_components(j, min_rows=5)) == 0
    assert len(F.pdf_components(j, min_rows=4)) == 4


def test_components_drop_flat_round():
    j = _jumps()
    j["round_points"] = 50.0
    j["distance_points"] = 20.0
    assert len(F.pdf_components(j)) == 0


def test_speed_z_is_within_race_round_gate():
    j = _jumps(n=10)
    j.loc[:4, "gate"] = 10
    j.loc[5:, "gate"] = 14
    j.loc[:4, "speed_kmh"] = [90, 91, 92, 93, 94]
    j.loc[5:, "speed_kmh"] = [100, 101, 102, 103, 104]
    out = F.speed_features(j)
    assert abs(out.loc[:4, "speed_z"].mean()) < 1e-9
    assert abs(out.loc[5:, "speed_z"].mean()) < 1e-9
    assert out["speed_z"].std() > 0
    # the gate-14 group is faster but its z is centred: gate is handled
    assert abs(out.loc[5, "speed_z"] - out.loc[0, "speed_z"]) < 1e-9


def test_eff_z_is_small_when_distance_is_nearly_linear_in_speed():
    j = _jumps(n=8)
    j["speed_kmh"] = [88, 89, 90, 91, 92, 93, 94, 95]
    rng = np.random.default_rng(11)
    j["distance_m"] = 2.0 * j["speed_kmh"] - 40 + rng.normal(scale=0.5, size=8)
    out = F.speed_features(j)
    # a 0.5 m wobble on a 2 m/km/h slope is far inside one residual SD
    assert np.nanmax(np.abs(out["eff_z"].to_numpy())) < 3.0
    assert out["eff_z"].notna().all()


def test_athlete_deviation_uses_strictly_earlier_dates_and_window():
    d = pd.DataFrame({
        "fis_code": [1] * 13,
        "date": pd.to_datetime(["2020-01-01", "2020-01-01"] + [f"2020-01-{i:02d}" for i in range(2, 13)]),
        "speed_z": [5.0, 7.0] + [1.0] * 11,
    })
    dev = F.athlete_deviation(d, "speed_z", window=3)
    # first date: no history at all, both sessions NaN
    assert np.isnan(dev.iloc[0]) and np.isnan(dev.iloc[1])
    # second date: only the collapsed first date (mean 6.0) is history
    assert dev.iloc[2] == pytest.approx(1.0 - 6.0)
    # later rows: mean of the last three distinct dates, all 1.0
    assert dev.iloc[-1] == pytest.approx(0.0)


def test_add_targets_uses_next_race_on_a_later_date_only():
    f = pd.DataFrame({
        "gender": "M", "fis_code": [1, 1, 1, 2],
        "date": pd.to_datetime(["2020-01-01", "2020-01-01", "2020-01-08", "2020-01-01"]),
        "race_id": ["a", "b", "c", "a"],
        "outcome_z1": [1.0, 2.0, 3.0, 0.5],
        "jump_mean": [0.0, 0.0, 1.0, 0.0],
        "jump_sigma": [1.0, 1.0, 1.0, 1.0],
    })
    out = F.add_targets(f)
    a = out[out["race_id"] == "a"].iloc[0]
    assert a["next_race_id"] == "c"            # the same-day race b is never the target
    assert a["next_resid"] == pytest.approx(3.0 - 1.0)
    b = out[out["race_id"] == "c"].iloc[0]
    assert pd.isna(b["next_race_id"])
    # athlete 2 has only the same-day second race, so no target
    two = out[out["fis_code"] == 2].iloc[0]
    assert pd.isna(two["next_race_id"])


def test_ols_cluster_recovers_coefficient_and_reports_clusters():
    rng = np.random.default_rng(3)
    n = 400
    x = rng.normal(size=n)
    g = rng.integers(0, 40, n)
    y = 1.5 + 0.8 * x + rng.normal(scale=0.5, size=n)
    fit = stats.ols_cluster(y, x, g, names=["x"])
    assert fit["names"] == ["const", "x"]
    assert fit["beta"][1] == pytest.approx(0.8, abs=0.1)
    assert fit["n"] == n and fit["n_clusters"] == len(np.unique(g))
    assert 0 < fit["r2"] <= 1


def test_wald_equal_detects_unequal_coefficients():
    rng = np.random.default_rng(5)
    n = 600
    g = rng.integers(0, 60, n)
    x1 = rng.normal(size=n)
    x2 = rng.normal(size=n)
    y = 0.2 * x1 + 0.2 * x2 + rng.normal(scale=0.4, size=n)
    same = stats.ols_cluster(y, np.column_stack([x1, x2]), g, names=["x1", "x2"])
    assert stats.wald_equal(same, [1, 2])["p"] > 0.01
    y2 = 0.9 * x1 + 0.1 * x2 + rng.normal(scale=0.4, size=n)
    diff = stats.ols_cluster(y2, np.column_stack([x1, x2]), g, names=["x1", "x2"])
    assert stats.wald_equal(diff, [1, 2])["p"] < 1e-6


def test_cluster_bootstrap_interval_covers_mean():
    v = np.concatenate([np.full(30, 1.0), np.full(30, 3.0)])
    c = np.repeat(np.arange(60), 1)
    out = stats.cluster_bootstrap_mean(v, c, n_boot=500)
    assert out["lo"] <= out["mean"] <= out["hi"]
    assert out["n_clusters"] == 60
