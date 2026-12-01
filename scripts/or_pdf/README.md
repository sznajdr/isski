# Offline result-PDF extraction

- Pilot: `Rscript scripts/or_pdf_pilot.R` (12 documents; preserves bounded pilot).
- Full corpus: `Rscript scripts/or_pdf_full.R` (completed manifest-backed WC result PDFs; outputs separate `outputs/pdf_full/`, scratch separate `scratch/pdf_full/`).
- Final audit/export: `py scripts/or_pdf/audit.py --out outputs/pdf_full`.
- Tests: `py -m pytest scripts/or_pdf/tests -q`.

Run from repo root. Use the installed Rscript path and `py` on Windows. No collector or network call is made. Raw data/manifest/PDFs are read-only. Never use unfiltered jumps as model features: the audit creates `jumps_validated.csv` and `judges_validated.csv`.

Validation requires arithmetic, resolved identity, available same-race HTML points within tolerance, and unique athlete/race/round identity. Missing HTML checks and duplicate identities are not validated. Input failures/quarantines remain evidence, not zero-valued features. Judge identity coverage must be checked separately from judge-mark coverage. Historical publication availability remains unproven.

Overprinted continuation recovery anchors on a printed date of birth and fixed-one-decimal fields. It does not borrow the HTML score to reconstruct values. Existing arithmetic and independent HTML checks remain mandatory. No universal parser-coverage claim is implied; inspect full-run diagnostics.
