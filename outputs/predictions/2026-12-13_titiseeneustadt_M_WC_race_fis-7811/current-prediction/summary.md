# Titisee-Neustadt - Men's World Cup - Race 2 of 2

Sun 13 Dec 2026 | Large Hill HS142 | FIS race 7811
Scheduled start: Not listed (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Sat 12 Dec time not listed: Qualification (FIS 7809)
- Sat 12 Dec time not listed: Race 1 (FIS 7810)
- Sun 13 Dec time not listed: Race 2 (FIS 7811)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance (`blend`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: 7803.
- Card requests: fis. Actual source: previous.
- Elo results through: 2026-11-29.
- Jump component uses results dated before 2026-12-13 plus same-day sessions that started before this one (start unknown): none.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-12-01 18:58:48. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 21.5 | 4.66 | 56.5 | 1.77 | 98.3 | 1.02 | 94.5 |
| EMBACHER Stephan | 20.5 | 4.88 | 54.2 | 1.84 | 97.7 | 1.02 | 91.9 |
| TSCHOFENIG Daniel | 8.3 | 12.06 | 26.8 | 3.73 | 82.9 | 1.21 | 90.2 |
| SUNDAL Kristoffer Eriksen | 7.5 | 13.28 | 24 | 4.17 | 79.6 | 1.26 | 93.5 |
| HOERL Jan | 7.7 | 13 | 23.5 | 4.25 | 78.7 | 1.27 | 93.2 |
| ORTNER Maximilian | 5.2 | 19.07 | 17.4 | 5.75 | 68 | 1.47 | 90.1 |
| NIKAIDO Ren | 3.9 | 25.74 | 12.5 | 7.98 | 55.4 | 1.8 | 83.1 |
| LANGMO Isak Andreas | 3.4 | 29.54 | 11.8 | 8.47 | 52 | 1.92 | 78.6 |
| DESCHWANDEN Gregor | 2.8 | 35.34 | 9.4 | 10.66 | 44.7 | 2.24 | 88 |
| AIGNER Clemens | 2.3 | 42.64 | 7.3 | 13.7 | 38.5 | 2.6 | 84.7 |
| LANISEK Anze | 2.1 | 47.39 | 7.3 | 13.73 | 36.6 | 2.73 | 83.9 |
| PREVC Domen | 2.1 | 47.51 | 6.8 | 14.72 | 34.7 | 2.88 | 75.2 |
| NAKAMURA Naoki | 1.8 | 55.1 | 6.4 | 15.66 | 32 | 3.13 | 80.2 |
| GRANERUD Halvor Egner | 1.5 | 65.36 | 5.1 | 19.42 | 27.8 | 3.59 | 83.2 |
| HAUSWIRTH Sandro | 1.1 | 94.34 | 3.6 | 28.05 | 19.3 | 5.18 | 75.5 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-13_titiseeneustadt_M_WC_race_fis-7811` | Mode: `blend` | Config reference: `4199652937` | Seed: 20800
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../docs/OUTPUTS.md).
