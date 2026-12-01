# Titisee-Neustadt - Men's World Cup - Race 1 of 2

Sat 12 Dec 2026 | Large Hill HS142 | FIS race 7810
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
- Jump component uses results dated before 2026-12-12 plus same-day sessions that started before this one (start unknown): none; excluded: FIS 7809 (incomplete).
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-12-01 18:58:30. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 21.5 | 4.65 | 55.6 | 1.8 | 98.2 | 1.02 | 94.7 |
| EMBACHER Stephan | 21.1 | 4.75 | 54.9 | 1.82 | 98.1 | 1.02 | 92.6 |
| TSCHOFENIG Daniel | 8.4 | 11.96 | 26.3 | 3.81 | 82.9 | 1.21 | 90.8 |
| SUNDAL Kristoffer Eriksen | 7.4 | 13.42 | 23.7 | 4.22 | 79.3 | 1.26 | 93.8 |
| HOERL Jan | 6.9 | 14.4 | 23 | 4.34 | 78.4 | 1.28 | 93 |
| ORTNER Maximilian | 5.3 | 18.89 | 17.3 | 5.78 | 67.5 | 1.48 | 90.2 |
| NIKAIDO Ren | 4 | 24.91 | 12.8 | 7.82 | 56.1 | 1.78 | 82.6 |
| LANGMO Isak Andreas | 3.6 | 28.05 | 12 | 8.36 | 53.2 | 1.88 | 78.7 |
| DESCHWANDEN Gregor | 2.9 | 34.13 | 9.6 | 10.44 | 44.6 | 2.24 | 88.1 |
| AIGNER Clemens | 2.4 | 42.46 | 8 | 12.55 | 39 | 2.56 | 83.9 |
| LANISEK Anze | 2.4 | 41.15 | 7.6 | 13.12 | 36.9 | 2.71 | 84.1 |
| PREVC Domen | 1.8 | 55.25 | 6.5 | 15.29 | 33.5 | 2.98 | 76 |
| NAKAMURA Naoki | 1.9 | 53.62 | 6.2 | 16.08 | 31.4 | 3.19 | 80.7 |
| GRANERUD Halvor Egner | 1.5 | 68.03 | 5.3 | 19.03 | 28.2 | 3.54 | 83.1 |
| HAUSWIRTH Sandro | 1.1 | 90.91 | 3.6 | 27.43 | 20.3 | 4.93 | 75.6 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.
Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](../profiles/profiles.md).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-12-12_titiseeneustadt_M_WC_race_fis-7810` | Mode: `blend` | Config reference: `4199652937` | Seed: 20799
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../docs/OUTPUTS.md).
