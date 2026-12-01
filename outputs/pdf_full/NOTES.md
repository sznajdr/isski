# Full cached result-PDF extraction — measured readiness

## Final state, 2026-11-28

The full offline run finished with exit 0. No FIS/cloud requests, collector restart, model/config/default changes, or raw data writes. Pilot artifacts remain unchanged. This extends the pilot to expose actual corpus coverage; it does **not** establish universal parser support.

- 696 checksum-frozen inputs: 408 competition OR + 288 qualification results.
- 696 documents processed: 346 comp_old, 62 comp_new, 288 qual.
- **36,816 parsed jump rows; 36,794 validated** (23,086 competition, 13,708 qualification).
- **183,970 validated judge marks**, exactly five per validated jump.
- 20 arithmetic failures and two rows without an independent HTML points check are excluded from validated exports.
- **557/696 documents have at least one validated row; 139 have none.** Partial documents are not automatically complete.
- Cached HTML reference contains 46,123 distinct race/bib/round keys with nonmissing round points. Validated intersection is 36,794 (~79.8%); **9,329 expected keys lack validated extraction**. This denominator includes statuses/format peculiarities requiring investigation, not proof all missing keys are parseable jumps.
- Diagnostics: 7,732 no_pdf_jump, 3,331 failed_parse, 2,013 parse_error, 44 failed_parse_round2, 42 missing_round2, 20 failed_arithmetic, two unverified_html. These are diagnostic events, not additive counts of unique failed jumps. DNS/DSQ and missing numeric rows must be separated before claiming completeness.

**Important:** full-corpus success means the job completed, not that all documents parsed correctly. The pilot's near-perfect coverage does not generalize. A model experiment must report matched/full cohort coverage and missingness; do not describe the dataset as complete or turn failures into zero features.

## Closed gaps and validation hardening

- Recovered race 7800 bib 41 round 2 from a club/DOB/numeric overprint, anchored on the printed DOB and fixed-one-decimal fields. Recovered PDF total **58.5**, independent cached HTML total **58.5**, arithmetic passed. No HTML target values were used to reconstruct digits. Saved regression test included.
- `validated` now requires arithmetic, resolved identity, an available matching same-race HTML points check, and no duplicated athlete/race/round identity. Missing HTML checks are `unverified_html`; duplicate reference bibs are ambiguous rather than last-row-wins.
- Raw attempted rows and diagnostic failures remain available. Judge identity/name metadata coverage is not guaranteed merely because all five marks are present.

## Artifacts

- [Frozen input manifest](input_manifest.csv): URLs, repo-relative paths, MD5, race/session metadata. The `path` column was redacted for sharing on 2026-12-01; its pre-redaction SHA-256 (`2f38c4af…`) is the one recorded in `outputs/experiments/batch2-live-speed-01/speed/hashes.csv`.
- [Documents](documents.csv), [all parsed jumps](jumps.csv), [all marks](judges.csv).
- **Research inputs:** [validated jumps](jumps_validated.csv), [validated marks](judges_validated.csv). Join using document/race/round/bib or verified FIS code, never names alone.
- [Diagnostics](diagnostics.csv), [coverage](coverage.csv), [document readiness](document_readiness.csv), [summary](readiness_summary.csv), [unavailable inputs](freeze_problems.txt).
- Separate scratch references/raw extraction: `scratch/pdf_full/`. These files are not evidence that same-race PDF data were available before a forecast.

## Reproduce and tests

From repo root with the installed Rscript executable:

```powershell
& $R scripts/or_pdf_full.R
py scripts/or_pdf/audit.py --out outputs/pdf_full
py -m pytest scripts/or_pdf/tests -q
& $R -e "testthat::test_dir('tests/testthat')"
```

Full command includes the final audit for future runs; the just-completed run had the audit executed separately after exit. Don't rerun unnecessarily. Per-race R reference export avoids the documented Windows R crash-prone bulk-bind patterns. Full extraction took approximately ten minutes locally, including explicit per-race garbage collection; not a cloud benchmark.

Measured tests: **25 Python tests passed; R suite 1,612 passing expectations, zero failures/errors/warnings/skips**, including Elo regression. No live network in tests. Raw signature/hash verification is transport integrity, not PDF semantic validation.

No SA/training/team parser or equipment layer was added. No model experiment, Kaggle upload or adoption occurred. Publication availability remains unproven; lagged-history research and retrospective diagnostics are not automatically deployable predictive features. The 2023/24 seasons have already been examined and are not untouched confirmation.
