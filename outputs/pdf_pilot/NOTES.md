# OR PDF extraction pilot — (2026-11-28)

Data + diagnostics only. No model/config/default/forecast changes. Offline; no network;
no package installs; `data/` read-only (manifest, race caches, fetch log, PDFs untouched);
no `archive/` edits; the option-C and qualification-correction collectors were not
restarted/modified/polled. Claims below are **measured** unless marked **assumed**.

## What shipped
A reusable offline parser for the supported Official Results (OR) layouts, plus a bounded
12-document pilot with validated per-jumper/per-round data, judge marks, provenance,
diagnostics and a coverage table.

- Python parser/resolver: `scripts/or_pdf/` (`or_parser.py`, `parse.py`, `resolve.py`).
- R layer: `R/or_pdf.R` (freeze + reference export), `scripts/or_pdf_pilot.R` (orchestrator),
  `scripts/or_pdf_freeze.R` (freeze only).
- Tests: `scripts/or_pdf/tests/` (pytest, saved layout-text fixtures) and
  `tests/testthat/test-or-pdf.R` (synthetic offline fixtures).
- Outputs: `outputs/pdf_pilot/{input_manifest,documents,jumps,judges,diagnostics,coverage}.csv`.
  Intermediates: `scratch/pdf_pilot/` (ignored).

## Measured pilot result
- **12 documents** frozen with MD5 hashes (`input_manifest.csv`), all manifest-backed
  (full URL/checksum/race provenance). 11 competitions + 1 qualification.
- **791 jump rounds, 3955 judge marks** (all five preserved per round).
- **791 / 791 parsed rounds validated** = identity resolved (bib → verified FIS code from the
  same race's official HTML) **and** arithmetic within tolerance **and** HTML round-points
  cross-check within ±0.1. **0 HTML mismatches, 0 unresolved identities, 0 arithmetic failures.**
- **1 quarantined round** (reported, not dropped): race 7800 bib 41 round 2 — a very long club
  name overflows into the DOB+numbers and joins them into one token. Rare layout overflow;
  left unresolved rather than force-parsed (avoids open-ended parser expansion).
- **3 DNS / DSQ-no-jump entries accounted for** (`no_pdf_jump` diagnostics): 5229 bib 5 (DNS),
  5573 bib 4 (DNS) & bib 47 (DSQ). They have no numeric PDF row, as expected.

### Coverage (measured; by detected layout variant × era × gender × hill × session)
| variant | era | gender | hill | session | docs | jumps | validated |
|---|---|---|---|---|--:|--:|--:|
| comp_new | 2022–27 | M | Large | competition | 1 | 81 | 81 |
| comp_new | 2022–27 | W | Flying | competition | 1 | 26 | 26 |
| comp_new | 2022–27 | W | Large | competition | 1 | 69 | 69 |
| comp_old | 2019–21 | M | Flying | competition | 1 | 70 | 70 |
| comp_old | 2019–21 | M | Large | competition | 1 | 79 | 79 |
| comp_old | 2019–21 | M | Normal | competition | 1 | 78 | 78 |
| comp_old | 2019–21 | W | Large | competition | 1 | 70 | 70 |
| comp_old | 2019–21 | W | Normal | competition | 1 | 69 | 69 |
| comp_old | 2022–27 | M | Flying | competition | 1 | 70 | 70 |
| comp_old | 2022–27 | M | Normal | competition | 1 | 77 | 77 |
| comp_old | 2022–27 | W | Flying | competition | 1 | 34 | 34 |
| qual | 2019–21 | M | Large | qualification | 1 | 68 | 68 |

## Layout variants (detected per document, never assumed from era)
- **comp_old** — `SJ…` report id; 2 rounds; overall total printed before speed on the round-1
  line (joined with speed); 2-digit gate; zero-gap joins (`241.486.4`, `54.005`, `-10.4116.2`).
- **comp_new** — `WC_YYYY_…` report id; 2 rounds; overall total rightmost; clean tokens.
- **qual** — "Results Qualification"; single round; one rightmost TOTAL (= round points).
- **Measured:** the old→new transition is **not** at season 2022. Races 6215/6500/6261
  (2022–23) and 6932 (2024) are still old layout; new layout appears in the 2025+ samples
  (7581/7797/7800). Detection uses the report-id format, so this is handled.
- Flying hills (K≥185) award **120** points at K (not 60); handled and validated.
- Gate-change annotation (`18→©17`) parsed; DSQ/DNS statuses and "not qualified" sections handled.

## Validation rules & explicit tolerances
- Style = sum of middle-3 of five marks (drop one min, one max): **exact**.
- Distance points = base + (distance − K)·meter_value (base 60, or 120 flying): **±0.1**.
- Wind points = −wind·(head|tail factor); gate points as printed: **±0.1**.
- Round total = distance + style + gate + wind: **±0.1**; overall = round1 + round2: **±0.1**.
- PDF round total vs HTML `pts1`/`pts2` (comp) or `pts1` (qual), both compensated: **±0.1**.
- Identity: primary bib → FIS code from the same race's HTML; exact token-set / alias fallback
  (mirrors `normalize_name`/`resolve_athletes`); ambiguous/unresolved stay visibly unresolved.
- Missing = NA, never implicit zero. Failed/ambiguous rows are quarantined with raw text.

## Architecture note (measured environment quirk)
R 4.3.3 on Windows **segfaults (0xC0000005)** on `do.call(rbind, lapply(readRDS …))` and on
repeated merge/match loops carrying a `read.csv` frame. The R layer therefore exports the HTML
reference **one race per file** in a `for` loop with `rm()+gc()`; the join/resolution/cross-check
runs in Python (`resolve.py`, pandas). `read.csv` of UTF-8 CSVs avoids `colClasses`. This is why
resolution lives in Python rather than reusing `resolve_athletes` directly; the **rules are
identical**. Per-race cross-check in separate Rscript processes was used to confirm correctness.

## Pilot composition note
The original 12 picks all turned out to be old-layout, so 3 were swapped for new-layout docs to
cover both variants (still 12, still in scope): 6215→**7581** (W Flying 2026), 6172→**7797**
(M Large 2027), 6171→**7800** (W Large 2027). Kept: DSQ (5511), gate-change (6932), qual (5227).

## Ready for a full offline parse
- The parser + resolver scale to all manifest OR documents (competition **and** qualification,
  now both collected after the label fix). Run per document; detect variant; quarantine failures.
- Qualification results are now classified OR (`attachment_type` maps "Qualification Results"→OR;
  fixture regression in `test-attachments.R`). A correction collector is downloading the 288
  missing qualification PDFs (retained links, 350-attempt cap). **Let it finish before a full qual
  parse**, or parse only completed documents.

## Still blocked / out of scope (reported, not fetched)
- Long-club-name overflow join (7800 bib 41 r2): needs a more aggressive splitter; deferred.
- Speed Analysis / training / trial / team / super-team parsers: not in this pilot.
- Point-in-time **publication availability** is not established: historical session/download time
  does not prove pre-race publication. Conditions/style/training model ideas remain a **sketch**;
  no feature feed, no model/default change. Any future model candidate must improve held-out
  winner log-loss and H2H log-loss before touching config/defaults.

## Tests (offline, green)
- pytest: `py -m pytest scripts/or_pdf/tests -q` → **21 passed**.
- R: `& $R -e "testthat::test_dir('tests/testthat')"` → **1612 pass / 0 fail / 0 warn / 0 skip / 0 error**
  (includes the qualification-fixture and PMU tests and Elo regression). The `example.test` WARN
  lines are existing offline synthetic mocks, not network.

## Exact next command (reproduce the pilot)
From the repo root:
```powershell
$R = (Join-Path $env:LOCALAPPDATA 'Programs\R\R-4.3.3\bin\Rscript.exe')
& $R scripts/or_pdf_pilot.R
py -m pytest scripts/or_pdf/tests -q
& $R -e "testthat::test_dir('tests/testthat')"
```
For a broader parse later: extend `or_pdf_pilot_picks()` (or feed a larger frozen inventory) and
re-run the same orchestrator; it re-freezes hashes, re-exports reference, and re-validates. Do not
launch it against qualification documents until the correction collector has completed.