# Hinzenbach - Women's World Cup - Race 2 of 2

Sun 29 Nov 2026 | Normal Hill HS90 | FIS race 7820
Scheduled start: 10:15 (cached FIS calendar). Venue-local interpretation: assumed.

## Weekend schedule

- Sat 28 Nov 12:00: Qualification (FIS 7818)
- Sat 28 Nov 13:30: Race 1 (FIS 7819)
- Sun 29 Nov time not listed: Qualification (FIS 8045)
- Sun 29 Nov 10:15: Race 2 (FIS 7820)
Race order is derived from the cached event schedule, not an official FIS race title.

## Prediction basis

- Model: Production model: Elo + jump performance (`blend`).
- Field: 57 athletes. Qualification entry list (not the confirmed race field). Source race: 8045.
- Card requests: fis. Actual source: fis_qual_entries.
- Elo results through: 2026-11-28.
- Jump component uses results dated before 2026-11-29; same-day results are excluded.
- Athletes without Elo history: 0 (retained with model priors).
- Manual adjustments: none.
- Forecast produced: 2026-11-29 01:07:49. Timestamp zone: +0100.

## Model evidence and limits

Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.
Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.
Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.

## Winner and place markets - first 15 athletes in model order

| Athlete | Win (%) | Win fair odds | Top 3 (%) | Top 3 fair odds | Top 10 (%) | Top 10 fair odds | Reach final round (%) |
|---|---|---|---|---|---|---|---|
| PREVC Nika | 27.2 | 3.67 | 69.2 | 1.44 | 100 | 1 | 90.8 |
| STROEM Anna Odine | 24.6 | 4.07 | 64.9 | 1.54 | 99.9 | 1 | 97.9 |
| VODAN Nika | 15.8 | 6.33 | 49 | 2.04 | 99.5 | 1 | 94.6 |
| MIDTSKOGEN Ingvild Synnoeve | 9.5 | 10.58 | 32.6 | 3.07 | 97.8 | 1.02 | 98.1 |
| EDER Lisa | 6 | 16.56 | 20.7 | 4.84 | 91.9 | 1.09 | 81.8 |
| MARUYAMA Nozomi | 3.6 | 27.93 | 12.7 | 7.88 | 79.6 | 1.26 | 92.2 |
| PAGNIER Josephine | 3.4 | 29.15 | 12.5 | 7.97 | 78.5 | 1.27 | 94.2 |
| REISCH Agnes | 2.7 | 36.83 | 10.3 | 9.73 | 71.4 | 1.4 | 89.8 |
| STRATE Abigail | 1.3 | 79.68 | 5.1 | 19.76 | 45.7 | 2.19 | 93.4 |
| ZENG Ping | 1.1 | 93.02 | 4 | 25.25 | 36.9 | 2.71 | 86.4 |
| TWARDOSZ Anna | 1 | 99.01 | 3.7 | 26.99 | 35.8 | 2.79 | 83.4 |
| FREITAG Selina | 0.9 | 112.36 | 3.6 | 27.78 | 35.1 | 2.85 | 87 |
| ITO Yuki | 0.7 | 141.84 | 2.7 | 37.11 | 28.1 | 3.55 | 81.6 |
| TRAASERUD Heidi Dyhre | 0.7 | 152.67 | 2.5 | 39.84 | 26.3 | 3.81 | 85.1 |
| LOUTITT Alexandria | 0.3 | 363.64 | 1.1 | 90.5 | 13.1 | 7.62 | 73.2 |

Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.
Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).
Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.

## Head-to-head - finish ahead in this competition

| Athlete 1 | Athlete 2 | Athlete 1 wins (%) | Fair odds: 1 | Athlete 2 wins (%) | Fair odds: 2 | Past meetings: 1-2 |
|---|---|---|---|---|---|---|
| STROEM Anna Odine | MARUYAMA Nozomi | 75.8 | 1.32 | 24.2 | 4.13 | 67-36 |

Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.
The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).

DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.

## Run reference

Card: `2026-11-29_hinzenbach_W_WC` | Mode: `blend` | Config reference: `cdbfe16b57` | Seed: 20786
Schema: 2. Column definitions and mode-specific units: [output dictionary](../../../../docs/OUTPUTS.md).
