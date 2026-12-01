# mu_forget-01 — dense one-step score for the mu-gain floor ladder

Research only: nothing here changed a model, config, card or default. Rules were frozen
before the run in [docs/_20261201_mu_forgetting_run.md](../../../docs/_20261201_mu_forgetting_run.md)
(§5 bars, §6 design). Run: `Rscript scripts/jump_dense_score.R outputs/experiments/mu_forget-01`,
72 s, 116,092 scored jumps, `main` @ the commit that added the floor (see `dense_meta.csv`).

Mechanism: `gain = max(1/(skill_n0 + n_mu), mu_gain_floor)`, production when the floor is 0.
Candidates: `B0` production, `F010/F020/F040` = floor 0.01 / 0.02 / 0.04.
Scored: World Cup + Qualification rows; one replay per season; 2023/24 never read.

## Outcome: the line stops. No race gate was run.

Pre-registered selection (fit season 2025: `d_jump ≤ −0.001` **and** `t_race ≤ −2`):
**no candidate passes, in either gender.** Per the frozen stop rule, the card-faithful
race gate is not run and nothing is adopted.

## Summary (`dense_summary.csv`; `d_jump` = nats/jump vs B0, negative = better)

| gender | candidate | floor | fit 2025 d_jump (t) | dev d_jump (t) | dev seasons better | bind share dev / fit | passes fit |
|---|---|---|---|---|---|---|---|
| M | F010 | 0.01 | +0.00065 (+3.3) | +0.00037 (+2.7) | 0/4 | 0.766 / 0.845 | no |
| M | F020 | 0.02 | +0.00150 (+2.4) | +0.00163 (+5.6) | 0/4 | 0.953 / 0.964 | no |
| M | F040 | 0.04 | +0.00556 (+3.0) | +0.00457 (+6.4) | 0/4 | 0.989 / 0.990 | no |
| W | F010 | 0.01 | −0.00012 (−0.2) | −0.00006 (−0.8) | 4/4 | 0.474 / 0.694 | no |
| W | F020 | 0.02 | −0.00103 (−0.8) | −0.00095 (−1.8) | 4/4 | 0.815 / 0.903 | no |
| W | F040 | 0.04 | −0.00288 (−1.1) | −0.00313 (−2.0) | 4/4 | 0.953 / 0.970 | no |

`bind share` = share of scored jumps where the floor actually overrides the production
gain. It is the check that each candidate can move anything at all: `F010` binds from
`n_mu = 91` and reaches 47% of the women's scored pool, `F040` binds from `n_mu = 16`
and reaches ~99%.

## Attribution (`dense_by_bucket.csv`, dev; exact zeros are the internal control)

A bucket where the floor cannot bind yet must show exactly 0 — and does (`M F010` is 0
through 40–69, `W F010` through 40–69). Negative = the faster gain predicts better.

| gender | candidate | 0–9 | 10–19 | 20–39 | 40–69 | 70+ (rows) |
|---|---|---|---|---|---|---|
| M | F020 | 0 | 0 | 0 | +0.0001 | **+0.0019** (12,085) |
| M | F040 | 0 | −0.0001 | **−0.0093** | **−0.0030** | **+0.0060** (12,085) |
| W | F040 | 0 | −0.0003 | −0.0025 | −0.0039 | −0.0033 (5,093) |

Weighted by rows these reproduce the pooled deltas exactly (M F040 +0.00457, W F040
−0.00313), which is the arithmetic check that the join is right.

Reading: for men the floor **helps the 16–69-jump region and hurts the veteran bulk**,
and the veteran bulk is 86% of the scored pool, so the pooled number is positive and
monotone in the floor. The measured under-reaction gradient shrinks with history (−0.115
per 10 jumps) and its level is largest among the least-established rows, so the end where
a floor acts is the end where the gap is smallest and the model is closest to right. (The
linear fit's zero crossing near `n_mu ≈ 48` is an extrapolation — the bucket panel still
shows +0.087 M / +0.126 W at 40+ — but the direction is unambiguous.) For women the floor
helps everywhere it binds, uniformly, but weakly.

## Data-integrity note (found and fixed during this run)

`dense_by_bucket.csv` was first produced with a join keyed on
`(gender, season, race_id, fis_code)` only. An athlete has up to **two** jumps per race
(round 1 + round 2), so that key is not unique: 26,752 duplicated keys covering 53,504 of
116,092 rows, and the merge inflated 87,069 candidate rows to 169,596, mispairing each round
with the other round's baseline. The buckets were wrong (a floor that cannot bind showed
non-zero deltas); the pooled summary, the per-race paired t and the pass/fail decision never
use that join and are unaffected — they are **byte-identical** before and after the fix.
The script now keys on `round` too and stops if the join is not one-to-one.

The same defect exists in the 2026-12-01 under-reaction run (`underreact-01`: 33,440 duplicated
keys covering 66,880 of 145,115 rows), so its published bucket sentence
(`docs/_20261201_underreaction.md` §3) is suspect as *attribution* while its
`dense_summary.csv` numbers, which drove the decision, stand.

## Reproduce

```powershell
$R = "$env:LOCALAPPDATA\Programs\R\R-4.3.3\bin\Rscript.exe"
& $R scripts/jump_dense_score.R outputs/experiments/mu_forget-01   # 72 s, offline
```

`dense_jumps.csv` (8 MB, per-jump rows) is git-ignored by design; the four aggregate
CSVs and this README are tracked.
