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

- Model: Production model: Elo + jump performance (`blend`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: 7803.
- Card requests: fis. Actual source: previous.
- Elo results through: 2026-11-29.
- Jump component uses results dated before 2026-12-06 plus same-day sessions that started before this one (start unknown): none; excluded: FIS 8015 (incomplete).
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-12-01 18:58:13. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 22.7 | 4.41 | 57.6 | 1.74 | 98.5 | 1.02 | 93.4 |
| LINDVIK Marius | 20.4 | 4.9 | 54.7 | 1.83 | 98.1 | 1.02 | 94.8 |
| TSCHOFENIG Daniel | 8.1 | 12.41 | 25.4 | 3.94 | 80.9 | 1.24 | 91 |
| SUNDAL Kristoffer Eriksen | 7.2 | 13.91 | 23.1 | 4.34 | 79.3 | 1.26 | 94.4 |
| HOERL Jan | 6.6 | 15.26 | 21.8 | 4.59 | 76.2 | 1.31 | 93.2 |
| ORTNER Maximilian | 5.5 | 18.05 | 18.3 | 5.48 | 69.2 | 1.44 | 91 |
| LANGMO Isak Andreas | 3.8 | 26.67 | 12.6 | 7.93 | 55.2 | 1.81 | 80.3 |
| NIKAIDO Ren | 3.9 | 25.38 | 12.8 | 7.81 | 55.6 | 1.8 | 83.6 |
| DESCHWANDEN Gregor | 2.6 | 38.31 | 9.2 | 10.91 | 44.3 | 2.26 | 88.7 |
| AIGNER Clemens | 2.6 | 37.74 | 8.5 | 11.7 | 40.9 | 2.45 | 86 |
| LANISEK Anze | 2 | 50.51 | 7 | 14.38 | 34.5 | 2.89 | 84 |
| PREVC Domen | 2.2 | 46.08 | 6.7 | 14.83 | 34.1 | 2.93 | 76.2 |
| NAKAMURA Naoki | 1.8 | 54.64 | 6.4 | 15.56 | 32.3 | 3.1 | 81.6 |
| GRANERUD Halvor Egner | 1.6 | 61.73 | 5.3 | 18.83 | 27.4 | 3.65 | 83.3 |
| HAUSWIRTH Sandro | 1.3 | 75.19 | 4.3 | 23.39 | 23.5 | 4.25 | 77.9 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-06_wisla_M_WC_race_fis-7806` | Mode: `blend` | Config reference: `4199652937` | Seed: 20793
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../docs/OUTPUTS.md).
