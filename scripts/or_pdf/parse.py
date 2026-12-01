"""CLI: parse the frozen OR pilot input list into raw structured CSVs.

Usage: py scripts/or_pdf/parse.py --input outputs/pdf_pilot/input_manifest.csv \
           --out scratch/pdf_pilot/raw
Verifies each PDF's MD5 against the frozen checksum before parsing. Pure extraction +
arithmetic validation; identity resolution and HTML cross-check happen in R afterwards.
Offline; no network; writes only under --out.
"""
from __future__ import annotations
import argparse
import csv
import hashlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from or_pdf.or_parser import parse_document  # noqa: E402


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def write_csv(path, rows, columns):
    with open(path, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=columns, extrasaction="ignore")
        w.writeheader()
        for r in rows:
            w.writerow({c: ("" if r.get(c) is None else r.get(c)) for c in columns})


DOC_COLS = ["race_id", "document_id", "source", "url", "path", "checksum", "bytes",
            "session_type", "label", "season", "gender", "hill_type", "is_qual", "date",
            "place", "downloaded_at", "report_id", "report_version", "report_created",
            "hill_hs", "hill_k", "meter_value", "gate_factor", "wind_head", "wind_tail",
            "start_time", "finish_time", "layout_variant", "n_pages", "parse_status"]
JUMP_COLS = ["race_id", "document_id", "round", "bib", "rank", "nation", "name_club_raw",
             "dob", "section", "status", "status_reason", "speed_kmh", "distance_m",
             "distance_points", "style_points", "gate", "gate_raw", "gate_change",
             "gate_points", "wind_ms", "wind_points", "round_points", "round_rank",
             "overall_points", "arithmetic_ok", "raw_numeric"]
JUDGE_COLS = ["race_id", "document_id", "round", "bib", "position", "judge_name",
              "judge_nation", "raw_mark", "counted"]
DIAG_COLS = ["race_id", "document_id", "round", "bib", "issue", "detail", "raw"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    with open(args.input, newline="", encoding="utf-8") as fh:
        inputs = list(csv.DictReader(fh))
    docs, jumps, judges, diags = [], [], [], []
    for meta in inputs:
        path = meta["path"]
        if not os.path.exists(path) or path.endswith(".part"):
            diags.append({"race_id": meta["race_id"], "issue": "missing_input", "detail": path})
            continue
        actual = md5(path)
        if actual != meta["checksum"]:
            diags.append({"race_id": meta["race_id"], "issue": "checksum_mismatch",
                          "detail": f"{actual} != {meta['checksum']}"})
            continue
        try:
            res = parse_document(path, meta)
        except Exception as e:  # noqa: BLE001 - preserve denominator for failed documents
            docs.append({**meta, "layout_variant": "unsupported", "parse_status": "exception"})
            diags.append({"race_id": meta["race_id"], "document_id": meta["document_id"],
                          "issue": "parse_exception", "detail": repr(e)})
            continue
        d = dict(res.document)
        d["parse_status"] = "parsed" if res.jumps else "no_rows"
        docs.append(d)
        jumps.extend(res.jumps)
        judges.extend(res.judges)
        diags.extend(res.diagnostics)
    write_csv(os.path.join(args.out, "documents_raw.csv"), docs, DOC_COLS)
    write_csv(os.path.join(args.out, "jumps_raw.csv"), jumps, JUMP_COLS)
    write_csv(os.path.join(args.out, "judges_raw.csv"), judges, JUDGE_COLS)
    write_csv(os.path.join(args.out, "diagnostics_raw.csv"), diags, DIAG_COLS)
    n_ok = sum(1 for j in jumps if j["arithmetic_ok"])
    print(f"docs={len(docs)} jumps={len(jumps)} arithmetic_ok={n_ok} "
          f"judges={len(judges)} diagnostics={len(diags)}")
    for d in docs:
        print(f"  {d['race_id']} {d['session_type'][:4]} {d['layout_variant']:9} "
              f"k={d.get('hill_k')} mv={d.get('meter_value')} "
              f"wind={d.get('wind_head')}/{d.get('wind_tail')} status={d['parse_status']}")


if __name__ == "__main__":
    main()