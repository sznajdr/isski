# Research and maintenance scripts

Run scripts from the repository root. Production race operations use [isski.R](../isski.R) and the [Runbook](../docs/RUNBOOK.md).
This directory contains research tools and historical studies, not a second production CLI.

This first-pass index describes inspected entry points. It does not certify every script for current use.
See the [research map](../docs/RESEARCH.md) for decisions and evidence qualifications.

## Entry points and limits

| Entry point | Role | Inputs and outputs | Important limit |
|---|---|---|---|
| [experiment_runner.R](experiment_runner.R) | Specification-driven experiment runner | Experiment YAML, processed data, archived baseline → a new experiment directory | B0 reproduces the pre-batch-1 reference. A confirmation look writes to the look ledger. |
| [verify_experiment_base.R](verify_experiment_base.R) | Compare a production variant with the production replay | Run directory, processed data, optional scratch cache → stdout | This proves replay parity, not independent live-card parity. |
| [batch2_live_reference.R](batch2_live_reference.R) | Build per-card fields for the speed study | Processed data and current config → a new output directory | Fixed seasons, men's coefficients, and race-specific assertions make this study-specific. |
| [batch2_live_gate.R](batch2_live_gate.R) | Independent card check for that reference | See the [speed record](../docs/_20261201_speed.md) | Keep this check with the reference builder. |
| [pdfdiag/build.py](pdfdiag/build.py) | Assemble the PDF diagnostic frame | Per-card field exports plus PDF extraction → joined frame | Depends on NumPy and pandas. Its example paths identify a historical study. |
| [jump_dense_score.R](jump_dense_score.R) | Dense one-step score for the mu-floor study | Processed data → candidate score tables | Current candidates are F010/F020/F040, not the earlier under-reaction candidates. Do not repeat the closed ladder. |
| [or_pdf/](or_pdf/README.md) | Offline PDF extraction and validation | Cached manifest/PDFs and HTML checks → validated tables | Preserve quarantines. Historical publication availability remains unproven. |

## Scripts with side effects

Offline does not mean read-only. These classifications come from source inspection, not fresh execution.

| Script | Side effect | Use restriction |
|---|---|---|
| [migrate_forecast_layout.R](migrate_forecast_layout.R) | Moves forecast directories and rewrites scorecard paths and the prediction index | One-time migration with a completion marker. Not routine maintenance. |
| [migrate_output_v2.R](migrate_output_v2.R) | Writes converted forecasts from a frozen snapshot | One-time migration with a completion marker. Never remove the marker to force another run. |
| [attachment_inventory.R](attachment_inventory.R) | Writes two fixed, dated diagnostic CSVs | Offline, but can replace historical inventory evidence. |
| [or_pdf_freeze.R](or_pdf_freeze.R) | Writes the pilot input manifest at a fixed path | Do not replace the original study manifest during exploration. |
| [probe_season_2016.R](probe_season_2016.R) | Makes a live calendar request | Historical backfill probe, not an offline check. |
| [probe_attachments.R](probe_attachments.R) | Fetches pages/PDFs and writes caches, logs, and diagnostics | Historical network probe. Its header also describes a dependency-install fallback. Review before execution. |

Preserve original forecasts and evidence before any approved migration.
Do not execute old probes as a repository health check.

## Historical studies

The analysis, diagnostic, batch, and dated verification scripts preserve research provenance.
A filename alone does not establish that a script is reusable or obsolete.
Read the script and its linked study before reuse. Check fixed dates, candidates, paths, and write behavior.

**Known reproduction mismatch:** the old under-reaction record calls the current dense-score script.
That script now contains the later mu-floor candidate set.
A different output directory does not restore the old experiment.
Use the recorded study revision for historical reproduction. Do not overwrite the original evidence.

## Before a new research run

1. Record the question, candidate set, comparator, and selection rule before execution.
2. Record prior exposure to evaluation seasons in the study record.
3. Verify the input snapshot and configuration against the intended study.
4. Check whether the script writes files, changes a ledger, or fetches data.
5. Choose a new output directory where the script supports one.
6. Record the Git revision, input hashes, environment, commands, and deviations.
7. Preserve per-race results, parity checks, uncertainty, limitations, and the decision.
8. Update the [research map](../docs/RESEARCH.md) after the decision.

A successful script exit is not evidence that a candidate improves production.
The [project rules](../AGENTS.md) govern model changes.

## Combined offline checks

Use the [check runner](check.py) for the existing R and Python suites:

```powershell
py scripts/check.py
# Override the local R path when necessary:
py scripts/check.py --rscript /path/to/Rscript
```

The runner uses its own Python interpreter and the repository root.
It stops at the first failed suite. It installs no dependencies and runs no experiments.
The default R path targets the documented Windows R 4.3.3 installation.

## Offline Python checks

Run from the repository root in an environment with the [research dependencies](requirements-research.txt):

```powershell
py -m pytest scripts/or_pdf/tests scripts/pdfdiag/tests scripts/test_batch2_speed.py -q
```

This command checks the PDF parser, diagnostic helpers, and speed-study helpers.
It does not execute collectors, migrations, or full experiments.
The current environment passed all 45 tests on 2026-12-01.
A clean dependency installation remains unverified.

## Reproduction gaps

- The [R dependency declaration](../DESCRIPTION) and [R lockfile](../renv.lock) exist. The lockfile records R 4.3.3. This audit did not verify a clean restore.
- The [research requirements](requirements-research.txt) record inspected versions from the current Windows / Python 3.13.17 environment. All 45 existing Python tests passed there. This is not a historical environment reconstruction or a verified clean installation.
- Do not invent historical package versions from the current interpreter. Record the environment for each new run and validate it with the relevant offline tests.
- Processed data and scratch caches are local dependencies. A clean checkout alone does not establish reproducibility.
- Some historical scripts contain fixed study assumptions. Do not advertise a generic command until those assumptions receive review.
- The remaining scripts need an individual input/output and dependency inventory before any relocation or retirement.
