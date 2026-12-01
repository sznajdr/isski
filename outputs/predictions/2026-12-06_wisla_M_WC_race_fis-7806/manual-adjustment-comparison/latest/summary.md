# Wisla - Men's World Cup - Race 2 of 2

Sun 06 Dec 2026 | Large Hill HS134 | FIS race 7806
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
- Jump component uses results dated before 2026-12-06 plus same-day sessions that started before this one (start unknown): none; excluded: FIS 8015 (incomplete).
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: yes; compare with the unadjusted forecast.
- Forecast produced: 2026-12-01 18:58:18. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 22 | 4.55 | 56.2 | 1.78 | 98.2 | 1.02 | 93.4 |
| LINDVIK Marius | 19.8 | 5.05 | 53.2 | 1.88 | 97.9 | 1.02 | 94.8 |
| TSCHOFENIG Daniel | 7.9 | 12.64 | 24.7 | 4.05 | 79.8 | 1.25 | 91 |
| SUNDAL Kristoffer Eriksen | 7 | 14.18 | 22.4 | 4.46 | 78 | 1.28 | 94.4 |
| HOERL Jan | 6.4 | 15.66 | 21.2 | 4.72 | 75 | 1.33 | 93.2 |
| LANGMO Isak Andreas | 6.1 | 16.46 | 19.8 | 5.05 | 72 | 1.39 | 83.7 |
| ORTNER Maximilian | 5.3 | 18.87 | 17.5 | 5.7 | 67.5 | 1.48 | 91 |
| NIKAIDO Ren | 3.8 | 26.04 | 12.4 | 8.05 | 54.3 | 1.84 | 83.5 |
| DESCHWANDEN Gregor | 2.6 | 39.14 | 9 | 11.1 | 43.1 | 2.32 | 88.7 |
| AIGNER Clemens | 2.6 | 37.88 | 8.4 | 11.88 | 40 | 2.5 | 85.9 |
| LANISEK Anze | 2 | 50.89 | 6.7 | 14.84 | 33.6 | 2.97 | 83.9 |
| PREVC Domen | 2.1 | 47.06 | 6.6 | 15.11 | 33.3 | 3 | 76.2 |
| NAKAMURA Naoki | 1.8 | 55.4 | 6.3 | 15.86 | 31.6 | 3.17 | 81.5 |
| GRANERUD Halvor Egner | 1.6 | 62.7 | 5.2 | 19.27 | 26.5 | 3.77 | 83.2 |
| HAUSWIRTH Sandro | 1.3 | 76.05 | 4.2 | 23.78 | 23 | 4.35 | 77.9 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-06_wisla_M_WC_race_fis-7806` | Mode: `blend_adj` | Config reference: `4199652937` | Seed: 20793
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
