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

- Model: Production model: Elo + jump performance with manual adjustments (`blend_adj`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: 7803.
- Card requests: fis. Actual source: previous.
- Elo results through: 2026-11-29.
- Jump component uses results dated before 2026-12-05 plus same-day sessions that started before this one (start unknown): none.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: yes; compare with the unadjusted forecast.
- Forecast produced: 2026-12-01 18:57:36. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 21.5 | 4.64 | 54.9 | 1.82 | 98 | 1.02 | 93.7 |
| LINDVIK Marius | 19.7 | 5.08 | 51.9 | 1.92 | 97.4 | 1.03 | 95.1 |
| HOERL Jan | 8.6 | 11.57 | 27 | 3.7 | 83.5 | 1.2 | 94.6 |
| TSCHOFENIG Daniel | 7.3 | 13.7 | 23.2 | 4.32 | 78.2 | 1.28 | 91 |
| SUNDAL Kristoffer Eriksen | 7.3 | 13.76 | 23 | 4.36 | 76.8 | 1.3 | 94.6 |
| LANGMO Isak Andreas | 5.9 | 16.92 | 19 | 5.26 | 71.2 | 1.41 | 84.1 |
| ORTNER Maximilian | 5 | 19.84 | 17.3 | 5.79 | 67.5 | 1.48 | 91.3 |
| NIKAIDO Ren | 3.5 | 28.25 | 11.7 | 8.54 | 52.7 | 1.9 | 83.7 |
| DESCHWANDEN Gregor | 2.6 | 38.46 | 8.6 | 11.7 | 41.6 | 2.4 | 88.6 |
| PREVC Domen | 2.6 | 39.14 | 8.5 | 11.76 | 41.1 | 2.43 | 79.7 |
| AIGNER Clemens | 2.3 | 43.76 | 8 | 12.58 | 39.3 | 2.54 | 85.9 |
| LANISEK Anze | 1.7 | 59.52 | 6.3 | 15.84 | 32.7 | 3.06 | 84.3 |
| NAKAMURA Naoki | 1.8 | 56.02 | 5.9 | 16.92 | 31 | 3.22 | 81.5 |
| GRANERUD Halvor Egner | 1.5 | 66.89 | 5.3 | 18.85 | 26 | 3.84 | 84.4 |
| HAUSWIRTH Sandro | 1.2 | 82.64 | 4.2 | 24.01 | 22.3 | 4.48 | 77.6 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-05_wisla_M_WC_race_fis-7805` | Mode: `blend_adj` | Config reference: `4199652937` | Seed: 20792
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
