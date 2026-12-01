# Hinzenbach - Women's World Cup - Race 1 of 2

Sat 28 Nov 2026 | Normal Hill HS90 | FIS race 7819
Scheduled start: 13:30 (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Sat 28 Nov 12:00: Qualification (FIS 7818)
- Sat 28 Nov 13:30: Race 1 (FIS 7819)
- Sun 29 Nov time not listed: Qualification (FIS 8045)
- Sun 29 Nov 10:15: Race 2 (FIS 7820)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance (`blend`).
- Field: 40 athletes. Previous-race ranked finishers (not a confirmed entry list). Source race: not recorded.
- Card requests: fis. Actual source: previous.
- Elo results through: not recorded in original forecast.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-11-27 14:36:58. Timestamp zone: Not recorded.
- Format conversion only; original prices unchanged. Later enrichment from cached schedule; not original forecast metadata.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| KVANDAL Eirin Maria | 39.6 | 2.53 | 82 | 1.22 | 100 | 1 | 97.5 |
| STROEM Anna Odine | 14.6 | 6.83 | 47.5 | 2.1 | 99.1 | 1.01 | 98 |
| PREVC Nika | 8.6 | 11.68 | 30.8 | 3.24 | 95.2 | 1.05 | 88.2 |
| VODAN Nika | 7.4 | 13.52 | 26.9 | 3.72 | 93.1 | 1.07 | 93.6 |
| MARUYAMA Nozomi | 7 | 14.21 | 26.5 | 3.78 | 92.9 | 1.08 | 96.8 |
| MIDTSKOGEN Ingvild Synnoeve | 5.9 | 16.81 | 21.6 | 4.63 | 89.1 | 1.12 | 97.6 |
| HANSEN Gyda Westvold | 5.3 | 18.83 | 20.4 | 4.89 | 86.8 | 1.15 | 97.5 |
| ITO Yuki | 2.3 | 43.2 | 9.2 | 10.86 | 60.7 | 1.65 | 94 |
| PAGNIER Josephine | 1.4 | 69.69 | 5.5 | 18.18 | 42.4 | 2.36 | 92.7 |
| EDER Lisa | 1.4 | 71.17 | 5.7 | 17.53 | 41.7 | 2.4 | 77.6 |
| REISCH Agnes | 1.5 | 68.73 | 5.1 | 19.42 | 40.1 | 2.49 | 90 |
| ZENG Ping | 1.3 | 79.68 | 4.6 | 21.91 | 36.4 | 2.74 | 91.2 |
| TRAASERUD Heidi Dyhre | 1 | 101.52 | 3.6 | 27.7 | 29.3 | 3.42 | 94.8 |
| FREITAG Selina | 0.6 | 155.04 | 2.6 | 38.24 | 22.7 | 4.41 | 91 |
| STRATE Abigail | 0.4 | 232.56 | 1.8 | 56.18 | 15.7 | 6.35 | 91.4 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.

## Head-to-head - finish ahead in this competition

| Athlete 1 | Athlete 2 | Athlete 1 wins (%) | Fair odds: 1 | Athlete 2 wins (%) | Fair odds: 2 | Past meetings: 1-2 |
|---|---|---|---|---|---|---|
| PREVC Nika | KVANDAL Eirin Maria | 28.9 | 3.46 | 71.1 | 1.41 | 53-31 |
| STROEM Anna Odine | MARUYAMA Nozomi | 60 | 1.67 | 40 | 2.5 | 67-36 |

Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.
The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-11-28_hinzenbach_W_WC` | Mode: `blend` | Config reference: `86a87efd5e` | Seed: 20785
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
