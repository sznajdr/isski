"""Feature construction for the isski PDF diagnostics (batch 3).

Two independent pieces:

* :func:`pdf_components` — turns the validated Official-Results jump table into
  a per-jump composition. Distance, style, gate and wind points are an EXACT
  additive decomposition of the round points the jump model consumes (measured
  2026-12-01: max abs residual 5.7e-14 over 36,794 jumps), so the components are
  expressed in units of the round's point SD and sum exactly to the jump's own
  within-round total. Nothing here uses information from the same date as the
  forecast it will ever feed: a component is a property of a completed jump.

* :func:`speed_features` / :func:`athlete_deviation` — inrun speed (not part of
  the points at all) standardized within race x round x gate, plus the speed
  residual of distance within a round, and the athlete's deviation from their
  own trailing norm (strictly earlier dates).

Every helper is pure: it takes a DataFrame and returns one, so the tests in
``tests/test_features.py`` can exercise the maths on synthetic rows.
"""

import numpy as np
import pandas as pd

COMPONENTS = ["distance_points", "style_points", "gate_points", "wind_points"]
MIN_ROUND_ROWS = 5          # same floor the jump model uses (min_round_jumpers)
MIN_SPEED_ROWS = 5
DEV_WINDOW = 10             # trailing jumps for the athlete's own speed norm


def _require(df, cols, what):
    missing = [c for c in cols if c not in df.columns]
    if missing:
        raise KeyError(f"{what}: missing columns {missing}")


def pdf_components(jumps, round_col="round", round_n=1, min_rows=MIN_ROUND_ROWS):
    """Within-round composition of each validated jump.

    Returns one row per (race_id, round, fis_code) with:
      total_pts, x_dist, x_style, x_gate, x_wind, x_total, comp_abs, round_sd,
      round_rows
    where ``x_total == x_dist + x_style + x_gate + x_wind`` by construction and
    ``x_*`` is the component's deviation from the round mean, in round point-SD
    units.
    """
    _require(jumps, ["race_id", round_col, "fis_code", "round_points"] + COMPONENTS, "pdf_components")
    j = jumps if round_n is None else jumps[jumps[round_col].astype(int) == int(round_n)]
    j = j.copy()
    key = ["race_id", round_col]
    for c in COMPONENTS:
        j[c] = pd.to_numeric(j[c], errors="coerce")
    j["round_points"] = pd.to_numeric(j["round_points"], errors="coerce")
    j = j.dropna(subset=["round_points"] + COMPONENTS)
    if not len(j):
        return pd.DataFrame(columns=["race_id", round_col, "fis_code", "x_total"])
    g = j.groupby(key, sort=False)
    means = g[COMPONENTS].transform("mean")
    sd = g["round_points"].transform("std")
    n = g["round_points"].transform("size")
    # A round needs enough jumpers and a usable spread for the z to mean anything.
    keep = (n >= min_rows) & (sd > 0.5) & sd.notna()
    j = j[keep].copy()
    means = means[keep]
    sd = sd[keep]
    for c in COMPONENTS:
        j["x_" + c.split("_")[0]] = (j[c].to_numpy() - means[c].to_numpy()) / sd.to_numpy()
    j["x_total"] = j["x_distance"] + j["x_style"] + j["x_gate"] + j["x_wind"]
    j["round_sd"] = sd.to_numpy()
    j["round_rows"] = n[keep].to_numpy()
    j["comp_abs"] = (j["gate_points"].abs() + j["wind_points"].abs()) / sd.to_numpy()
    j["speed_kmh"] = pd.to_numeric(j.get("speed_kmh"), errors="coerce")
    j["distance_m"] = pd.to_numeric(j.get("distance_m"), errors="coerce")
    j["gate"] = pd.to_numeric(j.get("gate"), errors="coerce")
    out = j[["race_id", round_col, "fis_code", "x_distance", "x_style", "x_gate", "x_wind",
             "x_total", "comp_abs", "round_sd", "round_rows", "speed_kmh", "distance_m", "gate"]].copy()
    out["fis_code"] = out["fis_code"].astype("int64")
    out["race_id"] = out["race_id"].astype(str)
    return out.reset_index(drop=True)


def speed_features(d, group_cols=("race_id", "round"), gate_col="gate",
                   min_rows=MIN_SPEED_ROWS):
    """Speed z within race x round x gate, and the distance-leftover of speed.

    ``speed_z`` answers "was this jump fast for this round and gate".
    ``eff_z`` is the standardized residual of distance on speed within the
    round: "did he jump further than his speed says" (aerodynamics, technique,
    landing). Both are properties of a completed jump.
    """
    _require(d, list(group_cols) + ["speed_kmh", "distance_m"], "speed_features")
    d = d.copy()
    d["speed_kmh"] = pd.to_numeric(d["speed_kmh"], errors="coerce")
    d["distance_m"] = pd.to_numeric(d["distance_m"], errors="coerce")
    keys = list(group_cols) + ([gate_col] if gate_col in d.columns else [])
    g = d.groupby(keys, sort=False)
    mu = g["speed_kmh"].transform("mean")
    sd = g["speed_kmh"].transform("std")
    n = g["speed_kmh"].transform("size")
    ok = (n >= min_rows) & (sd > 0.01) & d["speed_kmh"].notna()
    d["speed_z"] = np.where(ok, (d["speed_kmh"] - mu) / sd, np.nan)
    d["speed_group_n"] = n

    # distance ~ speed within the round; residual in residual-SD units
    d["eff_z"] = np.nan
    for _, sub in d.groupby(list(group_cols), sort=False):
        ok = sub["distance_m"].notna() & sub["speed_kmh"].notna()
        if ok.sum() < min_rows:
            continue
        x = sub.loc[ok, "speed_kmh"].to_numpy(float)
        y = sub.loc[ok, "distance_m"].to_numpy(float)
        if x.std() < 0.01:
            continue
        A = np.column_stack([np.ones(len(x)), x])
        coef = np.linalg.lstsq(A, y, rcond=None)[0]
        r = y - A @ coef
        s = r.std(ddof=1)
        if not np.isfinite(s) or s <= 0.01:
            continue
        d.loc[sub.index[ok], "eff_z"] = r / s
    return d


def athlete_deviation(d, value_col="speed_z", date_col="date", athlete_col="fis_code",
                      window=DEV_WINDOW):
    """Deviation of ``value_col`` from the athlete's own trailing norm.

    The norm is the mean over the athlete's last ``window`` DISTINCT earlier
    dates (same date never enters, so nothing from the target date leaks). A
    multi-session day is collapsed to its mean before the window is taken.
    Returns a Series aligned with ``d`` (NaN when the athlete has no history).
    """
    _require(d, [value_col, date_col, athlete_col], "athlete_deviation")
    x = d[[athlete_col, date_col, value_col]].copy()
    x[date_col] = pd.to_datetime(x[date_col])
    day = (x.groupby([athlete_col, date_col], as_index=False)[value_col]
             .mean().sort_values([athlete_col, date_col]))
    day["trail"] = (day.groupby(athlete_col)[value_col]
                      .transform(lambda s: s.shift(1).rolling(window, min_periods=1).mean()))
    merged = x.merge(day[[athlete_col, date_col, "trail"]], on=[athlete_col, date_col], how="left")
    dev = x[value_col].to_numpy(float) - merged["trail"].to_numpy(float)
    return pd.Series(dev, index=d.index)


def add_targets(frame, athlete_col="fis_code", gender_col="gender", date_col="date",
                race_col="race_id", outcome_col="outcome_z1", pred_col="jump_mean",
                sigma_col="jump_sigma", venue_col="venue"):
    """Attach the next-race target and the previous-race context.

    Next race = the athlete's next frame race on a STRICTLY LATER date (a
    same-day second race never becomes the target: production's state cutoff is
    date-based). ``next_resid`` is the card-faithful residual the diagnostics
    explain: the next race's realized round-1 z minus the jump model's own
    prediction for it. ``next_venue`` is kept so a result can be checked against
    same-venue persistence (wind and hill conditions cluster by venue).
    """
    _require(frame, [athlete_col, gender_col, date_col, race_col, outcome_col, pred_col], "add_targets")
    f = frame.copy()
    f[date_col] = pd.to_datetime(f[date_col])
    f = f.sort_values([gender_col, athlete_col, date_col, race_col], kind="stable")
    dup = f.duplicated([gender_col, athlete_col, date_col])
    n_dup = int(dup.sum())
    f = f[~dup].copy()
    g = f.groupby([gender_col, athlete_col], sort=False)
    f["next_race_id"] = g[race_col].shift(-1)
    f["next_date"] = g[date_col].shift(-1)
    f["next_outcome_z1"] = g[outcome_col].shift(-1)
    f["next_pred"] = g[pred_col].shift(-1)
    if venue_col in f.columns:
        f["next_venue"] = g[venue_col].shift(-1)
    same_day = f["next_date"].notna() & (f["next_date"] <= f[date_col])
    moved = ["next_race_id", "next_date", "next_outcome_z1", "next_pred"]
    if "next_venue" in f.columns:
        moved.append("next_venue")
    f.loc[same_day, moved] = np.nan
    f["next_resid"] = f["next_outcome_z1"] - f["next_pred"]
    f["next_days"] = (f["next_date"] - f[date_col]).dt.days
    f["next_elsewhere"] = (f["next_venue"] != f[venue_col]) if venue_col in f.columns else np.nan
    f["prev_outcome_z1"] = g[outcome_col].shift(1)
    f["prev_date"] = g[date_col].shift(1)
    f.attrs["dropped_same_day_rows"] = n_dup
    return f


def round_context(jumps, round_col="round", round_n=1):
    """Per-round spread of the components and what compensation looks like.

    One row per (race_id, round) that has at least MIN_ROUND_ROWS jumps:
      sd_total, sd_distance, sd_style, sd_wind, sd_gate (points)
      corr_style_distance            within-round correlation
      corr_wind_distance_resid       corr(wind points, distance leftover of speed):
                                     negative means positive wind points come with
                                     SHORTER jumps at the same inrun speed (headwind
                                     being compensated up)
    """
    j = jumps[jumps[round_col].astype(int) == int(round_n)].copy()
    for c in COMPONENTS + ["round_points", "speed_kmh", "distance_m"]:
        j[c] = pd.to_numeric(j[c], errors="coerce")
    j = j.dropna(subset=COMPONENTS + ["round_points"])
    rows = []
    for (rid, rnd), sub in j.groupby(["race_id", round_col], sort=False):
        if len(sub) < MIN_ROUND_ROWS or sub["round_points"].std() < 0.5:
            continue
        ok = sub["speed_kmh"].notna() & sub["distance_m"].notna()
        resid = np.full(len(sub), np.nan)
        if ok.sum() >= MIN_ROUND_ROWS and sub.loc[ok, "speed_kmh"].std() > 0.01:
            x = sub.loc[ok, "speed_kmh"].to_numpy(float)
            y = sub.loc[ok, "distance_m"].to_numpy(float)
            A = np.column_stack([np.ones(len(x)), x])
            resid[ok.to_numpy()] = y - A @ np.linalg.lstsq(A, y, rcond=None)[0]
        w = sub["wind_points"].to_numpy(float)
        m = np.isfinite(resid)
        cw = np.corrcoef(w[m], resid[m])[0, 1] if m.sum() >= MIN_ROUND_ROWS and np.std(resid[m]) > 0 else np.nan
        cs = np.corrcoef(sub["style_points"], sub["distance_points"])[0, 1] \
            if sub["distance_points"].std() > 0 else np.nan
        rows.append(dict(race_id=str(rid), round=int(rnd), n=len(sub),
                         sd_total=sub["round_points"].std(), sd_distance=sub["distance_points"].std(),
                         sd_style=sub["style_points"].std(), sd_wind=sub["wind_points"].std(),
                         sd_gate=sub["gate_points"].std(), corr_style_distance=cs,
                         corr_wind_distance_resid=cw))
    return pd.DataFrame(rows)
