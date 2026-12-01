# Confirmation looks (append-only)

2023/24 were previously viewed in diagnostics (2026-11-28): a look is 'consistent/inconsistent', not confirmation.

| date | git head | frozen file | frozen md5 | run |
|---|---|---|---|---|
| 2026-11-29 00:35 | 83578c3 | experiments/batch1_frozen.yml | 657e05c913349f8e590374d91d0416b4 | batch1combo-9a9eeeae-20261129-003232-look |

## 2026-12-01 — PDF diagnostics batch 3 (B1-B3)

Pre-registered stop rules (fixed before any coefficient was seen): scripts/pdfdiag/diagnose.py docstring.
Frozen spec = the code below + scripts/pdf_frame.R; the frame itself is regenerable and hashed.

| date | git head | frozen file | frozen md5 | run |
|---|---|---|---|---|
| 2026-12-01 15:30 | 22ab074 | scripts/pdfdiag/diagnose.py | 2c2ea520df7890d2760bec4daa7e03ac | pdfdiag-01 (B1-B3, dev + confirmation) |
| 2026-12-01 15:30 | 22ab074 | scripts/pdfdiag/features.py | fc758eeb99a48af329215d665fee0e8e | pdfdiag-01 |
| 2026-12-01 15:30 | 22ab074 | scripts/pdfdiag/build.py | 3c6837ca5d1e2ee7b6e34aa5e1de3215 | pdfdiag-01 |
| 2026-12-01 15:30 | 22ab074 | scripts/pdf_frame.R | 7a0ee487157141360ca4e434faedba73 | pdfdiag-01 (frame_M, frame_W) |

2023/24 were read again here as the confirmation split (allowed: the rules were fixed in code before the run).
The M dev composition signal is NOT stable by season, so it does not upgrade to an experiment.
