# Under-reaction diagnostics (pre-registered, research only)

Rules were fixed in the module docstring of `scripts/pdfdiag/underreaction.py` before
the run; they are restated here so the verdict cannot move afterwards. Target is the
card-faithful residual `next_resid = next_z - jump_mean`; cluster = the next race;
dev seasons only (2020, 2021, 2022, 2026). 2023/24 are not read here.

Frame: `outputs/experiments/pdfdiag-01\frame.csv` (md5 `a37717dcb6776221464ec32a4ac3d75c`), read 2026-12-01 18:36. Nothing was changed in models, config or cards.

## Sample

- dev rows: 8415 (M 5315, W 3100); with a next-race target: 8224
- median gap to the next race: 5 days (share > 14 days: 15.7%)

## Q1 - concentration in the freshest jumps

`next_resid ~ 0 + j1 + j2 + j3`, pooled dev, three jumps available.

| gender | n | j1 | j2 | j3 | wald | D |
|---|---|---|---|---|---|---|
| M | 5218 | +0.059 (+4.1) | +0.015 (+0.7) | +0.046 (+2.7) | 0.311 | +0.028 (+1.4) |
| W | 3006 | +0.155 (+8.2) | -0.016 (-0.6) | +0.009 (+0.4) | 0.000 | +0.158 (+5.8) |

Per dev season (same specification):

| gender | season | j1 | j2 | j3 |
|---|---|---|---|---|
| M | 2020 | +0.051 (+2.0) | -0.004 (-0.1) | +0.048 (+1.5) |
| M | 2021 | +0.063 (+1.7) | +0.104 (+1.8) | +0.042 (+1.2) |
| M | 2022 | +0.045 (+1.9) | -0.017 (-0.6) | +0.047 (+1.9) |
| M | 2026 | +0.063 (+2.1) | -0.062 (-1.6) | +0.061 (+1.6) |
| W | 2020 | +0.169 (+4.0) | +0.085 (+1.5) | -0.032 (-0.9) |
| W | 2021 | +0.219 (+6.3) | -0.040 (-0.9) | -0.035 (-0.7) |
| W | 2022 | +0.199 (+4.9) | -0.024 (-0.5) | +0.011 (+0.2) |
| W | 2026 | +0.096 (+3.2) | -0.068 (-1.7) | +0.057 (+1.7) |

## Q2 - experience

`next_resid ~ 0 + x_total + x_total * (min(n_mu, 40) / 10)`, pooled dev.

| gender | term | coef | t | n_rows |
|---|---|---|---|---|
| M | t | +0.548 | +2.896 | 4290 |
| M | t_x | -0.115 | -2.406 | 4290 |
| W | t | +0.605 | +8.191 | 2606 |
| W | t_x | -0.117 | -6.093 | 2606 |

Per dev season (same form):

| gender | season | t | t_x |
|---|---|---|---|
| M | 2020 | +0.311 (+1.7) | -0.057 (-1.2) |
| M | 2021 | +0.634 (+2.3) | -0.120 (-1.6) |
| M | 2022 | +0.195 (+0.7) | -0.032 (-0.5) |
| M | 2026 | +2.441 (+3.2) | -0.597 (-3.1) |
| W | 2020 | +0.694 (+5.1) | -0.122 (-3.0) |
| W | 2021 | +0.802 (+5.5) | -0.172 (-4.8) |
| W | 2022 | +0.550 (+3.6) | -0.095 (-2.4) |
| W | 2026 | +0.358 (+2.6) | -0.065 (-1.8) |

DESCRIPTIVE (not a decision rule): the level gap by the model's cumulative jump count.

`n_mu` is cumulative over the replay window (mean 140 men / 96 women), so the linear form above is a local approximation and its intercept is an extrapolation, not a level.

| gender | bucket | coef | t | n_rows |
|---|---|---|---|---|
| M | [30.0, 40.0) | +0.188 | +1.954 | 40 |
| M | [40.0, inf) | +0.087 | +4.647 | 4185 |
| W | [10.0, 20.0) | +0.338 | +3.733 | 90 |
| W | [20.0, 30.0) | +0.412 | +8.676 | 144 |
| W | [30.0, 40.0) | +0.331 | +4.635 | 133 |
| W | [40.0, inf) | +0.126 | +6.480 | 2215 |

## Q3 - staleness

`next_resid ~ 0 + x_total + x_total * 1[next_days > 14]`, pooled dev.

| gender | term | coef | t | n_rows |
|---|---|---|---|---|
| M | t | +0.100 | +5.024 | 4290 |
| M | t_x | -0.016 | -0.386 | 4290 |
| W | t | +0.152 | +6.769 | 2606 |
| W | t_x | +0.117 | +2.361 | 2606 |

## Decision (R1-R3, applied mechanically)

- Q1 M: j1 +0.059 (+4.1), j2 +0.015 (+0.7), j3 +0.046 (+2.7), Wald p 0.311, D +0.028 (+1.4) -> inconclusive
- Q1 W: j1 +0.155 (+8.2), j2 -0.016 (-0.6), j3 +0.009 (+0.4), Wald p 0.000, D +0.158 (+5.8) -> fresh-concentrated
- Q2 | M | 4290 | +0.548 (2.9) | -0.115 (-2.4)
- Q2 | W | 2606 | +0.605 (8.2) | -0.117 (-6.1)
- Q3 | M | 4290 | +0.100 (5.0) | -0.016 (-0.4)
- Q3 | W | 2606 | +0.152 (6.8) | +0.117 (2.4)
- - decay directions (Q1/Q3): {'M': None, 'W': 'contradiction'}
- - mu-prior reading (Q2): {'M': 'yes', 'W': 'yes'}
- - global-gain reading (Q1): {'M': False, 'W': False}
- decay DROPPED: Q1 and Q3 disagree for W (Q1 {'M': None, 'W': 'down'} / Q3 {'M': None, 'W': 'up'})
- global gain NOT supported: Q1 reads M=inconclusive, W=fresh-concentrated

**Levers that reach the pre-registered bar:** mu prior (jump.skill_n0 DOWN) [Q2 M,W]

Next step: only a lever above is carried to the dense jump-level score (`scripts/jump_dense_score.R`) and then, if that clears its own bar, to ONE card-faithful race-level gate run. Nothing in the model changes here.

