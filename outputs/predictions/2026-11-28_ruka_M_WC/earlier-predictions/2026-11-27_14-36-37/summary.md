# Ruka - Men's World Cup - Race 1 of 2

Sat 28 Nov 2026 | Large Hill HS142 | FIS race 7802
Scheduled start: 17:30 (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Fri 27 Nov 18:15: Qualification (FIS 7801)
- Sat 28 Nov 17:30: Race 1 (FIS 7802)
- Sun 29 Nov time not listed: Qualification (FIS 8044)
- Sun 29 Nov 15:20: Race 2 (FIS 7803)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance (`blend`).
- Field: 50 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: not recorded.
- Card requests: fis. Actual source: previous.
- Elo results through: not recorded in original forecast.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-11-27 14:36:37. Timestamp zone: Not recorded.
- Format conversion only; original prices unchanged. Later enrichment from cached schedule; not original forecast metadata.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| SUNDAL Kristoffer Eriksen | 17.7 | 5.65 | 48.1 | 2.08 | 96.3 | 1.04 | 97.3 |
| EMBACHER Stephan | 17.2 | 5.8 | 47.4 | 2.11 | 96.6 | 1.04 | 92.8 |
| ZIMMERMANN Raffael | 11.6 | 8.64 | 34 | 2.94 | 90 | 1.11 | 95.8 |
| PREVC Domen | 8.5 | 11.79 | 26.2 | 3.81 | 82.8 | 1.21 | 87.9 |
| HOERL Jan | 7.6 | 13.2 | 23 | 4.34 | 79.3 | 1.26 | 95 |
| LANISEK Anze | 5.7 | 17.48 | 19.2 | 5.22 | 72.5 | 1.38 | 91.6 |
| LANGMO Isak Andreas | 5.8 | 17.29 | 18.8 | 5.31 | 71.3 | 1.4 | 86.1 |
| TSCHOFENIG Daniel | 5.9 | 16.89 | 18.4 | 5.42 | 70.4 | 1.42 | 86.6 |
| LINDVIK Marius | 4.1 | 24.33 | 13.3 | 7.52 | 57.6 | 1.74 | 86.7 |
| NIKAIDO Ren | 2.5 | 40.65 | 8.2 | 12.2 | 41.8 | 2.39 | 81.3 |
| AIGNER Clemens | 2.2 | 44.54 | 7 | 14.3 | 35.6 | 2.81 | 80.1 |
| GRANERUD Halvor Egner | 2 | 49.63 | 6.3 | 15.96 | 33.2 | 3.01 | 85.5 |
| ORTNER Maximilian | 1.5 | 65.57 | 4.9 | 20.58 | 26.2 | 3.81 | 81.6 |
| HAUSWIRTH Sandro | 1.3 | 79.05 | 4.3 | 23.36 | 23.8 | 4.21 | 89.8 |
| DESCHWANDEN Gregor | 1 | 97.56 | 3.5 | 28.99 | 21.1 | 4.73 | 85.5 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.

## Head-to-head - finish ahead in this competition

| Athlete 1 | Athlete 2 | Athlete 1 wins (%) | Fair odds: 1 | Athlete 2 wins (%) | Fair odds: 2 | Past meetings: 1-2 |
|---|---|---|---|---|---|---|
| PREVC Domen | KOBAYASHI Ryoyu | 80.4 | 1.24 | 19.6 | 5.1 | 72-50 |
| SUNDAL Kristoffer Eriksen | HOERL Jan | 62.5 | 1.6 | 37.5 | 2.67 | 19-80 |
| EMBACHER Stephan | TSCHOFENIG Daniel | 66 | 1.51 | 34 | 2.94 | 34-77 |
| RAIMUND Philipp | WELLINGER Andreas | 83.6 | 1.2 | 16.4 | 6.09 | 57-62 |

Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.
The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-11-28_ruka_M_WC` | Mode: `blend` | Config reference: `86a87efd5e` | Seed: 20785
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
