# Wisla - Men's World Cup - Race 1 of 2

Sat 05 Dec 2026 | Large Hill HS134 | FIS race 7805
Scheduled start: Not listed (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Fri 04 Dec time not listed: Qualification (FIS 7804)
- Sat 05 Dec time not listed: Race 1 (FIS 7805)
- Sun 06 Dec time not listed: Qualification (FIS 8015)
- Sun 06 Dec time not listed: Race 2 (FIS 7806)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance (`blend`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: 7803.
- Card requests: fis. Actual source: previous.
- Elo results through: 2026-11-29.
- Jump component uses results dated before 2026-12-05 plus same-day sessions that started before this one (start unknown): none.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-12-01 18:57:31. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 22.9 | 4.37 | 57.6 | 1.73 | 98.5 | 1.01 | 93.7 |
| LINDVIK Marius | 21 | 4.76 | 54.8 | 1.83 | 98 | 1.02 | 95.1 |
| TSCHOFENIG Daniel | 7.8 | 12.88 | 24.9 | 4.02 | 81 | 1.23 | 91 |
| SUNDAL Kristoffer Eriksen | 7.4 | 13.59 | 23.7 | 4.21 | 79.1 | 1.26 | 94.6 |
| HOERL Jan | 6.8 | 14.81 | 22 | 4.55 | 75.5 | 1.32 | 93.4 |
| ORTNER Maximilian | 5.6 | 17.78 | 18 | 5.54 | 69.6 | 1.44 | 91.4 |
| LANGMO Isak Andreas | 3.7 | 27.17 | 13 | 7.7 | 56.9 | 1.76 | 81.3 |
| NIKAIDO Ren | 3.8 | 26.56 | 12.4 | 8.08 | 55.3 | 1.81 | 83.8 |
| DESCHWANDEN Gregor | 2.7 | 37.31 | 9.1 | 11.01 | 43.9 | 2.28 | 88.7 |
| AIGNER Clemens | 2.5 | 39.76 | 8.5 | 11.71 | 41.2 | 2.43 | 86 |
| LANISEK Anze | 1.9 | 53.19 | 6.6 | 15.06 | 34.3 | 2.92 | 84.3 |
| PREVC Domen | 1.7 | 59.88 | 6.5 | 15.37 | 33.4 | 2.99 | 76.8 |
| NAKAMURA Naoki | 1.8 | 55.25 | 6.1 | 16.31 | 32.5 | 3.07 | 81.7 |
| GRANERUD Halvor Egner | 1.6 | 62.11 | 5.6 | 17.94 | 27.4 | 3.64 | 84.5 |
| HAUSWIRTH Sandro | 1.2 | 80.32 | 4.4 | 22.88 | 23.5 | 4.26 | 77.7 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-05_wisla_M_WC_race_fis-7805` | Mode: `blend` | Config reference: `4199652937` | Seed: 20792
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../docs/OUTPUTS.md).
