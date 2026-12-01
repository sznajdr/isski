"""Grounding the "component module layer" idea in measurement, before any design.

Three questions decide whether a style/length/speed/compensation layer can make
the model better, and all three are answerable offline on the batch-3 frame:

1. Does the card's sigma describe its own innovation? Under a calibrated model
   `e = (z1 - mean) / sigma` is unit-variance and independent of sigma.
2. How much does any dispersion correction buy with NO PDF data at all? (a
   global scale on log-sigma, fitted on dev, judged on confirmation)
3. Does the athlete's own component mix predict the size of the innovation
   beyond sigma — dispersion information the residual history cannot see?
   Trailing features only, strictly earlier dates.

Context recorded here as a code fact, not an assumption: in blend mode
(production default, R/predict.R `predict_blend_card`) Win/Top3/Top10 come from
the Plackett-Luce link on the blend score and H2H from its logistic difference,
so `sigma` enters ONLY `Final%`. Sigma can therefore reach the gated metrics
(winner and H2H log-loss) only indirectly, through the state-update gain.

Usage: py scripts/pdfdiag/module_grounding.py --frame outputs/experiments/pdfdiag-01
"""

import argparse
import os
import sys

import numpy as np
import pandas as pd
from scipy import optimize, stats as sps

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from pdfdiag import features as F  # noqa: E402
from pdfdiag import stats  # noqa: E402

DEV = [2020, 2021, 2022, 2026]
CONF = [2023, 2024]
NU = 4
T_SCALE = np.sqrt((NU - 2) / NU)     # unit-variance t4 scale (same as the model's sigma_clip_target)
TRAIL = 10


def jump_level(frame_dir, pdf_dir, genders=("M", "W")):
    """Every jump the model saw, with its PDF components where available."""
    z = []
    for g in genders:
        d = pd.read_csv(os.path.join(frame_dir, f"frame_{g}", "jumps_z.csv"), dtype={"race_id": str})
        d["gender"] = g
        z.append(d)
    z = pd.concat(z, ignore_index=True)
    for c in ("fis_code",):
        z[c] = z[c].astype("int64")
    z["round"] = z["round"].astype(int)
    z["date"] = pd.to_datetime(z["date"])

    v = pd.read_csv(os.path.join(pdf_dir, "jumps_validated.csv"), dtype={"race_id": str}, low_memory=False)
    dup = v["duplicate_identity"].astype(str).str.lower().isin(["false", "0"])
    v = v[(v["status"] == "OK") & (v["identity_status"] == "resolved_bib") & dup].copy()
    v["round"] = v["round"].astype(int)
    comp = F.pdf_components(v, round_n=None)          # every round, not just round 1
    comp["round"] = comp["round"].astype(int)
    m = z.merge(comp[["race_id", "round", "fis_code", "x_distance", "x_style", "x_gate", "x_wind",
                      "x_total"]], on=["race_id", "round", "fis_code"], how="left")
    m["comp_abs"] = m["x_gate"].abs() + m["x_wind"].abs()
    return m


def trailing(m, cols, window=TRAIL):
    """Per (athlete, date): mean/SD of each column over the last `window` EARLIER dates."""
    x = m[["fis_code", "date"] + cols].copy()
    day = x.groupby(["fis_code", "date"], as_index=False)[cols].mean().sort_values(["fis_code", "date"])
    out = {}
    for c in cols:
        g = day.groupby("fis_code")[c]
        out[c + "_tmean"] = g.transform(lambda s: s.shift(1).rolling(window, min_periods=1).mean())
        out[c + "_tsd"] = g.transform(lambda s: s.shift(1).rolling(window, min_periods=2).std())
    return pd.concat([day[["fis_code", "date"]],
                      pd.DataFrame(out, index=day.index)], axis=1)


def nll(e, nu=NU):
    """Mean negative log-density of `e` under a unit-variance t_nu (the model's noise)."""
    e = np.asarray(e, float)
    e = e[np.isfinite(e)]
    return float(-np.mean(sps.t.logpdf(e / T_SCALE, nu) - np.log(T_SCALE)))


def nll_scaled(e, k):
    """Same, when sigma is multiplied by k: e/k is the standardized residual.

    The Jacobian (+ log k) must be in the density, otherwise the likelihood is
    maximized by collapsing the scale towards zero.
    """
    e = np.asarray(e, float)
    e = e[np.isfinite(e)]
    return float(-np.mean(sps.t.logpdf(e / (k * T_SCALE), NU) - np.log(T_SCALE) - np.log(k)))


def fit_global_scale(e):
    r = optimize.minimize_scalar(lambda k: nll_scaled(e, np.exp(k)), bounds=(-1.5, 1.5), method="bounded")
    return float(np.exp(r.x)), float(r.fun)


def calibration_table(d, by="jump_sigma", q=5):
    d = d[np.isfinite(d["e"]) & np.isfinite(d[by])].copy()
    d["bucket"] = pd.qcut(d[by], q, labels=False, duplicates="drop")
    return (d.groupby("bucket")
              .agg(n=("e", "size"), sigma=("jump_sigma", "mean"),
                   mean_abs_e=("e", lambda s: float(np.mean(np.abs(s)))),
                   sd_e=("e", "std"),
                   share_gt2=("e", lambda s: float(np.mean(np.abs(s) > 2))))
              .reset_index())


def nll_vec(e, k):
    """Mean negative log-density with a per-observation sigma multiplier k (Jacobian included)."""
    e = np.asarray(e, float)
    k = np.asarray(k, float)
    ok = np.isfinite(e) & np.isfinite(k) & (k > 0)
    return float(-np.mean(sps.t.logpdf(e[ok] / (k[ok] * T_SCALE), NU)
                          - np.log(T_SCALE) - np.log(k[ok])))


def dispersion_fit(d, feats):
    X = np.column_stack([np.ones(len(d))] + [d[f].to_numpy(float) for f in feats])
    e = d["e"].to_numpy(float)
    r = optimize.minimize(lambda th: nll_vec(e, np.exp(X @ th)), np.zeros(X.shape[1]),
                          method="Nelder-Mead", options=dict(maxiter=8000, xatol=1e-7, fatol=1e-10))
    return r.x, float(r.fun)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--frame", required=True)
    ap.add_argument("--pdf", default=os.path.join("outputs", "pdf_full"))
    a = ap.parse_args(argv)
    out_dir = a.frame

    frame = pd.read_csv(os.path.join(a.frame, "frame.csv"), dtype={"race_id": str, "next_race_id": str})
    frame["date"] = pd.to_datetime(frame["date"])
    frame["e"] = (frame["outcome_z1"] - frame["jump_mean"]) / frame["jump_sigma"]
    rows = []

    # ---------- 1. is sigma calibrated? ------------------------------------
    base = frame[np.isfinite(frame["e"]) & frame["season"].isin(DEV + CONF)]
    tab = calibration_table(base)
    tab.to_csv(os.path.join(out_dir, "grounding_sigma_calibration.csv"), index=False)
    ideal = nll(np.random.default_rng(1).standard_t(NU, 400000) * T_SCALE)
    print("== 1. innovation |e| by predicted-sigma quintile")
    print("   a calibrated model: mean|e| flat across quintiles, sd_e = 1, share(|e|>2) constant")
    print(tab.round(3).to_string(index=False))
    print(f"   a correctly specified unit-variance t4 would average {ideal:.4f} nats (MC 400k)")
    sd_e = float(np.std(base["e"]))
    print(f"   empirical sd of e {sd_e:.3f}; a normal with that sd averages "
          f"{float(-np.mean(sps.norm.logpdf(base['e'], 0, sd_e))):.4f} nats")

    dev = frame[frame["season"].isin(DEV) & np.isfinite(frame["e"])]
    conf = frame[frame["season"].isin(CONF) & np.isfinite(frame["e"])]
    print(f"   baseline NLL: dev {nll(dev['e']):.4f}  conf {nll(conf['e']):.4f}")
    rows.append(dict(model="baseline (no change)", dev_nll=nll(dev["e"]), conf_nll=nll(conf["e"]), params=0))

    # ---------- 2. free dispersion correction, no PDF data -----------------
    k, dev_k = fit_global_scale(dev["e"])
    rows.append(dict(model=f"global sigma x{k:.3f}", dev_nll=dev_k, conf_nll=nll_scaled(conf["e"], k), params=1))
    scales = {g: fit_global_scale(dev[dev["gender"] == g]["e"])[0] for g in ("M", "W")}
    dev_pg = sum(nll_scaled(dev[dev["gender"] == g]["e"], scales[g]) * (dev["gender"] == g).sum()
                 for g in ("M", "W")) / len(dev)
    conf_pg = sum(nll_scaled(conf[conf["gender"] == g]["e"], scales[g]) * (conf["gender"] == g).sum()
                  for g in ("M", "W")) / len(conf)
    rows.append(dict(model=f"per-gender (M x{scales['M']:.3f}, W x{scales['W']:.3f})",
                     dev_nll=dev_pg, conf_nll=conf_pg, params=2))
    print("\n== 2. dispersion correction available with no PDF data at all")
    for r in rows[-2:]:
        print(f"   {r['model']:38s} dev {r['dev_nll']:.4f}  conf {r['conf_nll']:.4f}")

    # ---------- 3. does the component mix add dispersion information? ------
    jl = jump_level(a.frame, a.pdf)
    tr = trailing(jl, ["x_style", "x_distance", "comp_abs"])
    feats = ["comp_abs_tmean", "comp_abs_tsd", "x_style_tmean", "x_style_tsd", "x_distance_tmean"]
    keep = ["fis_code", "date"] + feats
    frame = frame.merge(tr[keep], on=["fis_code", "date"], how="left")
    frame["has_mix"] = frame[feats].notna().all(axis=1)
    d3 = frame[frame["season"].isin(DEV) & frame["has_mix"] & np.isfinite(frame["e"])].copy()
    c3 = frame[frame["season"].isin(CONF) & frame["has_mix"] & np.isfinite(frame["e"])].copy()
    mu_sd = {c: (d3[c].mean(), d3[c].std()) for c in feats}
    for c in feats:
        mu, sd = mu_sd[c]
        sd = sd if sd and sd > 0 else 1.0
        d3[c] = (d3[c] - mu) / sd
        c3[c] = (c3[c] - mu) / sd

    d3["log_sigma"] = np.log(d3["jump_sigma"])
    d3["abs_e"] = d3["e"].abs()
    fit = stats.ols_cluster(d3["abs_e"], d3[["log_sigma"] + feats].to_numpy(float), d3["race_id"],
                            names=["log_sigma"] + feats, add_const=True)
    print("\n== 3. |e| ~ log(sigma) + trailing component mix  (dev, clustered by race)")
    print("   log_sigma < 0 would BE the compression; mix terms test whether the components explain it")
    for i, nm in enumerate(fit["names"]):
        print(f"   {nm:18s} {fit['beta'][i]:+.4f}  se {fit['se'][i]:.4f}  t {fit['t'][i]:+.2f}")
    print(f"   n {fit['n']}  clusters {fit['n_clusters']}  r2 {fit['r2']:.4f}")

    k3, _ = fit_global_scale(d3["e"])
    theta, dev_mix = dispersion_fit(d3, feats)
    Xc = np.column_stack([np.ones(len(c3))] + [c3[f].to_numpy(float) for f in feats])
    conf_mix = nll_vec(c3["e"].to_numpy(float), np.exp(Xc @ theta))
    rows.append(dict(model="mix cohort, global scale", dev_nll=nll_scaled(d3["e"], k3),
                     conf_nll=nll_scaled(c3["e"], k3), params=1))
    rows.append(dict(model="mix cohort, component mix", dev_nll=dev_mix, conf_nll=conf_mix,
                     params=len(feats) + 1))
    pd.DataFrame(rows).to_csv(os.path.join(out_dir, "grounding_dispersion.csv"), index=False)
    print(f"\n   mix cohort rows: dev {len(d3)}, conf {len(c3)}")
    print(f"   global scale     dev {nll_scaled(d3['e'], k3):.4f}  conf {nll_scaled(c3['e'], k3):.4f}")
    print(f"   component mix    dev {dev_mix:.4f}  conf {conf_mix:.4f}")
    print(f"   theta (const + {len(feats)} features) {np.round(theta, 4).tolist()}")
    print(f"\n   => out-of-sample gain of the mix over a plain global scale on the same rows: "
          f"{nll_scaled(c3['e'], k3) - conf_mix:+.4f} nats/jump")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
