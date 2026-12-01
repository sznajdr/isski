# Titisee-Neustadt - Men's World Cup - Race 2 of 2

Sun 13 Dec 2026 | Large Hill HS142 | FIS race 7811
Scheduled start: Not listed (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Sat 12 Dec time not listed: Qualification (FIS 7809)
- Sat 12 Dec time not listed: Race 1 (FIS 7810)
- Sun 13 Dec time not listed: Race 2 (FIS 7811)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance with manual adjustments (`blend_adj`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: 7803.
- Card requests: fis. Actual source: previous.
- Elo results through: 2026-11-29.
- Jump component uses results dated before 2026-12-13 plus same-day sessions that started before this one (start unknown): none.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: yes; compare with the unadjusted forecast.
- Forecast produced: 2026-12-01 18:58:52. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 20.8 | 4.81 | 55.1 | 1.82 | 98.1 | 1.02 | 94.4 |
| EMBACHER Stephan | 19.9 | 5.02 | 53 | 1.89 | 97.4 | 1.03 | 91.9 |
| TSCHOFENIG Daniel | 8.1 | 12.29 | 26 | 3.84 | 81.7 | 1.22 | 90.2 |
| SUNDAL Kristoffer Eriksen | 7.3 | 13.66 | 23.3 | 4.29 | 78.3 | 1.28 | 93.5 |
| HOERL Jan | 7.5 | 13.32 | 23 | 4.35 | 77.4 | 1.29 | 93.2 |
| LANGMO Isak Andreas | 5.6 | 17.86 | 18.4 | 5.44 | 69.8 | 1.43 | 82.1 |
| ORTNER Maximilian | 5.2 | 19.07 | 16.8 | 5.95 | 66.2 | 1.51 | 90.1 |
| NIKAIDO Ren | 3.7 | 27.17 | 12.6 | 7.96 | 53.9 | 1.86 | 83 |
| DESCHWANDEN Gregor | 2.8 | 35.97 | 9.2 | 10.86 | 43.5 | 2.3 | 88 |
| AIGNER Clemens | 2.3 | 43.76 | 7.1 | 13.99 | 37.5 | 2.67 | 84.6 |
| LANISEK Anze | 2.1 | 47.17 | 7.1 | 14.04 | 35.5 | 2.81 | 83.9 |
| PREVC Domen | 2.1 | 48.31 | 6.7 | 14.97 | 33.8 | 2.96 | 75.1 |
| NAKAMURA Naoki | 1.8 | 55.56 | 6.3 | 15.99 | 31.2 | 3.21 | 80.2 |
| GRANERUD Halvor Egner | 1.5 | 65.79 | 5 | 20.02 | 27.1 | 3.69 | 83.2 |
| HAUSWIRTH Sandro | 1.1 | 93.46 | 3.5 | 28.29 | 18.8 | 5.32 | 75.5 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-13_titiseeneustadt_M_WC_race_fis-7811` | Mode: `blend_adj` | Config reference: `4199652937` | Seed: 20800
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
