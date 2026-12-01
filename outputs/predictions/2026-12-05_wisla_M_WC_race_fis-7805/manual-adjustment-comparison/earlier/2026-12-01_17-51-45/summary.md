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
- Forecast produced: 2026-12-01 17:51:45. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 22.1 | 4.53 | 56.2 | 1.78 | 98.3 | 1.02 | 93.7 |
| LINDVIK Marius | 20.2 | 4.94 | 53.2 | 1.88 | 97.8 | 1.02 | 95.1 |
| HOERL Jan | 8.8 | 11.32 | 27.7 | 3.61 | 84.5 | 1.18 | 94.6 |
| TSCHOFENIG Daniel | 7.4 | 13.47 | 23.7 | 4.22 | 79.3 | 1.26 | 91 |
| SUNDAL Kristoffer Eriksen | 7.5 | 13.38 | 23.5 | 4.25 | 78 | 1.28 | 94.6 |
| ORTNER Maximilian | 5.5 | 18.15 | 17.5 | 5.72 | 68.4 | 1.46 | 91.3 |
| LANGMO Isak Andreas | 3.5 | 28.41 | 12.5 | 7.99 | 55.6 | 1.8 | 81.3 |
| NIKAIDO Ren | 3.6 | 27.66 | 12 | 8.33 | 54 | 1.85 | 83.8 |
| DESCHWANDEN Gregor | 2.6 | 38.24 | 8.8 | 11.4 | 42.7 | 2.34 | 88.7 |
| PREVC Domen | 2.6 | 38.39 | 8.7 | 11.47 | 42.1 | 2.38 | 79.7 |
| AIGNER Clemens | 2.4 | 42.46 | 8.2 | 12.22 | 40.4 | 2.48 | 86 |
| LANISEK Anze | 1.7 | 59.17 | 6.5 | 15.43 | 33.6 | 2.98 | 84.3 |
| NAKAMURA Naoki | 1.8 | 55.87 | 6 | 16.63 | 31.8 | 3.14 | 81.6 |
| GRANERUD Halvor Egner | 1.5 | 64.72 | 5.4 | 18.48 | 26.8 | 3.74 | 84.4 |
| HAUSWIRTH Sandro | 1.2 | 82.99 | 4.2 | 23.72 | 22.9 | 4.37 | 77.6 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-05_wisla_M_WC_race_fis-7805` | Mode: `blend_adj` | Config reference: `4199652937` | Seed: 20792
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
