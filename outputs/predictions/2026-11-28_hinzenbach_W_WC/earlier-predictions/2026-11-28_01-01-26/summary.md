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
- Field: 57 athletes. Qualification entry list (not the confirmed race field). Source race: not recorded.
- Card requests: fis. Actual source: fis_qual_entries.
- Elo results through: not recorded in original forecast.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-11-28 01:01:26. Timestamp zone: Not recorded.
- Format conversion only; original prices unchanged. Later enrichment from cached schedule; not original forecast metadata.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| STROEM Anna Odine | 25.2 | 3.97 | 63.7 | 1.57 | 99.7 | 1 | 96.7 |
| PREVC Nika | 13.5 | 7.4 | 40.6 | 2.46 | 97 | 1.03 | 81.3 |
| MARUYAMA Nozomi | 12.9 | 7.75 | 39.1 | 2.56 | 96.5 | 1.04 | 94.5 |
| VODAN Nika | 13 | 7.68 | 38.8 | 2.58 | 96.6 | 1.04 | 89.7 |
| MIDTSKOGEN Ingvild Synnoeve | 11.7 | 8.54 | 35.8 | 2.8 | 95.5 | 1.05 | 96.3 |
| ITO Yuki | 4.4 | 22.52 | 14.7 | 6.79 | 73 | 1.37 | 88.8 |
| PAGNIER Josephine | 2.7 | 37.59 | 10 | 10.02 | 58.2 | 1.72 | 87.3 |
| EDER Lisa | 2.5 | 39.22 | 8.6 | 11.68 | 52.7 | 1.9 | 69.5 |
| REISCH Agnes | 2.4 | 41.41 | 8.8 | 11.42 | 52.7 | 1.9 | 81.6 |
| ZENG Ping | 2.2 | 45.35 | 8 | 12.51 | 49.1 | 2.04 | 83.1 |
| TRAASERUD Heidi Dyhre | 1.8 | 55.87 | 6.4 | 15.66 | 42.6 | 2.35 | 89.4 |
| FREITAG Selina | 1.5 | 68.03 | 4.9 | 20.6 | 33.3 | 3 | 82.4 |
| STRATE Abigail | 1 | 102.56 | 3.5 | 28.25 | 23.8 | 4.2 | 80.6 |
| PINKELNIG Eva | 0.6 | 156.25 | 2.5 | 40.16 | 18.7 | 5.36 | 74.9 |
| SETO Yuka | 0.6 | 175.44 | 2 | 50.25 | 14.9 | 6.7 | 73.6 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.

## Head-to-head - finish ahead in this competition

| Athlete 1 | Athlete 2 | Athlete 1 wins (%) | Fair odds: 1 | Athlete 2 wins (%) | Fair odds: 2 | Past meetings: 1-2 |
|---|---|---|---|---|---|---|
| STROEM Anna Odine | MARUYAMA Nozomi | 59.5 | 1.68 | 40.5 | 2.47 | 65-36 |

Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.
The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-11-28_hinzenbach_W_WC` | Mode: `blend` | Config reference: `86a87efd5e` | Seed: 20785
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../../docs/OUTPUTS.md).
