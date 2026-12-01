"""Resolve identities, cross-check the cached HTML, classify rows, build coverage.

Reads the parser's raw CSVs plus per-race reference CSVs exported from the HTML race
caches (R exports them one race per process; see R/or_pdf.R). Identity resolution is
bib -> verified FIS code from the SAME race's official HTML (primary); exact token-set /
explicit-alias fallback replicates R normalize_name/resolve_athletes rules. Ambiguous or
unresolved identities stay visibly unresolved and are never guessed or published as
validated. Offline; no network.
"""
from __future__ import annotations
import argparse
import csv
import glob
import os
import re
import sys
import unicodedata

import pandas as pd

TOL_HTML = 0.10

# --- name normalisation mirroring R/utils.R normalize_name -------------------
_DIGRAPH = {"ä": "AE", "Ä": "AE", "ö": "OE", "Ö": "OE", "ø": "OE", "Ø": "OE",
            "ü": "UE", "Ü": "UE", "å": "AA", "Å": "AA", "ß": "SS"}


def normalize_name(x):
    x = str(x)
    for k, v in _DIGRAPH.items():
        x = x.replace(k, v)
    x = unicodedata.normalize("NFKD", x).encode("ascii", "ignore").decode("ascii")
    x = x.upper()
    x = re.sub(r"[^A-Z ]", " ", x)
    return re.sub(r"\s+", " ", x).strip()


def name_tokens(x):
    return tuple(sorted(set(t for t in normalize_name(x).split(" ") if t)))


def load_aliases(path):
    al = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                parts = line.split(",")
                if len(parts) >= 2:
                    al[normalize_name(parts[0])] = parts[1].strip()
    return al


def read_raw(out_dir):
    def rd(name):
        p = os.path.join(out_dir, name)
        return pd.read_csv(p, dtype=str).fillna("") if os.path.exists(p) else pd.DataFrame()
    return rd("jumps_raw.csv"), rd("judges_raw.csv"), rd("documents_raw.csv"), rd("diagnostics_raw.csv")


def load_reference(ref_dir):
    frames = []
    for p in sorted(glob.glob(os.path.join(ref_dir, "*.csv"))):
        df = pd.read_csv(p, dtype=str).fillna("")
        frames.append(df)
    if not frames:
        return pd.DataFrame(columns=["race_id", "bib", "fis_code", "name", "nation", "pts1", "pts2", "status"])
    return pd.concat(frames, ignore_index=True)


def _f(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


def resolve_and_check(jumps, ref, aliases):
    # index reference by (race_id, bib)
    ref_idx = {}
    name_pool = {}
    for _, r in ref.iterrows():
        key = (r["race_id"], str(r["bib"]))
        # Duplicate bibs are ambiguous, not last-row-wins.
        ref_idx[key] = None if key in ref_idx else r
        name_pool.setdefault(r["race_id"], []).append(r)
    out = []
    for _, j in jumps.iterrows():
        j = dict(j)
        rid, bib = j["race_id"], str(j["bib"])
        r = ref_idx.get((rid, bib))
        identity = "unresolved"
        fis = ""
        reason = ""
        if (rid, bib) in ref_idx and r is None:
            identity, reason = "ambiguous", "duplicate bib in same-race HTML reference"
        elif r is not None and r["fis_code"]:
            if j.get("nation") and r["nation"] and j["nation"] != r["nation"]:
                identity, reason = "unresolved", f"bib nation {j['nation']} != html {r['nation']}"
            else:
                identity, fis, reason = "resolved_bib", r["fis_code"], ""
        else:
            # fallback: exact token-set match against the race field, then alias
            toks = name_tokens(j.get("name_club_raw", ""))
            cand = [x for x in name_pool.get(rid, []) if name_tokens(x["name"]) == toks and toks]
            if len(cand) == 1:
                identity, fis, reason = "resolved_name", cand[0]["fis_code"], ""
            elif len(cand) > 1:
                identity, reason = "ambiguous", "multiple exact-token matches"
            else:
                al = aliases.get(normalize_name(j.get("name_club_raw", "")))
                if al:
                    identity, fis, reason = "resolved_alias", al, ""
                else:
                    identity, reason = "unresolved", "bib not in html; no exact name/alias match"
        j["fis_code"] = fis
        j["identity_status"] = identity
        j["identity_reason"] = reason
        # HTML cross-check (compensated round points)
        hp = None
        if r is not None:
            hp = _f(r["pts1"]) if str(j["round"]) == "1" else _f(r["pts2"])
        rp = _f(j.get("round_points"))
        j["html_pts"] = "" if hp is None else hp
        if hp is None or rp is None:
            j["html_delta"] = ""
            j["html_ok"] = "na"
        else:
            d = rp - hp
            j["html_delta"] = round(d, 3)
            j["html_ok"] = "yes" if abs(d) <= TOL_HTML + 1e-9 else "no"
        # classification
        if j.get("arithmetic_ok") not in ("True", "TRUE", True):
            cls = "failed_arithmetic"
        elif identity not in ("resolved_bib", "resolved_name", "resolved_alias"):
            cls = "unresolved_identity"
        elif j["html_ok"] == "no":
            cls = "failed_html"
        elif j["html_ok"] != "yes":
            cls = "unverified_html"
        else:
            cls = "validated"
        j["validation_class"] = cls
        out.append(j)
    res = pd.DataFrame(out)
    # duplicate identities within (race, round)
    if not res.empty:
        dup = (res["fis_code"] != "") & res.duplicated(
            subset=["race_id", "round", "fis_code"], keep=False)
        res["duplicate_identity"] = dup
        res.loc[dup, "validation_class"] = "duplicate_identity"
    else:
        res["duplicate_identity"] = []
    return res


def completeness_diags(jumps, ref):
    """Account for HTML entries with no parsed PDF jump (DNS / DSQ-no-jump) and for
    round-2 gaps, so nothing is silently dropped. These are reported, not guessed."""
    extra = []
    if ref.empty:
        return extra
    for rid, r in ref.groupby("race_id"):
        jj = jumps[jumps["race_id"] == rid] if not jumps.empty else pd.DataFrame()
        r1 = set(jj[jj["round"] == "1"]["bib"]) if not jj.empty else set()
        r2 = set(jj[jj["round"] == "2"]["bib"]) if not jj.empty else set()
        for _, row in r.iterrows():
            bib = str(row["bib"])
            if bib not in r1:
                extra.append({"race_id": rid, "document_id": "", "round": "", "bib": bib,
                              "issue": "no_pdf_jump", "detail": f"html status={row.get('status','')}",
                              "raw": row.get("name", "")})
            elif str(rid) and row.get("pts2", "") != "" and bib not in r2:
                extra.append({"race_id": rid, "document_id": "", "round": "2", "bib": bib,
                              "issue": "missing_round2", "detail": "html has pts2 but no parsed PDF round 2",
                              "raw": row.get("name", "")})
    return extra


def build_coverage(jumps, docs):
    if docs.empty:
        return pd.DataFrame()
    d = docs.copy()
    d["era"] = d["season"].astype(int).map(lambda s: "2019-2021" if s <= 2021 else "2022-2027")
    keys = ["layout_variant", "era", "gender", "hill_type", "session_type"]
    rows = []
    for kv, g in d.groupby(keys, dropna=False):
        rid_set = set(g["race_id"])
        jj = jumps[jumps["race_id"].isin(rid_set)] if not jumps.empty else pd.DataFrame()
        vc = jj["validation_class"].value_counts().to_dict() if not jj.empty else {}
        row = dict(zip(keys, kv))
        row["attempted_docs"] = len(g)
        row["unsupported_docs"] = int((g["layout_variant"] == "unsupported").sum())
        row["jump_rows"] = len(jj)
        row["validated"] = vc.get("validated", 0)
        row["unresolved_identity"] = vc.get("unresolved_identity", 0)
        row["failed_arithmetic"] = vc.get("failed_arithmetic", 0)
        row["failed_html"] = vc.get("failed_html", 0)
        row["unverified_html"] = vc.get("unverified_html", 0)
        row["duplicate_identity"] = vc.get("duplicate_identity", 0)
        rows.append(row)
    return pd.DataFrame(rows).sort_values(keys).reset_index(drop=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--aliases", default="config/name_aliases.csv")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    jumps, judges, docs, diags = read_raw(args.raw)
    ref = load_reference(args.ref)
    aliases = load_aliases(args.aliases)
    resolved = resolve_and_check(jumps, ref, aliases) if not jumps.empty else jumps
    # final diagnostics: parser diagnostics + identity/html/duplicate issues
    extra = []
    if not resolved.empty:
        for _, j in resolved.iterrows():
            if j["validation_class"] == "unresolved_identity":
                extra.append({"race_id": j["race_id"], "document_id": j.get("document_id", ""),
                              "round": j["round"], "bib": j["bib"], "issue": "unresolved_identity",
                              "detail": j["identity_reason"], "raw": j.get("name_club_raw", "")})
            elif j["validation_class"] == "unverified_html":
                extra.append({"race_id": j["race_id"], "document_id": j.get("document_id", ""),
                              "round": j["round"], "bib": j["bib"], "issue": "unverified_html",
                              "detail": "No same-race HTML points check available", "raw": ""})
            elif j["validation_class"] == "failed_html":
                extra.append({"race_id": j["race_id"], "document_id": j.get("document_id", ""),
                              "round": j["round"], "bib": j["bib"], "issue": "failed_html",
                              "detail": f"pdf {j['round_points']} vs html {j['html_pts']}", "raw": ""})
            if j.get("duplicate_identity") in (True, "True"):
                extra.append({"race_id": j["race_id"], "document_id": j.get("document_id", ""),
                              "round": j["round"], "bib": j["bib"], "issue": "duplicate_identity",
                              "detail": f"fis_code {j['fis_code']}", "raw": ""})
    extra += completeness_diags(resolved, ref)
    diag_all = pd.concat([diags, pd.DataFrame(extra)], ignore_index=True) if extra else diags
    coverage = build_coverage(resolved, docs)

    def wr(df, name):
        df.to_csv(os.path.join(args.out, name), index=False, encoding="utf-8")
    wr(docs, "documents.csv")
    wr(resolved, "jumps.csv")
    wr(judges, "judges.csv")
    wr(diag_all, "diagnostics.csv")
    wr(coverage, "coverage.csv")
    vc = resolved["validation_class"].value_counts().to_dict() if not resolved.empty else {}
    print(f"jumps={len(resolved)} classes={vc} diagnostics={len(diag_all)}")
    print(coverage.to_string(index=False))


if __name__ == "__main__":
    main()