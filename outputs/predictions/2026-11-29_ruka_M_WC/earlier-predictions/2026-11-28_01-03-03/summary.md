# Ruka - Men's World Cup - Race 2 of 2

Sun 29 Nov 2026 | Large Hill HS142 | FIS race 7803
Scheduled start: 15:20 (cached FIS calendar). Venue-local interpretation: assumed.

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
- Forecast produced: 2026-11-28 01:03:03. Timestamp zone: Not recorded.
- Format conversion only; original prices unchanged. Later enrichment from cached schedule; not original forecast metadata.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| EMBACHER Stephan | 15.7 | 6.39 | 43.1 | 2.32 | 94.7 | 1.06 | 93.8 |
| HOERL Jan | 14.8 | 6.74 | 40.8 | 2.45 | 93.3 | 1.07 | 97.4 |
| SUNDAL Kristoffer Eriksen | 14 | 7.15 | 39.8 | 2.51 | 93.1 | 1.07 | 97.7 |
| TSCHOFENIG Daniel | 10.2 | 9.82 | 30.9 | 3.24 | 87.1 | 1.15 | 91.7 |
| LINDVIK Marius | 8.4 | 11.9 | 25.4 | 3.93 | 81.2 | 1.23 | 92.1 |
| LANISEK Anze | 6.5 | 15.33 | 20.5 | 4.88 | 73.5 | 1.36 | 91.7 |
| LANGMO Isak Andreas | 5.5 | 18.26 | 17.6 | 5.68 | 66 | 1.52 | 87.4 |
| ZIMMERMANN Raffael | 3.2 | 31.65 | 10.3 | 9.75 | 45.7 | 2.19 | 90.6 |
| ORTNER Maximilian | 2.7 | 36.9 | 9.2 | 10.84 | 44.1 | 2.27 | 88.7 |
| HAUSWIRTH Sandro | 2.8 | 35.97 | 8.8 | 11.39 | 40.7 | 2.46 | 93.7 |
| AIGNER Clemens | 2.5 | 39.92 | 8.3 | 12.09 | 40 | 2.5 | 83 |
| PREVC Domen | 2.3 | 43.76 | 7.5 | 13.31 | 37.6 | 2.66 | 80.4 |
| DESCHWANDEN Gregor | 1.9 | 51.41 | 6.1 | 16.46 | 30.4 | 3.29 | 90.2 |
| NIKAIDO Ren | 1.8 | 56.18 | 5.6 | 17.89 | 28 | 3.58 | 78.8 |
| KOBAYASHI Ryoyu | 1.4 | 72.2 | 4.7 | 21.07 | 25 | 4 | 82.6 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.

## Head-to-head - finish ahead in this competition

| Athlete 1 | Athlete 2 | Athlete 1 wins (%) | Fair odds: 1 | Athlete 2 wins (%) | Fair odds: 2 | Past meetings: 1-2 |
|---|---|---|---|---|---|---|
| PREVC Domen | KOBAYASHI Ryoyu | 57.3 | 1.74 | 42.7 | 2.34 | 71-51 |
| SUNDAL Kristoffer Eriksen | HOERL Jan | 49.7 | 2.01 | 50.3 | 1.99 | 19-81 |
| EMBACHER Stephan | TSCHOFENIG Daniel | 56.2 | 1.78 | 43.8 | 2.28 | 33-78 |
| RAIMUND Philipp | WELLINGER Andreas | 80.6 | 1.24 | 19.4 | 5.16 | 57-62 |

Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.
The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-11-29_ruka_M_WC` | Mode: `blend` | Config reference: `86a87efd5e` | Seed: 20786
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
