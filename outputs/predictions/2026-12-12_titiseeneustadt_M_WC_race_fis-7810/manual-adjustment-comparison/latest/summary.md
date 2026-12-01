# Titisee-Neustadt - Men's World Cup - Race 1 of 2

Sat 12 Dec 2026 | Large Hill HS142 | FIS race 7810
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
- Jump component uses results dated before 2026-12-12 plus same-day sessions that started before this one (start unknown): none; excluded: FIS 7809 (incomplete).
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: yes; compare with the unadjusted forecast.
- Forecast produced: 2026-12-01 18:58:34. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 20.9 | 4.79 | 54.2 | 1.84 | 97.9 | 1.02 | 94.7 |
| EMBACHER Stephan | 20.5 | 4.88 | 53.6 | 1.86 | 97.7 | 1.02 | 92.5 |
| TSCHOFENIG Daniel | 8.1 | 12.28 | 25.5 | 3.92 | 81.7 | 1.22 | 90.8 |
| SUNDAL Kristoffer Eriksen | 7.2 | 13.86 | 23 | 4.35 | 78 | 1.28 | 93.8 |
| HOERL Jan | 6.8 | 14.78 | 22.5 | 4.44 | 77.2 | 1.3 | 92.9 |
| LANGMO Isak Andreas | 5.7 | 17.65 | 18.4 | 5.43 | 69.4 | 1.44 | 82.1 |
| ORTNER Maximilian | 5.6 | 17.86 | 16.9 | 5.9 | 66.7 | 1.5 | 90.2 |
| NIKAIDO Ren | 3.8 | 26.46 | 12.6 | 7.92 | 54.5 | 1.84 | 82.5 |
| DESCHWANDEN Gregor | 2.9 | 34.72 | 9.4 | 10.68 | 43.5 | 2.3 | 88.1 |
| AIGNER Clemens | 2.3 | 43.01 | 7.9 | 12.73 | 37.9 | 2.64 | 83.8 |
| LANISEK Anze | 2.4 | 42.02 | 7.5 | 13.39 | 35.9 | 2.79 | 84 |
| PREVC Domen | 1.8 | 56.66 | 6.4 | 15.67 | 32.7 | 3.05 | 76 |
| NAKAMURA Naoki | 1.8 | 54.05 | 6.2 | 16.18 | 30.6 | 3.27 | 80.7 |
| GRANERUD Halvor Egner | 1.5 | 68.49 | 5.1 | 19.61 | 27.4 | 3.65 | 83.1 |
| HAUSWIRTH Sandro | 1.1 | 91.74 | 3.6 | 27.97 | 19.8 | 5.05 | 75.5 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-12_titiseeneustadt_M_WC_race_fis-7810` | Mode: `blend_adj` | Config reference: `4199652937` | Seed: 20799
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
