"""Assemble the PDF diagnostic frame from the card-faithful field exports.

Input (produced by ``scripts/pdf_frame.R``, one directory per gender):

    <frame>/frame_M/field_*.csv   one CSV per race: entrants, Elo, jump state,
                                  blend, reference metrics
    <frame>/frame_M/jumps_z.csv   the model's own within-round z per race/round

Plus the frozen PDF extraction in ``outputs/pdf_full``. Output: one athlete-race
CSV where every row is "what the card knew before race r about this athlete"
plus "what the PDF says about r's own round-1 jump" plus "what happened in the
athlete's next race". Nothing from a later date is ever used as a predictor.

Usage: py scripts/pdfdiag/build.py --frame outputs/experiments/pdfdiag-01 \
           --pdf outputs/pdf_full --out outputs/experiments/pdfdiag-01
"""

import argparse
import glob
import hashlib
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from pdfdiag import features as F  # noqa: E402


def _md5(path):
    h = hashlib.md5()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_fields(frame_dir, genders):
    rows = []
    for g in genders:
        files = sorted(glob.glob(os.path.join(frame_dir, f"frame_{g}", "field_*.csv")))
        if not files:
            raise SystemExit(f"no field CSVs under {frame_dir}/frame_{g}")
        for f in files:
            d = pd.read_csv(f, dtype={"race_id": str})
            rows.append(d)
    f = pd.concat(rows, ignore_index=True)
    f["race_id"] = f["race_id"].astype(str)
    f["fis_code"] = f["fis_code"].astype("int64")
    f["date"] = pd.to_datetime(f["date"])
    for c in ["jump_mu", "jump_form", "jump_hill", "jump_mean", "jump_sigma", "z_prod",
              "z_jump", "s_blend", "rank"]:
        f[c] = pd.to_numeric(f[c], errors="coerce")
    return f


def load_model_z(frame_dir, genders):
    out = []
    for g in genders:
        p = os.path.join(frame_dir, f"frame_{g}", "jumps_z.csv")
        d = pd.read_csv(p, dtype={"race_id": str})
        out.append(d[d["round"] == 1])
    z = pd.concat(out, ignore_index=True)
    z["race_id"] = z["race_id"].astype(str)
    z["fis_code"] = z["fis_code"].astype("int64")
    return z[["race_id", "fis_code", "z", "pts"]].rename(columns={"z": "outcome_z1", "pts": "pts_r1"})


def load_judge_dispersion(pdf_dir):
    """SD of the five judge marks per validated jump (5 marks, high/low dropped)."""
    jp = os.path.join(pdf_dir, "judges_validated.csv")
    if not os.path.exists(jp):
        return pd.DataFrame(columns=["race_id", "fis_code", "judge_sd", "judge_range"])
    j = pd.read_csv(jp, dtype={"race_id": str})
    g = j.groupby(["race_id", "round", "bib"])["raw_mark"]
    disp = g.agg(judge_sd="std", judge_range=lambda s: s.max() - s.min()).reset_index()
    vp = os.path.join(pdf_dir, "jumps_validated.csv")
    v = pd.read_csv(vp, dtype={"race_id": str}, usecols=["race_id", "round", "bib", "fis_code"])
    v = v[v["round"] == 1].drop_duplicates(["race_id", "round", "bib"])
    m = disp.merge(v, on=["race_id", "round", "bib"], how="inner")
    m["fis_code"] = m["fis_code"].astype("int64")
    return m[["race_id", "fis_code", "judge_sd", "judge_range"]]


def build(frame_dir, pdf_dir, out_dir, genders=("M", "W")):
    fields = load_fields(frame_dir, genders)
    z = load_model_z(frame_dir, genders)
    frame = fields.merge(z, on=["race_id", "fis_code"], how="left", validate="one_to_one")

    # --- PDF composition, round 1 only -------------------------------------
    vp = os.path.join(pdf_dir, "jumps_validated.csv")
    jumps = pd.read_csv(vp, dtype={"race_id": str}, low_memory=False)
    dup = jumps["duplicate_identity"].astype(str).str.lower().isin(["false", "0"])
    jumps = jumps[(jumps["status"] == "OK") & (jumps["identity_status"] == "resolved_bib") & dup]
    jumps["round"] = jumps["round"].astype(int)
    comp = F.pdf_components(jumps)
    comp = F.speed_features(comp)
    # a jump's date is its race date (round 1 is that day); needed for the
    # athlete's own trailing speed norm, which never uses the same date
    comp = comp.merge(fields[["race_id", "date"]].drop_duplicates("race_id"),
                      on="race_id", how="left")
    comp["speed_dev"] = F.athlete_deviation(comp, "speed_z")
    disp = load_judge_dispersion(pdf_dir)
    comp = comp.merge(disp, on=["race_id", "fis_code"], how="left")

    keep = ["race_id", "fis_code", "x_distance", "x_style", "x_gate", "x_wind", "x_total",
            "comp_abs", "round_sd", "round_rows", "speed_z", "speed_dev", "eff_z",
            "judge_sd", "judge_range"]
    frame = frame.merge(comp[keep], on=["race_id", "fis_code"], how="left", validate="one_to_one")
    frame["pdf"] = frame["x_total"].notna()

    # --- model innovation for this race's own round-1 jump -----------------
    frame["e"] = (frame["outcome_z1"] - frame["jump_mean"]) / frame["jump_sigma"]

    # --- next-race target -------------------------------------------------
    frame = F.add_targets(frame)
    frame["split"] = np.select(
        [frame["season"] == 2025, frame["season"].isin([2023, 2024]),
         frame["season"].isin([2020, 2021, 2022, 2026])],
        ["fit", "confirmation", "dev"], default="other")

    os.makedirs(out_dir, exist_ok=True)
    fp = os.path.join(out_dir, "frame.csv")
    frame.to_csv(fp, index=False)

    cov = (frame.groupby(["gender", "season", "split"])
                .agg(races=("race_id", "nunique"), rows=("fis_code", "size"),
                     pdf_rows=("pdf", "sum"), with_target=("next_resid", lambda s: int(np.isfinite(s).sum())))
                .reset_index())
    cov["pdf_share"] = (cov["pdf_rows"] / cov["rows"]).round(4)
    cov.to_csv(os.path.join(out_dir, "coverage.csv"), index=False)

    prov = pd.DataFrame({"file": [vp, os.path.join(pdf_dir, "judges_validated.csv")],
                         "md5": [_md5(vp), _md5(os.path.join(pdf_dir, "judges_validated.csv"))]})
    prov.to_csv(os.path.join(out_dir, "pdf_inputs_md5.csv"), index=False)

    # What a within-round point is made of (for interpreting the coefficients).
    ctx = F.round_context(jumps)
    summ = pd.DataFrame({
        "stat": ["rounds", "mean_sd_total", "mean_sd_distance", "mean_sd_style", "mean_sd_wind",
                 "mean_sd_gate", "mean_corr_style_distance", "mean_corr_wind_distance_resid",
                 "share_distance", "share_style", "share_wind", "share_gate"],
        "value": [len(ctx), ctx["sd_total"].mean(), ctx["sd_distance"].mean(),
                  ctx["sd_style"].mean(), ctx["sd_wind"].mean(), ctx["sd_gate"].mean(),
                  ctx["corr_style_distance"].mean(), ctx["corr_wind_distance_resid"].mean(),
                  (ctx["sd_distance"] ** 2).mean() / (ctx["sd_total"] ** 2).mean(),
                  (ctx["sd_style"] ** 2).mean() / (ctx["sd_total"] ** 2).mean(),
                  (ctx["sd_wind"] ** 2).mean() / (ctx["sd_total"] ** 2).mean(),
                  (ctx["sd_gate"] ** 2).mean() / (ctx["sd_total"] ** 2).mean()]})
    summ.to_csv(os.path.join(out_dir, "component_context.csv"), index=False)
    return frame, cov


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--frame", required=True)
    ap.add_argument("--pdf", default=os.path.join("outputs", "pdf_full"))
    ap.add_argument("--out", required=True)
    ap.add_argument("--genders", default="M,W")
    a = ap.parse_args(argv)
    frame, cov = build(a.frame, a.pdf, a.out, tuple(a.genders.split(",")))
    print(f"frame rows {len(frame)}  races {frame['race_id'].nunique()}  pdf rows {int(frame['pdf'].sum())}")
    print(cov.to_string(index=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
