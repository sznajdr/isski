"""Pre-registered PDF diagnostics B1-B3 (research only, no adoption).

Each diagnostic answers one falsifiable question about the jump model's state
update, measured against the card-faithful residual (what the live card does not
already explain). The stop rules below were fixed BEFORE any result was seen and
are re-stated in the output so the verdict cannot move afterwards.

B1 composition   next_resid ~ 0 + x_distance + x_style + x_gate + x_wind
                 Stop if the four coefficients are equal (Wald p > 0.05): then
                 the 1:1:1:1 weighting inside the round points is not what limits
                 the model. If they differ, report which part carries.
B2 reliability   next_resid ~ e + e:comp_abs + comp_abs
                 Stop if |e:comp_abs| < 0.1 or |t| < 2: a heavily compensated
                 jump is then no less informative than a clean one.
B3 speed         next_resid ~ speed_z | speed_dev | eff_z | x_total + speed_dev + eff_z
                 Stop if |beta| < 0.05 z and |t| < 2: no usable speed signal.

Usage: py scripts/pdfdiag/diagnose.py --frame outputs/experiments/pdfdiag-01
"""

import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from pdfdiag import stats  # noqa: E402

DEV = [2020, 2021, 2022, 2026]
FIT = [2025]
CONF = [2023, 2024]
GENDERS = ["M", "W"]


def b4_exploratory(frame, out_dir):
    """EXPLORATORY, added after B1-B3 were read: judge disagreement as a signal.

    Not pre-registered and not part of the adoption case. It closes the fourth
    PDF channel (individual judges' marks) so the record is complete: the five
    marks give both a level (already in the total) and a dispersion (how
    contested the jump was).
    """
    f = frame.copy()
    f["jsd_z"] = f.groupby("race_id")["judge_sd"].transform(
        lambda s: (s - s.mean()) / s.std() if s.std() and np.isfinite(s.std()) else np.nan)
    rows = []
    for gender in GENDERS:
        for split, seasons in (("dev", DEV), ("fit", FIT), ("conf", CONF)):
            d = f[(f["gender"] == gender) & f["season"].isin(seasons) & f["pdf"]]
            for tag, xs in (("jsd_z", ["jsd_z"]), ("x_total + jsd_z", ["x_total", "jsd_z"])):
                got = _fit(d, "next_resid", xs, add_const=True)
                if got is None:
                    continue
                for r in _row("B4_judges", split, gender, got[0], got[1]):
                    r["spec"] = tag
                    rows.append(r)
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "b4_judges_exploratory.csv"), index=False)
    return df


def _fit(df, y, xs, cluster="next_race_id", add_const=False):
    d = df[np.isfinite(df[y])].copy()
    d = d[np.all(np.isfinite(d[xs].to_numpy(float)), axis=1)]
    if len(d) < 40:
        return None
    return stats.ols_cluster(d[y], d[xs], d[cluster], names=xs, add_const=add_const), len(d)


def _row(tag, split, gender, fit, n, extra=None):
    r = {"diagnostic": tag, "split": split, "gender": gender, "n_rows": n,
         "n_clusters": int(fit["n_clusters"]), "term": None, "coef": None, "se": None,
         "t": None, "p": None}
    out = []
    for i, nm in enumerate(fit["names"]):
        rr = dict(r)
        rr.update(term=nm, coef=float(fit["beta"][i]), se=float(fit["se"][i]),
                  t=float(fit["t"][i]), p=float(fit["p"][i]))
        if extra:
            rr.update(extra)
        out.append(rr)
    return out


def b1(frame, out_dir):
    """Composition: which part of a jump's score does the future react to?"""
    rows = []
    for gender in GENDERS:
        for split, seasons in (("dev", DEV), ("fit", FIT), ("conf", CONF)):
            d = frame[(frame["gender"] == gender) & frame["season"].isin(seasons) & frame["pdf"]]
            xs = ["x_distance", "x_style", "x_gate", "x_wind"]
            got = _fit(d, "next_resid", xs)
            if got is None:
                continue
            fit, n = got
            rows += _row("B1", split, gender, fit, n)
            w = stats.wald_equal(fit, [0, 1, 2, 3])
            rows.append({"diagnostic": "B1", "split": split, "gender": gender, "n_rows": n,
                         "n_clusters": int(fit["n_clusters"]), "term": "wald_equal_p",
                         "coef": float(w["p"]), "se": np.nan, "t": float(w["stat"]), "p": np.nan})
            # pooled reaction to the total, for scale only
            got_t = _fit(d, "next_resid", ["x_total"])
            if got_t is not None:
                rows += _row("B1_total", split, gender, got_t[0], got_t[1])
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "b1_components.csv"), index=False)
    return df


def b2(frame, out_dir):
    """Reliability: does heavy wind/gate compensation make a jump less informative?"""
    f = frame.copy()
    f["comp_z"] = np.nan
    for g in GENDERS:
        m = f["gender"] == g
        v = f.loc[m, "comp_abs"]
        f.loc[m, "comp_z"] = (v - v.mean()) / v.std()
    f["e_x_comp"] = f["e"] * f["comp_z"]
    f["tot_x_comp"] = f["x_total"] * f["comp_z"]
    rows = []
    for gender in GENDERS:
        for split, seasons in (("dev", DEV), ("fit", FIT), ("conf", CONF)):
            d = f[(f["gender"] == gender) & f["season"].isin(seasons) & f["pdf"]]
            got = _fit(d, "next_resid", ["e", "comp_z", "e_x_comp"])
            if got is None:
                continue
            rows += _row("B2_e", split, gender, got[0], got[1])
            got2 = _fit(d, "next_resid", ["x_total", "comp_z", "tot_x_comp"])
            if got2 is not None:
                rows += _row("B2_total", split, gender, got2[0], got2[1])
            # variance side: is the next race harder to call after a compensated jump?
            d = d.assign(abs_next_resid=d["next_resid"].abs())
            got3 = _fit(d, "abs_next_resid", ["comp_z"])
            if got3 is not None:
                rows += _row("B2_dispersion", split, gender, got3[0], got3[1])
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "b2_reliability.csv"), index=False)
    return df


def b3(frame, out_dir):
    """Speed as a deviation from the athlete's own norm, not as a level."""
    rows = []
    specs = {"speed_z (level)": ["speed_z"],
             "speed_dev (own norm)": ["speed_dev"],
             "eff_z (speed->distance)": ["eff_z"],
             "joint + total control": ["x_total", "speed_dev", "eff_z"]}
    for gender in GENDERS:
        for split, seasons in (("dev", DEV), ("fit", FIT), ("conf", CONF)):
            d = frame[(frame["gender"] == gender) & frame["season"].isin(seasons) & frame["pdf"]]
            for tag, xs in specs.items():
                got = _fit(d, "next_resid", xs)
                if got is None:
                    continue
                for r in _row("B3", split, gender, got[0], got[1]):
                    r["spec"] = tag
                    rows.append(r)
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "b3_speed.csv"), index=False)
    return df


def stability(frame, out_dir):
    """Per-season refit of the headline coefficients (sign and size stability)."""
    rows = []
    specs = {"x_style": ["x_style"], "x_wind": ["x_wind"], "x_distance": ["x_distance"],
             "speed_dev": ["speed_dev"], "eff_z": ["eff_z"]}
    for gender in GENDERS:
        for term, xs in specs.items():
            for season in sorted(frame["season"].unique()):
                d = frame[(frame["gender"] == gender) & (frame["season"] == season) & frame["pdf"]]
                got = _fit(d, "next_resid", xs)
                if got is None:
                    continue
                i = got[0]["names"].index(xs[0])
                rows.append({"gender": gender, "term": term, "season": int(season),
                             "coef": float(got[0]["beta"][i]), "se": float(got[0]["se"][i]),
                             "n_rows": got[1], "n_races": int(d["next_race_id"].nunique())})
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "season_stability.csv"), index=False)
    return df


def robustness(frame, out_dir):
    """Confound checks for the two coefficients that are not obviously null.

    The next race is often the following day at the SAME venue, where wind and
    hill conditions persist. If a coefficient only exists for same-venue next
    races, it is conditions repeating, not a better read of the athlete.
    """
    rows = []
    for gender in GENDERS:
        for split, seasons in (("dev", DEV), ("conf", CONF), ("fit", FIT)):
            d = frame[(frame["gender"] == gender) & frame["season"].isin(seasons) & frame["pdf"]]
            away = d["next_elsewhere"].astype("boolean").fillna(False).to_numpy()
            for tag, sub in (("all", d), ("next_elsewhere", d[away]), ("next_same_venue", d[~away])):
                got = _fit(sub, "next_resid", ["x_distance", "x_style", "x_gate", "x_wind"])
                if got is not None:
                    for r in _row("R1_composition", split, gender, got[0], got[1]):
                        r["panel"] = tag
                        rows.append(r)
                got2 = _fit(sub, "next_resid", ["x_total", "eff_z"])
                if got2 is not None:
                    for r in _row("R2_eff_vs_total", split, gender, got2[0], got2[1]):
                        r["panel"] = tag
                        rows.append(r)
    df = pd.DataFrame(rows)
    df.to_csv(os.path.join(out_dir, "robustness.csv"), index=False)
    return df


def get(df, diag, split, gender, term):
    m = df[(df["diagnostic"] == diag) & (df["split"] == split) & (df["gender"] == gender) &
           (df["term"] == term)]
    return None if not len(m) else m.iloc[0]


def verdicts(b1d, b2d, b3d, out_path):
    lines = ["# PDF diagnostics B1-B3 — pre-registered stop rules and outcomes",
             "",
             "Stop rules were fixed before any result was seen (see the module docstring of",
             "`scripts/pdfdiag/diagnose.py`). A stop means the mechanism does not justify a model",
             "experiment; it is not evidence against the PDF data as a record.",
             ""]
    for split in ("dev", "conf"):
        lines.append(f"## {split.upper()}")
        lines.append("")
        lines.append("| diagnostic | gender | statistic | value | rule | outcome |")
        lines.append("|---|---|---|---|---|---|")
        for gender in GENDERS:
            w = get(b1d, "B1", split, gender, "wald_equal_p")
            if w is not None:
                stop = bool(w["coef"] > 0.05)
                lines.append(f"| B1 composition | {gender} | Wald p (equal coefficients) | "
                             f"{w['coef']:.4f} | stop if > 0.05 | {'STOP' if stop else 'continue'} |")
            ix = get(b2d, "B2_e", split, gender, "e_x_comp")
            if ix is not None:
                stop = bool(abs(ix["coef"]) < 0.1 or abs(ix["t"]) < 2)
                lines.append(f"| B2 reliability | {gender} | e x comp_abs coef (t) | "
                             f"{ix['coef']:+.3f} ({ix['t']:.2f}) | stop if \\|coef\\| < 0.1 or \\|t\\| < 2 | "
                             f"{'STOP' if stop else 'continue'} |")
            for gname in ("speed_z (level)", "speed_dev (own norm)", "eff_z (speed->distance)"):
                m = b3d[(b3d["diagnostic"] == "B3") & (b3d["split"] == split) &
                        (b3d["gender"] == gender) & (b3d["spec"] == gname)]
                m = m[m["term"] != "const"]
                if not len(m):
                    continue
                r = m.iloc[0]
                stop = bool(abs(r["coef"]) < 0.05 and abs(r["t"]) < 2)
                lines.append(f"| B3 speed | {gender} | {gname} coef (t) | {r['coef']:+.3f} ({r['t']:.2f}) | "
                             f"stop if \\|coef\\| < 0.05 and \\|t\\| < 2 | {'STOP' if stop else 'continue'} |")
        lines.append("")
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--frame", required=True, help="directory holding frame.csv")
    ap.add_argument("--out", default=None)
    a = ap.parse_args(argv)
    out_dir = a.out or a.frame
    frame = pd.read_csv(os.path.join(a.frame, "frame.csv"), dtype={"race_id": str, "next_race_id": str})
    b1d = b1(frame, out_dir)
    b2d = b2(frame, out_dir)
    b3d = b3(frame, out_dir)
    stability(frame, out_dir)
    robustness(frame, out_dir)
    b4_exploratory(frame, out_dir)
    verdicts(b1d, b2d, b3d, os.path.join(out_dir, "verdicts.md"))
    for name, d in (("B1", b1d), ("B2", b2d), ("B3", b3d)):
        print(f"{name}: {len(d)} coefficient rows")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
