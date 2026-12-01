"""Pre-registered under-reaction diagnostics (research only, no adoption).

Batch 3 (docs/_20261201_pdf_diagnostics.md section 5) measured the card's
*level* under-reaction: ``next_resid ~ 0 + x_total`` is positive in every split
and both genders. That is the size of the jump model's own damping, but it does
not say WHICH part of the state is too slow. This module asks the three
questions the fixed before the run, on the same card-faithful frame and
with the same residual (``next_resid = next_outcome_z1 - jump_mean``):

Q1 concentration  next_resid ~ 0 + j1 + j2 + j3
   j1 = the athlete's most recent jump z before the next race (round 2 when the
   race had one, else round 1), j2 the one before, j3 the one before that.
   Reported: the three coefficients, their per-season values, and the
   cluster-robust Wald test that they are equal, plus the contrast
   D = j1 - (j2 + j3)/2 (is the response concentrated in the freshest jump?).

Q2 experience     next_resid ~ 0 + x_total + x_total:(pmin(n_mu, 40)/10)
   Does the under-reaction shrink as the model's mu has seen more jumps?

Q3 staleness      next_resid ~ 0 + x_total + x_total:(next_days > 14)
   Does it survive a long gap, or is the true response fresher than the model's
   calendar-day form decay?

Decision rules, fixed BEFORE any of this was run (cluster-robust SEs, cluster =
the next race; a coefficient is "present" at |t| >= 2; dev seasons only):

R1  Q1 decides the lever.
    - equal and all positive (Wald p > 0.05, every coefficient t >= 2)
        -> the whole recent level is damped: global gain (form_gain) and/or the
           mu prior (skill_n0).
    - Wald p <= 0.05 and D > 0 with t >= 2
        -> only the freshest jump is under-weighted: a decay question
           (form_halflife_days), not a gain question.
    - D < 0 with t <= -2
        -> the fresh jump is over-weighted and older ones under-weighted: the
           model's decay is too fast, so a LONGER half-life would be the lever.
    - anything else -> inconclusive, STOP (no gate run).
NOTE ON n_mu: the model's count is CUMULATIVE over the replay window (mean 140
for men, 96 for women), so the linear interaction below is a local approximation
and its intercept is an extrapolation, not a level. The bucket panel reported by
Q2 is descriptive (added for the record, not a decision rule) and shows where the
gap actually lives.

R2  Q2 interaction <= 0 with |t| >= 2 supports the mu prior (skill_n0 down);
    > 0 with |t| >= 2 rules the prior out (the under-reaction is still there for
    experienced athletes).
R3  Q3 interaction <= 0 with |t| >= 2 supports a SHORTER half-life (the true
    response is fresher than 60 days); > 0 with |t| >= 2 supports a longer one.

The rules above use the *pooled* dev sample per gender. A lever is carried to
the gate only when at least one gender reads it and no gender contradicts it; a
decay direction named by Q1 and contradicted by Q3 (or by the other gender) is
DROPPED and reported as a contradiction, never averaged away.

Confirmation seasons (2023/24) are never printed here: they stay sealed for a
future frozen look. Only the dev seasons (2020, 2021, 2022, 2026) are read.

Nothing here changes a model, config, card or default. The frame is rebuildable:
    Rscript scripts/pdf_frame.R outputs/experiments/pdfdiag-01/frame_M M
    Rscript scripts/pdf_frame.R outputs/experiments/pdfdiag-01/frame_W W
    py scripts/pdfdiag/build.py --frame outputs/experiments/pdfdiag-01 \
       --out outputs/experiments/pdfdiag-01

Usage:
    py scripts/pdfdiag/underreaction.py --frame outputs/experiments/pdfdiag-01 \
       --out outputs/experiments/underreact-01
"""

import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from pdfdiag import stats  # noqa: E402

DEV = [2020, 2021, 2022, 2026]
GENDERS = ["M", "W"]
GAP_DAYS = 14
N_MU_CAP = 40
MIN_ROWS = 40


# ---------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------

def load_jumps(frame_dir, gender):
    """The model's own within-round z per race/round, chronological per athlete."""
    path = os.path.join(frame_dir, "frame_%s" % gender, "jumps_z.csv")
    if not os.path.exists(path):
        raise SystemExit("missing %s: rebuild the frame (see the module docstring)" % path)
    j = pd.read_csv(path, dtype={"race_id": str, "fis_code": str})
    j["date"] = pd.to_datetime(j["date"])
    j = j[np.isfinite(j["z"].to_numpy(float))]
    return j.sort_values(["fis_code", "date", "race_id", "round"], kind="stable")


def attach_last_jumps(frame, jumps, k=3):
    """Attach j1..jk, the k most recent jump z before (and including) the row date.

    ``j1`` is the newest. A missing value means the athlete has fewer than k
    jumps at that date (reported, never imputed). Dates are inclusive: the
    model's state for a strictly later race has seen every jump of this date,
    including a same-day second session.
    """
    f = frame.copy().sort_values(["fis_code", "date", "race_id"], kind="stable")
    per = {code: (g["date"].to_numpy("datetime64[ns]").astype("int64"), g["z"].to_numpy(float))
           for code, g in jumps.groupby("fis_code", sort=False)}
    out = np.full((len(f), k + 1), np.nan)
    out[:, k] = 0.0                                   # n_jumps available
    dates = f["date"].to_numpy("datetime64[ns]").astype("int64")
    codes = f["fis_code"].to_numpy()
    for i in range(len(f)):
        got = per.get(codes[i])
        if got is None:
            continue
        jd, jz = got
        pos = int(np.searchsorted(jd, dates[i], side="right"))
        out[i, k] = pos
        for m in range(k):
            if pos - 1 - m >= 0:
                out[i, m] = jz[pos - 1 - m]
    cols = ["j%d" % (m + 1) for m in range(k)] + ["n_jumps"]
    f[cols] = out
    return f.sort_index()


# ---------------------------------------------------------------------------
# Estimation helpers (same conventions as diagnose.py: >= 40 rows, no constant)
# ---------------------------------------------------------------------------

def _fit(df, y, xs, cluster="next_race_id"):
    d = df[np.isfinite(df[y].to_numpy(float))].copy()
    d = d[np.all(np.isfinite(d[xs].to_numpy(float)), axis=1)].copy()
    if len(d) < MIN_ROWS or d[cluster].nunique() < 3:
        return None
    return stats.ols_cluster(d[y].to_numpy(float), d[xs].to_numpy(float), d[cluster],
                             names=list(xs), add_const=False), len(d)


def _rows(tag, sample, split, gender, fit, n, season=None, extra=None):
    base = {"diagnostic": tag, "sample": sample, "split": split, "gender": gender,
            "season": season, "n_rows": n, "n_clusters": int(fit["n_clusters"])}
    if extra:
        base.update(extra)
    out = []
    for i, nm in enumerate(fit["names"]):
        r = dict(base)
        r.update(term=nm, coef=float(fit["beta"][i]), se=float(fit["se"][i]),
                 t=float(fit["t"][i]), p=float(fit["p"][i]))
        out.append(r)
    return out


def _lincomb(fit, weights):
    """Linear combination of coefficients with its cluster-robust SE and t."""
    w = np.asarray(weights, dtype=float)
    val = float(w @ fit["beta"])
    var = float(w @ fit["V"] @ w)
    se = float(np.sqrt(max(var, 0.0)))
    return val, se, (val / se if se > 0 else np.nan)


def _wald(fit, idx):
    try:
        return stats.wald_equal(fit, list(idx))
    except ValueError:
        return None


# ---------------------------------------------------------------------------
# Q1 - concentration in the freshest jumps
# ---------------------------------------------------------------------------

def q1(frame, jumps, out_dir):
    f = frame[frame["split"] == "dev"].copy()
    f = attach_last_jumps(f, jumps, k=3)
    rows, decisions = [], []
    for gender in GENDERS:
        g = f[f["gender"] == gender]
        for sample, need, xs in (("three_jumps", 3, ["j1", "j2", "j3"]),
                                 ("two_jumps", 2, ["j1", "j2"]),
                                 ("last_only", 1, ["j1"])):
            d = g[g["n_jumps"] >= need]
            got = _fit(d, "next_resid", xs)
            if got is None:
                continue
            fit, n = got
            rows += _rows("Q1", sample, "dev", gender, fit, n)
            if len(xs) == 3:
                w = _wald(fit, [0, 1, 2])
                if w is not None:
                    rows.append({"diagnostic": "Q1", "sample": sample, "split": "dev",
                                 "gender": gender, "season": None, "n_rows": n,
                                 "n_clusters": int(fit["n_clusters"]), "term": "wald_equal_p",
                                 "coef": float(w["p"]), "se": np.nan, "t": float(w["stat"]),
                                 "p": np.nan})
                d_, se_, t_ = _lincomb(fit, [1.0, -0.5, -0.5])
                rows.append({"diagnostic": "Q1", "sample": sample, "split": "dev",
                             "gender": gender, "season": None, "n_rows": n,
                             "n_clusters": int(fit["n_clusters"]),
                             "term": "D_j1_minus_rest", "coef": d_, "se": se_, "t": t_,
                             "p": np.nan})
                decisions.append((gender, sample, fit, n, w))
                # per-season stability of the same three-term specification
                for season in DEV:
                    got_s = _fit(d[d["season"] == season], "next_resid", xs)
                    if got_s is None:
                        continue
                    rows += _rows("Q1", sample, "dev", gender, got_s[0], got_s[1], season=season)
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "q1_concentration.csv"), index=False)
    return df, decisions


# ---------------------------------------------------------------------------
# Q2/Q3 - is the level gap the prior or the decay?
# ---------------------------------------------------------------------------

def _interaction(frame, xcol, modcol, gender):
    g = frame[(frame["gender"] == gender) & (frame["split"] == "dev")].copy()
    g = g[np.isfinite(g[xcol].to_numpy(float))]
    g["t"] = g[xcol]
    g["t_x"] = g[xcol] * g[modcol]
    return g


def q2(frame, out_dir):
    rows, decisions = [], []
    f = frame.copy()
    f["n_mu_scaled"] = np.minimum(f["n_mu"].to_numpy(float), N_MU_CAP) / 10.0
    for gender in GENDERS:
        for sample, xcol, gate in (("pdf_total", "x_total", "pdf"),
                                   ("html_total", "outcome_z1", None)):
            g = _interaction(f, xcol, "n_mu_scaled", gender)
            if gate is not None:
                g = g[g[gate].astype(bool)]
            got = _fit(g, "next_resid", ["t", "t_x"])
            if got is None:
                continue
            fit, n = got
            rows += _rows("Q2", sample, "dev", gender, fit, n)
            decisions.append((gender, sample, fit, n))
            if sample == "pdf_total":          # per-season stability of the same form
                for season in DEV:
                    got_s = _fit(g[g["season"] == season], "next_resid", ["t", "t_x"])
                    if got_s is not None:
                        rows += _rows("Q2", "pdf_total", "dev", gender, got_s[0], got_s[1],
                                      season=season)
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "q2_experience.csv"), index=False)
    return df, decisions, q2_buckets(frame, out_dir)


def q2_buckets(frame, out_dir):
    """DESCRIPTIVE (added for the record, not a decision rule): the gap by n_mu.

    n_mu is the model's cumulative jump count, so the linear interaction above is
    a local fit; this panel shows which athletes carry the gap.
    """
    rows = []
    bins = [0, 5, 10, 20, 30, 40, np.inf]
    g0 = frame[(frame["split"] == "dev") & frame["pdf"].astype(bool)].copy()
    g0["t"] = g0["x_total"]
    g0["bucket"] = pd.cut(g0["n_mu"], bins, right=False)
    for gender in GENDERS:
        for b, d in g0[g0["gender"] == gender].groupby("bucket", observed=True):
            got = _fit(d, "next_resid", ["t"])
            if got is None:
                continue
            fit, n = got
            rows += _rows("Q2_buckets", "pdf_total", "dev", gender, fit, n,
                          season=None, extra={"bucket": str(b)})
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "q2_experience_buckets.csv"), index=False)
    return df


def q3(frame, out_dir):
    rows, decisions = [], []
    f = frame.copy()
    f["gap"] = (f["next_days"] > GAP_DAYS).astype(float)
    for gender in GENDERS:
        for sample, xcol, gate in (("pdf_total", "x_total", "pdf"),
                                   ("html_total", "outcome_z1", None)):
            g = _interaction(f, xcol, "gap", gender)
            if gate is not None:
                g = g[g[gate].astype(bool)]
            got = _fit(g, "next_resid", ["t", "t_x"])
            if got is None:
                continue
            fit, n = got
            rows += _rows("Q3", sample, "dev", gender, fit, n)
            decisions.append((gender, sample, fit, n))
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "q3_gap.csv"), index=False)
    return df, decisions


# ---------------------------------------------------------------------------
# Decision (mechanical: the rules in the docstring, applied in code)
# ---------------------------------------------------------------------------

def _term(fit, name):
    i = list(fit["names"]).index(name)
    return float(fit["beta"][i]), float(fit["t"][i])


def decide(q1_dec, q2_dec, q3_dec):
    """Apply R1-R3 and return (lines, branch dict)."""
    lines = []
    branch = {"q1": {}, "q2": {}, "q3": {}, "lever": None}
    for gender, sample, fit, n, w in q1_dec:
        if sample != "three_jumps" or w is None:
            continue
        c1, t1 = _term(fit, "j1")
        c2, t2 = _term(fit, "j2")
        c3, t3 = _term(fit, "j3")
        d_, se_, t_ = _lincomb(fit, [1.0, -0.5, -0.5])
        p = float(w["p"])
        equal_pos = (p > 0.05) and all(c > 0 for c in (c1, c2, c3)) and min(t1, t2, t3) >= 2
        fresh = (p <= 0.05) and d_ > 0 and t_ >= 2
        old = (p <= 0.05) and d_ < 0 and t_ <= -2
        reading = ("equal-positive" if equal_pos else "fresh-concentrated" if fresh
                   else "old-concentrated" if old else "inconclusive")
        branch["q1"][gender] = {"reading": reading, "wald_p": p, "D": d_, "D_t": t_,
                                "j1": (c1, t1), "j2": (c2, t2), "j3": (c3, t3), "n": n}
        lines.append("Q1 %s: j1 %+.3f (%+.1f), j2 %+.3f (%+.1f), j3 %+.3f (%+.1f), "
                     "Wald p %.3f, D %+.3f (%+.1f) -> %s"
                     % (gender, c1, t1, c2, t2, c3, t3, p, d_, t_, reading))
    # Q2/Q3 pooled dev, PDF total (the documented headline sample)
    for tag, dec, key in (("Q2", q2_dec, "q2"), ("Q3", q3_dec, "q3")):
        for gender, sample, fit, n in dec:
            if sample != "pdf_total":
                continue
            lvl, tl = _term(fit, "t")
            inter, ti = _term(fit, "t_x")
            branch[key][gender] = {"level": (lvl, tl), "interaction": (inter, ti), "n": n}
            lines.append("%s | %s | %d | %+.3f (%.1f) | %+.3f (%.1f)"
                         % (tag, gender, n, lvl, tl, inter, ti))
    # R1-R3, reconciled: a direction one diagnostic names and another contradicts
    # is DROPPED and reported, never averaged away.
    readings = [v["reading"] for v in branch["q1"].values()]
    q1_decay = {g: ("down" if branch["q1"].get(g, {}).get("reading") == "fresh-concentrated"
                    else "up" if branch["q1"].get(g, {}).get("reading") == "old-concentrated"
                    else None) for g in GENDERS}
    q3_decay = {}
    for g in GENDERS:
        v = branch["q3"].get(g)
        if v is None:
            q3_decay[g] = None
            continue
        inter, ti = v["interaction"]
        q3_decay[g] = ("down" if (ti <= -2 and inter <= 0)
                       else "up" if (ti >= 2 and inter > 0) else None)
    decay = {}
    for g in GENDERS:
        a, b = q1_decay.get(g), q3_decay.get(g)
        decay[g] = (a if a == b else "contradiction") if (a and b) else (a or b)
    prior = {}
    for g in GENDERS:
        v = branch["q2"].get(g)
        prior[g] = None if v is None else (
            "yes" if (v["interaction"][1] <= -2 and v["interaction"][0] <= 0)
            else "no" if (v["interaction"][1] >= 2 and v["interaction"][0] > 0) else None)
    gain = {g: branch["q1"].get(g, {}).get("reading") == "equal-positive" for g in GENDERS}

    levers, notes = [], []
    if "contradiction" in decay.values():
        notes.append("decay DROPPED: Q1 and Q3 disagree for %s (Q1 %s / Q3 %s)"
                     % (",".join(g for g in GENDERS if decay[g] == "contradiction"),
                        {g: q1_decay[g] for g in GENDERS}, {g: q3_decay[g] for g in GENDERS}))
    elif "down" in decay.values() and "up" not in decay.values():
        levers.append("shorter form half-life (jump.form_halflife_days DOWN) [%s]"
                      % ",".join(g for g in GENDERS if decay[g] == "down"))
    elif "up" in decay.values() and "down" not in decay.values():
        levers.append("longer form half-life (jump.form_halflife_days UP) [%s]"
                      % ",".join(g for g in GENDERS if decay[g] == "up"))
    elif "down" in decay.values() and "up" in decay.values():
        notes.append("decay DROPPED: the genders point in opposite directions")
    if "yes" in prior.values() and "no" not in prior.values():
        levers.append("mu prior (jump.skill_n0 DOWN) [Q2 %s]"
                      % ",".join(g for g in GENDERS if prior[g] == "yes"))
    elif "no" in prior.values():
        notes.append("mu prior DROPPED: Q2 rules it out for %s"
                     % ",".join(g for g in GENDERS if prior[g] == "no"))
    if any(gain.values()) and not any(r in ("fresh-concentrated", "old-concentrated") for r in readings):
        levers.append("global gain (jump.form_gain) [Q1 equal-positive %s]"
                      % ",".join(g for g in GENDERS if gain[g]))
    elif not any(gain.values()):
        notes.append("global gain NOT supported: Q1 reads %s"
                     % ", ".join("%s=%s" % (g, branch["q1"].get(g, {}).get("reading")) for g in GENDERS))
    if not levers:
        levers = ["STOP: no lever reaches the pre-registered bar; do not run the gate"]
    branch["lever"], branch["notes"] = levers, notes
    branch["decay"], branch["prior"], branch["gain"] = decay, prior, gain
    lines += ["- decay directions (Q1/Q3): %s" % decay,
              "- mu-prior reading (Q2): %s" % prior,
              "- global-gain reading (Q1): %s" % gain]
    lines += list(notes)
    return lines, branch


# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------

def _md_table(df, cols, float_cols=()):
    out = ["| " + " | ".join(cols) + " |", "|" + "|".join(["---"] * len(cols)) + "|"]
    for _, r in df.iterrows():
        cells = []
        for c in cols:
            v = r[c]
            if c in float_cols and np.isfinite(v):
                cells.append("%+.3f" % v)
            elif c in ("n_rows", "n_clusters") and np.isfinite(v):
                cells.append("%d" % int(v))
            elif pd.isna(v):
                cells.append("")
            else:
                cells.append(str(v))
        out.append("| " + " | ".join(cells) + " |")
    return out


def report(frame, q1_df, q2_df, q3_df, q2_buckets_df, lines, branch, path, meta):
    L = ["# Under-reaction diagnostics (pre-registered, research only)", "",
         "Rules were fixed in the module docstring of `scripts/pdfdiag/underreaction.py` before",
         "the run; they are restated here so the verdict cannot move afterwards. Target is the",
         "card-faithful residual `next_resid = next_z - jump_mean`; cluster = the next race;",
         "dev seasons only (2020, 2021, 2022, 2026). 2023/24 are not read here.", "",
         "Frame: `%s` (md5 `%s`), read %s. Nothing was changed in models, config or cards."
         % (meta["frame"], meta["frame_md5"], meta["created"]), "",
         "## Sample", ""]
    dev = frame[frame["split"] == "dev"]
    L.append("- dev rows: %d (M %d, W %d); with a next-race target: %d"
             % (len(dev), (dev["gender"] == "M").sum(), (dev["gender"] == "W").sum(),
                int(np.isfinite(dev["next_resid"].to_numpy(float)).sum())))
    L.append("- median gap to the next race: %s days (share > 14 days: %.1f%%)"
             % (meta["median_gap"], 100 * meta["gap_share"]))
    L += ["", "## Q1 - concentration in the freshest jumps", "",
          "`next_resid ~ 0 + j1 + j2 + j3`, pooled dev, three jumps available.", ""]
    t1 = q1_df[(q1_df["sample"] == "three_jumps") & (q1_df["season"].isna())]
    if len(t1):
        piv = {}
        for _, r in t1.iterrows():
            if r["term"] in ("j1", "j2", "j3"):
                piv[(r["gender"], r["term"])] = r
        rows = []
        for gender in GENDERS:
            if not all((gender, j) in piv for j in ("j1", "j2", "j3")):
                continue
            r1, r2, r3 = piv[(gender, "j1")], piv[(gender, "j2")], piv[(gender, "j3")]
            w = t1[(t1["gender"] == gender) & (t1["term"] == "wald_equal_p")]
            dd = t1[(t1["gender"] == gender) & (t1["term"] == "D_j1_minus_rest")]
            rows.append({"gender": gender, "n": int(r1["n_rows"]),
                         "j1": "%+.3f (%+.1f)" % (r1["coef"], r1["t"]),
                         "j2": "%+.3f (%+.1f)" % (r2["coef"], r2["t"]),
                         "j3": "%+.3f (%+.1f)" % (r3["coef"], r3["t"]),
                         "wald": "%.3f" % float(w["coef"].iloc[0]) if len(w) else "",
                         "D": "%+.3f (%+.1f)" % (dd["coef"].iloc[0], dd["t"].iloc[0]) if len(dd) else ""})
        L += _md_table(pd.DataFrame(rows), ["gender", "n", "j1", "j2", "j3", "wald", "D"])
    se = q1_df[(q1_df["sample"] == "three_jumps") & (q1_df["season"].notna())]
    if len(se):
        L += ["", "Per dev season (same specification):", ""]
        rows = []
        for (gender, season), g in se[se["term"].isin(["j1", "j2", "j3"])].groupby(["gender", "season"]):
            r = {"gender": gender, "season": int(season)}
            for _, q in g.iterrows():
                r[q["term"]] = "%+.3f (%+.1f)" % (q["coef"], q["t"])
            rows.append(r)
        L += _md_table(pd.DataFrame(rows), ["gender", "season", "j1", "j2", "j3"])
    L += ["", "## Q2 - experience", "",
          "`next_resid ~ 0 + x_total + x_total * (min(n_mu, 40) / 10)`, pooled dev.", ""]
    L += _md_table(q2_df[(q2_df["sample"] == "pdf_total") & (q2_df["season"].isna())],
                   ["gender", "term", "coef", "t", "n_rows"], float_cols=("coef", "t"))
    se2 = q2_df[(q2_df["sample"] == "pdf_total") & (q2_df["season"].notna())]
    if len(se2):
        L += ["", "Per dev season (same form):", ""]
        rows = []
        for (gender, season), g in se2[se2["term"].isin(["t", "t_x"])].groupby(["gender", "season"]):
            r = {"gender": gender, "season": int(season)}
            for _, q in g.iterrows():
                r[q["term"]] = "%+.3f (%+.1f)" % (q["coef"], q["t"])
            rows.append(r)
        L += _md_table(pd.DataFrame(rows), ["gender", "season", "t", "t_x"])
    if len(q2_buckets_df):
        L += ["", "DESCRIPTIVE (not a decision rule): the level gap by the model's cumulative jump count.", "",
              "`n_mu` is cumulative over the replay window (mean %s), so the linear form above is a local"
              " approximation and its intercept is an extrapolation, not a level." % meta["n_mu_note"], ""]
        L += _md_table(q2_buckets_df, ["gender", "bucket", "coef", "t", "n_rows"],
                       float_cols=("coef", "t"))
    L += ["", "## Q3 - staleness", "",
          "`next_resid ~ 0 + x_total + x_total * 1[next_days > 14]`, pooled dev.", ""]
    L += _md_table(q3_df[q3_df["sample"] == "pdf_total"],
                   ["gender", "term", "coef", "t", "n_rows"], float_cols=("coef", "t"))
    L += ["", "## Decision (R1-R3, applied mechanically)", ""]
    L += ["- " + x for x in lines]
    L += ["", "**Levers that reach the pre-registered bar:** " + "; ".join(branch["lever"]), "",
          "Next step: only a lever above is carried to the dense jump-level score"
          " (`scripts/jump_dense_score.R`) and then, if that clears its own bar, to ONE"
          " card-faithful race-level gate run. Nothing in the model changes here.", ""]
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(L) + "\n")


def _md5(path):
    import hashlib
    with open(path, "rb") as fh:
        return hashlib.md5(fh.read()).hexdigest()


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--frame", required=True, help="directory holding frame.csv and frame_M/frame_W")
    ap.add_argument("--out", default=None)
    a = ap.parse_args(argv)
    frame_path = os.path.join(a.frame, "frame.csv")
    if not os.path.exists(frame_path):
        raise SystemExit("missing %s: rebuild the frame (see the module docstring)" % frame_path)
    out_dir = a.out or os.path.join("outputs", "experiments", "underreact-01")
    os.makedirs(out_dir, exist_ok=True)
    frame = pd.read_csv(frame_path, dtype={"race_id": str, "next_race_id": str, "fis_code": str},
                        low_memory=False)
    frame["date"] = pd.to_datetime(frame["date"])
    jumps = {g: load_jumps(a.frame, g) for g in GENDERS}
    q1_df, q1_dec = q1(frame, pd.concat([jumps["M"], jumps["W"]], ignore_index=True), out_dir)
    q2_df, q2_dec, q2_buckets_df = q2(frame, out_dir)
    q3_df, q3_dec = q3(frame, out_dir)
    lines, branch = decide(q1_dec, q2_dec, q3_dec)
    dev = frame[frame["split"] == "dev"]
    meta = {"frame": frame_path, "frame_md5": _md5(frame_path),
            "n_mu_note": "%.0f men / %.0f women" % (
                float(dev[dev["gender"] == "M"]["n_mu"].mean()),
                float(dev[dev["gender"] == "W"]["n_mu"].mean())),
            "created": pd.Timestamp.now().strftime("%Y-%m-%d %H:%M"),
            "median_gap": ("%g" % float(dev["next_days"].median())),
            "gap_share": float((dev["next_days"] > GAP_DAYS).mean())}
    pd.DataFrame([{"key": k, "value": str(v)} for k, v in meta.items()]).to_csv(
        os.path.join(out_dir, "meta.csv"), index=False)
    report(frame, q1_df, q2_df, q3_df, q2_buckets_df, lines, branch,
           os.path.join(out_dir, "underreaction.md"), meta)
    print("Q1 %d rows, Q2 %d rows, Q3 %d rows -> %s"
          % (len(q1_df), len(q2_df), len(q3_df), os.path.join(out_dir, "underreaction.md")))
    for x in lines:
        print("  " + x)
    print("levers: " + "; ".join(branch["lever"]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
