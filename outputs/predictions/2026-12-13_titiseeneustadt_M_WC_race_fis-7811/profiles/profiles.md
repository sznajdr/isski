# PDF profiles - Titisee-Neustadt 2026-12-13 (men)

Descriptive layer from the frozen Official-Results PDFs. It does not change the prices in this folder.
Corpus: World Cup only. Window from 2024-07-01. Components built 2026-12-01 17:19:08. Card as-of 2026-12-13.
Sufficiency: n>=10 sessions, >=2 seasons, SE<=0.25 (model z units). 47 of 50 entrants sufficient.
No same-day session entered the model state; the PDF profiles use strictly earlier dates only.

## Hill

Sourced geometry (config/hills_geometry.csv; blanks are unknown):

| HS | K | inrun m | inrun deg | table m | table deg | table h | landing deg | h/n | km/h | rebuilt |
|---|---|---|---|---|---|---|---|---|---|---|
| 142 | 125 | 98.1 | 35.0 | 6.70 | 11.00 | 3.13 | - | - | 93.0 | 2018 |

Source: [de.wikipedia Hochfirstschanze + Hochschwarzwald press release](https://de.wikipedia.org/wiki/Hochfirstschanze). Notes: Table height 3.13 m from the 2015 press release; landing steepest 38 deg at 120 m per that release (beta not sourced)

| Era | races | jumps | median m | p90 m | km/h | wind >1 | comp | r2/r1 | pts 1/10/30 |
|---|---|---|---|---|---|---|---|---|---|
| 2025-2027 | 4 | 275 | 129.0 | 138.0 | 89.9 | 0 | 0.34 | 0.59 | 147/133/115 |

## Field - level

M mean = model mu + form + hill. P now = profile class + form + hill offset. P-M is the difference of two DIFFERENT estimators.
The model's mu is a deliberately slow state (gain 1/(n0 + n)); a positive P-M on a strong athlete is that damping, not an error and not an adjustment size. M# / P# are the comparable part: ranks in this field by model mean and by profile now.

| Athlete | M mean | M# | P now | P# | P-M | n | SE | Win % | Status |
|---|---|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 0.96 | 1 | 0.72 | 7 | -0.24 | 85 | 0.06 | 21.5 | ok |
| EMBACHER Stephan | 0.90 | 2 | 1.04 | 1 | 0.15 | 78 | 0.08 | 20.5 | ok |
| TSCHOFENIG Daniel | 0.73 | 4 | 0.97 | 3 | 0.24 | 100 | 0.05 | 8.3 | ok |
| HOERL Jan | 0.67 | 5 | 1.04 | 2 | 0.37 | 86 | 0.04 | 7.7 | ok |
| SUNDAL Kristoffer Eriksen | 0.75 | 3 | 0.96 | 4 | 0.21 | 87 | 0.05 | 7.5 | ok |
| ORTNER Maximilian | 0.65 | 6 | 0.69 | 10 | 0.03 | 93 | 0.05 | 5.2 | ok |
| NIKAIDO Ren | 0.57 | 8 | 0.58 | 12 | 0.01 | 96 | 0.05 | 3.9 | ok |
| LANGMO Isak Andreas | 0.62 | 7 | 0.70 | 9 | 0.08 | 34 | 0.11 | 3.4 | ok |
| DESCHWANDEN Gregor | 0.52 | 9 | 0.51 | 13 | -0.01 | 98 | 0.05 | 2.8 | ok |
| AIGNER Clemens | 0.40 | 13 | 0.20 | 21 | -0.21 | 16 | 0.15 | 2.3 | ok |
| PREVC Domen | 0.38 | 14 | 0.92 | 5 | 0.54 | 98 | 0.07 | 2.1 | ok |
| LANISEK Anze | 0.43 | 11 | 0.73 | 6 | 0.31 | 91 | 0.05 | 2.1 | ok |
| NAKAMURA Naoki | 0.36 | 15 | 0.16 | 23 | -0.20 | 91 | 0.05 | 1.8 | ok |
| GRANERUD Halvor Egner | 0.46 | 10 | 0.59 | 11 | 0.12 | 85 | 0.06 | 1.5 | ok |
| HAUSWIRTH Sandro | 0.24 | 19 | 0.42 | 15 | 0.18 | 57 | 0.07 | 1.1 | ok |
| AIGRO Artti | 0.41 | 12 | 0.16 | 22 | -0.25 | 81 | 0.05 | 1.1 | ok |
| KRAFT Stefan | 0.35 | 16 | 0.43 | 14 | 0.08 | 91 | 0.06 | 1.0 | ok |
| PASCHKE Pius | 0.24 | 17 | 0.15 | 24 | -0.09 | 92 | 0.06 | 0.7 | ok |
| FOUBERT Valentin | 0.23 | 20 | 0.24 | 18 | 0.02 | 97 | 0.05 | 0.7 | ok |
| KOBAYASHI Ryoyu | 0.10 | 23 | 0.71 | 8 | 0.62 | 96 | 0.05 | 0.7 | ok |
| LOHER Henry | 0.24 | 18 | -0.05 | 29 | -0.29 | 5 | 0.28 | 0.6 | insufficient |
| RAIMUND Philipp | 0.17 | 21 | 0.41 | 16 | 0.25 | 93 | 0.06 | 0.5 | ok |
| WASEK Pawel | 0.10 | 22 | -0.21 | 36 | -0.31 | 84 | 0.06 | 0.4 | ok |
| AALTO Antti | -0.00 | 27 | 0.10 | 25 | 0.11 | 85 | 0.06 | 0.4 | ok |
| TOMASIAK Kacper | 0.07 | 24 | 0.33 | 17 | 0.26 | 46 | 0.07 | 0.4 | ok |
| WELLINGER Andreas | -0.03 | 28 | -0.17 | 34 | -0.14 | 91 | 0.06 | 0.3 | ok |
| ZAJC Timi | 0.01 | 25 | 0.21 | 20 | 0.19 | 86 | 0.06 | 0.3 | ok |
| IMHOF Remo | -0.17 | 30 | 0.22 | 19 | 0.38 | 18 | 0.16 | 0.2 | ok |
| VASSILYEV Danil | 0.01 | 26 | -0.14 | 33 | -0.15 | 60 | 0.08 | 0.2 | ok |
| COLBY Jason | -0.31 | 32 | -0.23 | 37 | 0.09 | 54 | 0.08 | 0.1 | ok |
| ZOGRAFSKI Vladimir | -0.13 | 29 | -0.01 | 27 | 0.11 | 86 | 0.06 | 0.1 | ok |
| PEIER Killian | -0.38 | 33 | -0.28 | 38 | 0.10 | 70 | 0.06 | 0.1 | ok |
| VAGUL Kaimar | -0.43 | 35 | -0.18 | 35 | 0.25 | 14 | 0.17 | 0.1 | ok |
| FRANTZ Tate | -0.17 | 31 | -0.11 | 30 | 0.06 | 83 | 0.06 | 0.1 | ok |
| FORFANG Johann Andre | -0.55 | 39 | 0.10 | 26 | 0.65 | 89 | 0.06 | 0.0 | ok |
| KOT Maciej | -0.42 | 34 | -0.30 | 39 | 0.12 | 58 | 0.06 | 0.0 | ok |
| NAKAMURA Yuto | -0.90 | 48 | -0.41 | 42 | 0.49 | 3 | 0.39 | 0.0 | insufficient |
| OBLAK Rok | -0.53 | 38 | -0.31 | 40 | 0.21 | 71 | 0.06 | 0.0 | ok |
| KESSELI Juri | -0.73 | 44 | -0.34 | 41 | 0.39 | 32 | 0.08 | 0.0 | ok |
| HOFFMANN Felix | -0.46 | 37 | -0.02 | 28 | 0.44 | 67 | 0.09 | 0.0 | ok |
| SATO Yukiya | -0.44 | 36 | -0.12 | 32 | 0.32 | 69 | 0.06 | 0.0 | ok |
| KAPUSTIK Hektor | -0.81 | 46 | -0.85 | 50 | -0.04 | 37 | 0.11 | 0.0 | ok |
| KUISMA Tomas | -0.96 | 49 | -0.11 | 31 | 0.85 | 5 | 0.23 | 0.0 | insufficient |
| SONG Qiwu | -1.21 | 50 | -0.47 | 43 | 0.74 | 11 | 0.22 | 0.0 | ok |
| KOUDELKA Roman | -0.61 | 41 | -0.62 | 48 | -0.01 | 58 | 0.07 | 0.0 | ok |
| BRESADOLA Giovanni | -0.90 | 47 | -0.56 | 47 | 0.34 | 47 | 0.08 | 0.0 | ok |
| BICKNER Kevin | -0.69 | 43 | -0.49 | 44 | 0.20 | 93 | 0.06 | 0.0 | ok |
| VALTO Kasperi | -0.57 | 40 | -0.52 | 45 | 0.05 | 43 | 0.08 | 0.0 | ok |
| WOLNY Jakub | -0.67 | 42 | -0.72 | 49 | -0.05 | 40 | 0.10 | 0.0 | ok |
| JONIAK Klemens | -0.79 | 45 | -0.52 | 46 | 0.27 | 17 | 0.11 | 0.0 | ok |

### Components - what each estimator is built from

P form is a 60-day recency-weighted residual with the model's z units; the model's form is its own EWMA step. The two are shown side by side, not as a difference.

| Athlete | M mu | M form | M hill | P class | P form | P hill |
|---|---|---|---|---|---|---|
| LINDVIK Marius | 0.45 | 0.51 | 0.00 | 0.53 | 0.22 | -0.04 |
| EMBACHER Stephan | -0.05 | 0.94 | 0.00 | 0.67 | 0.38 | -0.01 |
| TSCHOFENIG Daniel | 0.48 | 0.25 | 0.00 | 1.02 | -0.06 | 0.01 |
| HOERL Jan | 0.49 | 0.18 | 0.00 | 0.96 | 0.06 | 0.03 |
| SUNDAL Kristoffer Eriksen | 0.27 | 0.48 | 0.00 | 0.52 | 0.40 | 0.05 |
| ORTNER Maximilian | 0.05 | 0.60 | 0.00 | 0.50 | 0.13 | 0.05 |
| NIKAIDO Ren | 0.20 | 0.37 | 0.00 | 0.57 | -0.02 | 0.02 |
| LANGMO Isak Andreas | -0.15 | 0.77 | 0.00 | 0.12 | 0.61 | -0.02 |
| DESCHWANDEN Gregor | 0.28 | 0.24 | 0.00 | 0.45 | 0.06 | -0.01 |
| AIGNER Clemens | -0.17 | 0.57 | 0.00 | -0.03 | 0.14 | 0.09 |
| PREVC Domen | 0.13 | 0.25 | 0.00 | 1.10 | -0.10 | -0.08 |
| LANISEK Anze | 0.28 | 0.15 | 0.00 | 0.83 | -0.08 | -0.01 |
| NAKAMURA Naoki | 0.05 | 0.31 | 0.00 | 0.20 | 0.02 | -0.06 |
| GRANERUD Halvor Egner | 0.24 | 0.22 | 0.00 | 0.22 | 0.28 | 0.09 |
| HAUSWIRTH Sandro | -0.64 | 0.88 | 0.00 | -0.01 | 0.47 | -0.04 |
| AIGRO Artti | 0.08 | 0.33 | 0.00 | 0.01 | 0.13 | 0.02 |
| KRAFT Stefan | 0.49 | -0.13 | 0.00 | 0.66 | -0.24 | 0.01 |
| PASCHKE Pius | 0.25 | -0.01 | 0.00 | 0.23 | -0.08 | 0.00 |
| FOUBERT Valentin | 0.03 | 0.19 | 0.00 | 0.07 | 0.13 | 0.04 |
| KOBAYASHI Ryoyu | 0.27 | -0.18 | 0.00 | 0.77 | -0.09 | 0.03 |
| LOHER Henry | -0.05 | 0.29 | 0.00 | -0.06 | 0.01 | -0.00 |
| RAIMUND Philipp | 0.13 | 0.03 | 0.00 | 0.45 | -0.08 | 0.04 |
| WASEK Pawel | 0.15 | -0.05 | 0.00 | 0.04 | -0.25 | 0.01 |
| AALTO Antti | -0.16 | 0.16 | 0.00 | -0.02 | 0.18 | -0.05 |
| TOMASIAK Kacper | -0.44 | 0.51 | 0.00 | 0.32 | 0.02 | -0.00 |
| WELLINGER Andreas | 0.21 | -0.24 | 0.00 | 0.30 | -0.41 | -0.06 |
| ZAJC Timi | 0.10 | -0.09 | 0.00 | 0.31 | -0.11 | 0.01 |
| IMHOF Remo | -0.56 | 0.39 | 0.00 | -0.61 | 0.81 | 0.02 |
| VASSILYEV Danil | -0.33 | 0.33 | 0.00 | -0.65 | 0.51 | -0.00 |
| COLBY Jason | -0.28 | -0.03 | 0.00 | -0.23 | -0.05 | 0.05 |
| ZOGRAFSKI Vladimir | -0.05 | -0.08 | 0.00 | 0.11 | -0.20 | 0.08 |
| PEIER Killian | -0.08 | -0.30 | 0.00 | -0.37 | 0.07 | 0.03 |
| VAGUL Kaimar | -0.76 | 0.33 | 0.00 | -0.66 | 0.40 | 0.08 |
| FRANTZ Tate | 0.03 | -0.20 | 0.00 | -0.24 | 0.14 | -0.01 |
| FORFANG Johann Andre | 0.35 | -0.90 | 0.00 | 0.58 | -0.42 | -0.06 |
| KOT Maciej | -0.26 | -0.16 | 0.00 | -0.21 | -0.12 | 0.02 |
| NAKAMURA Yuto | -0.56 | -0.34 | 0.00 | -0.41 | -0.00 | 0.00 |
| OBLAK Rok | -0.34 | -0.19 | 0.00 | -0.38 | 0.05 | 0.02 |
| KESSELI Juri | -0.49 | -0.24 | 0.00 | -0.57 | 0.20 | 0.03 |
| HOFFMANN Felix | -0.33 | -0.13 | 0.00 | 0.32 | -0.42 | 0.09 |
| SATO Yukiya | -0.18 | -0.26 | 0.00 | -0.16 | 0.00 | 0.03 |
| KAPUSTIK Hektor | -0.68 | -0.14 | 0.00 | -0.81 | 0.02 | -0.06 |
| KUISMA Tomas | -0.72 | -0.24 | 0.00 | -0.26 | 0.15 | 0.00 |
| SONG Qiwu | -0.73 | -0.48 | 0.00 | -0.52 | 0.05 | -0.00 |
| KOUDELKA Roman | -0.22 | -0.39 | 0.00 | -0.57 | -0.06 | 0.01 |
| BRESADOLA Giovanni | -0.19 | -0.71 | 0.00 | -0.57 | 0.04 | -0.03 |
| BICKNER Kevin | -0.14 | -0.55 | 0.00 | -0.37 | -0.13 | 0.01 |
| VALTO Kasperi | -0.39 | -0.18 | 0.00 | -0.61 | 0.09 | -0.01 |
| WOLNY Jakub | -0.16 | -0.51 | 0.00 | -0.30 | -0.42 | -0.00 |
| JONIAK Klemens | -0.78 | -0.01 | 0.00 | -0.55 | 0.03 | -0.00 |

## Field - channels (now, percentile among sufficient athletes)

Length, style, speed and compensation-removed values are model-z units; speed and m per km/h are within-group units. In each cell: value (percentile).

| Athlete | Length | Style | Style/d | Speed | m per km/h | Comp-rem | R2 d | Vol | Miss Q | Miss F |
|---|---|---|---|---|---|---|---|---|---|---|
| LINDVIK Marius | 0.54 (91) | 0.09 (88) | 0.02 (63) | -1.05 (7) | 0.65 (94) | 0.65 (91) | -0.42 | 0.83 | 23 | 5 |
| EMBACHER Stephan | 0.75 (97) | 0.13 (96) | 0.03 (73) | -0.29 (32) | 0.74 (96) | 0.89 (97) | -0.14 | 1.00 | 21 | 20 |
| TSCHOFENIG Daniel | 0.83 (99) | 0.18 (100) | 0.07 (98) | 0.20 (63) | 0.75 (97) | 1.00 (100) | 0.10 | 0.66 | 10 | 4 |
| HOERL Jan | 0.82 (98) | 0.13 (97) | 0.03 (76) | -0.39 (28) | 0.83 (99) | 0.94 (98) | -0.10 | 0.59 | 11 | 2 |
| SUNDAL Kristoffer Eriksen | 0.83 (100) | 0.15 (99) | 0.03 (82) | 0.03 (57) | 0.78 (98) | 0.98 (99) | -0.35 | 0.64 | 19 | 8 |
| ORTNER Maximilian | 0.52 (89) | 0.11 (93) | 0.05 (92) | 0.72 (88) | 0.35 (84) | 0.62 (89) | -0.36 | 0.70 | 12 | 11 |
| NIKAIDO Ren | 0.54 (90) | 0.09 (87) | 0.02 (62) | 0.51 (78) | 0.54 (91) | 0.63 (90) | -0.52 | 0.82 | 10 | 4 |
| LANGMO Isak Andreas | 0.57 (93) | 0.08 (86) | 0.00 (50) | -0.14 (40) | 0.55 (92) | 0.66 (93) | -0.15 | 0.91 | 32 | 33 |
| DESCHWANDEN Gregor | 0.54 (92) | 0.07 (83) | -0.01 (42) | 1.18 (98) | 0.35 (83) | 0.62 (88) | -0.47 | 0.70 | 10 | 15 |
| AIGNER Clemens | 0.29 (80) | 0.05 (76) | 0.03 (81) | 0.41 (73) | 0.32 (81) | 0.36 (80) | -0.21 | 0.69 | 11 | 29 |
| PREVC Domen | 0.72 (96) | 0.11 (94) | 0.01 (54) | -0.00 (54) | 0.88 (100) | 0.88 (96) | -0.04 | 1.10 | 10 | 13 |
| LANISEK Anze | 0.58 (94) | 0.11 (91) | 0.03 (69) | 0.20 (64) | 0.60 (93) | 0.70 (94) | -0.21 | 0.73 | 12 | 0 |
| NAKAMURA Naoki | 0.18 (73) | 0.05 (74) | 0.03 (80) | -0.29 (33) | 0.15 (67) | 0.23 (74) | -0.49 | 0.76 | 17 | 23 |
| GRANERUD Halvor Egner | 0.31 (81) | 0.11 (92) | 0.06 (96) | -0.09 (46) | 0.31 (79) | 0.40 (81) | -0.61 | 0.91 | 13 | 25 |
| HAUSWIRTH Sandro | 0.42 (83) | 0.05 (71) | -0.00 (46) | 1.00 (97) | 0.20 (71) | 0.47 (82) | -0.21 | 0.71 | 19 | 42 |
| AIGRO Artti | 0.25 (77) | 0.01 (63) | -0.03 (20) | -0.81 (11) | 0.35 (85) | 0.26 (76) | -0.65 | 0.69 | 19 | 24 |
| KRAFT Stefan | 0.40 (82) | 0.11 (90) | 0.07 (99) | 0.62 (83) | 0.23 (74) | 0.49 (83) | -0.65 | 0.82 | 12 | 2 |
| PASCHKE Pius | 0.15 (70) | 0.06 (79) | 0.03 (79) | -0.55 (18) | 0.21 (72) | 0.21 (72) | -0.49 | 0.78 | 16 | 23 |
| FOUBERT Valentin | 0.25 (76) | 0.07 (84) | 0.04 (89) | -0.33 (30) | 0.24 (75) | 0.32 (77) | -0.50 | 0.70 | 14 | 28 |
| KOBAYASHI Ryoyu | 0.52 (88) | 0.14 (98) | 0.08 (100) | 0.64 (84) | 0.40 (88) | 0.66 (92) | -0.23 | 0.78 | 16 | 0 |
| LOHER Henry | 0.15 (-) | -0.02 (-) | -0.03 (-) | 0.12 (-) | 0.18 (-) | 0.08 (-) | -0.41 | 0.93 | 33 | 0 |
| RAIMUND Philipp | 0.47 (86) | 0.10 (89) | 0.04 (86) | 0.88 (93) | 0.36 (87) | 0.56 (87) | -0.45 | 0.93 | 10 | 14 |
| WASEK Pawel | -0.11 (52) | 0.01 (62) | 0.02 (67) | 0.34 (72) | -0.20 (46) | -0.10 (52) | -0.51 | 0.80 | 28 | 32 |
| AALTO Antti | 0.26 (78) | 0.06 (82) | 0.03 (78) | 0.27 (70) | 0.33 (82) | 0.33 (78) | -0.49 | 0.73 | 22 | 31 |
| TOMASIAK Kacper | 0.47 (84) | 0.04 (70) | -0.01 (37) | 0.43 (77) | 0.50 (90) | 0.52 (86) | -0.57 | 0.67 | 16 | 14 |
| WELLINGER Andreas | -0.04 (56) | 0.05 (72) | 0.06 (94) | 1.72 (100) | -0.39 (25) | -0.01 (59) | -0.48 | 0.75 | 18 | 26 |
| ZAJC Timi | 0.15 (71) | 0.05 (77) | 0.03 (74) | -0.55 (19) | 0.19 (70) | 0.21 (73) | -0.53 | 0.89 | 15 | 8 |
| IMHOF Remo | 0.27 (79) | 0.06 (81) | 0.02 (64) | -0.03 (52) | 0.23 (73) | 0.35 (79) | -0.23 | 1.07 | 50 | 67 |
| VASSILYEV Danil | 0.03 (61) | -0.03 (49) | -0.02 (23) | -1.10 (4) | 0.10 (64) | 0.01 (60) | -0.64 | 0.88 | 28 | 79 |
| COLBY Jason | -0.01 (59) | -0.02 (56) | -0.02 (27) | -0.33 (29) | 0.05 (61) | -0.03 (56) | -0.75 | 0.80 | 28 | 36 |
| ZOGRAFSKI Vladimir | 0.12 (64) | 0.03 (67) | 0.02 (59) | -1.19 (2) | 0.30 (78) | 0.16 (68) | -0.79 | 0.85 | 13 | 20 |
| PEIER Killian | -0.05 (54) | 0.04 (68) | 0.05 (93) | 0.66 (87) | -0.12 (52) | -0.01 (58) | -0.56 | 0.77 | 28 | 60 |
| VAGUL Kaimar | 0.09 (63) | -0.02 (57) | -0.01 (43) | -0.45 (23) | 0.06 (62) | 0.06 (62) | -0.30 | 1.05 | 73 | 67 |
| FRANTZ Tate | 0.14 (68) | 0.01 (64) | -0.00 (48) | 0.51 (79) | 0.12 (65) | 0.14 (66) | -0.86 | 0.84 | 25 | 37 |
| FORFANG Johann Andre | 0.15 (69) | 0.05 (73) | 0.05 (91) | -0.40 (27) | 0.16 (69) | 0.17 (69) | -0.25 | 0.78 | 12 | 7 |
| KOT Maciej | -0.22 (41) | -0.02 (54) | 0.01 (51) | 0.17 (61) | -0.26 (40) | -0.24 (43) | -0.65 | 0.65 | 13 | 56 |
| NAKAMURA Yuto | -0.29 (-) | -0.05 (-) | -0.01 (-) | -0.19 (-) | -0.30 (-) | -0.34 (-) | - | 0.83 | 100 | - |
| OBLAK Rok | -0.02 (58) | -0.04 (44) | -0.02 (26) | 0.73 (89) | -0.09 (54) | -0.05 (54) | -1.13 | 0.73 | 22 | 61 |
| KESSELI Juri | -0.15 (48) | -0.04 (43) | -0.02 (29) | 0.61 (82) | -0.15 (49) | -0.19 (48) | -0.62 | 0.64 | 52 | 64 |
| HOFFMANN Felix | 0.02 (60) | 0.04 (69) | 0.04 (88) | -0.52 (21) | 0.10 (63) | 0.07 (63) | -0.08 | 1.01 | 9 | 41 |
| SATO Yukiya | 0.20 (74) | -0.04 (42) | -0.05 (7) | -0.17 (36) | 0.25 (76) | 0.18 (70) | -0.84 | 0.76 | 21 | 33 |
| KAPUSTIK Hektor | -0.57 (13) | -0.09 (19) | -0.00 (47) | -0.54 (20) | -0.55 (13) | -0.67 (13) | -0.38 | 0.95 | 62 | 73 |
| KUISMA Tomas | 0.07 (-) | 0.01 (-) | 0.00 (-) | 0.04 (-) | 0.04 (-) | 0.07 (-) | -0.29 | 0.69 | 75 | 0 |
| SONG Qiwu | -0.32 (32) | -0.06 (33) | 0.01 (52) | -1.16 (3) | -0.39 (-) | -0.38 (32) | - | 1.10 | 89 | 100 |
| KOUDELKA Roman | -0.44 (18) | -0.03 (46) | 0.02 (66) | -0.50 (22) | -0.44 (18) | -0.47 (20) | -0.38 | 0.79 | 43 | 81 |
| BRESADOLA Giovanni | -0.39 (22) | -0.07 (30) | -0.01 (38) | -0.17 (37) | -0.35 (31) | -0.46 (21) | -0.16 | 0.75 | 31 | 89 |
| BICKNER Kevin | -0.27 (34) | -0.10 (13) | -0.07 (1) | 0.78 (91) | -0.36 (30) | -0.39 (30) | -0.63 | 0.86 | 34 | 48 |
| VALTO Kasperi | -0.20 (42) | -0.07 (31) | -0.02 (22) | -0.17 (38) | -0.25 (42) | -0.27 (42) | -0.38 | 0.76 | 31 | 94 |
| WOLNY Jakub | -0.56 (14) | -0.06 (36) | 0.03 (72) | -0.78 (12) | -0.48 (16) | -0.61 (16) | -0.67 | 0.88 | 18 | 39 |
| JONIAK Klemens | -0.34 (28) | -0.10 (14) | -0.06 (6) | 0.55 (80) | -0.40 (22) | -0.44 (24) | -0.49 | 0.70 | 83 | 60 |

## Evidence - last sessions behind each rating

- **EMBACHER Stephan (8281)** (10 recent sessions):
  - 2026-03-27 Planica R1: z 0.92, 219.0 m, 103.7 km/h, wind -0.15, gate 12, comp 0.80, style 54.5
  - 2026-03-29 Planica R1: z -0.88, 202.5 m, 101.9 km/h, wind 0.19, gate 10, comp 0.18, style 55.0
  - 2026-03-29 Planica R2: z 0.38, 207.5 m, 100.7 km/h, wind 1.04, gate 8, comp 7.03, style 55.0
  - 2026-11-20 Lillehammer R1: z 0.89, 128.0 m, 86.8 km/h, wind 1.70, gate 4, comp 0.62, style 52.5
  - 2026-11-21 Lillehammer R1: z 1.80, 141.0 m, 88.1 km/h, wind 1.27, gate 5, comp 0.79, style 57.0
  - 2026-11-21 Lillehammer R2: z 1.65, 140.5 m, 87.9 km/h, wind 1.18, gate 5, comp 0.79, style 55.5
  - 2026-11-22 Lillehammer R1: z 1.37, 131.5 m, 89.2 km/h, wind -0.67, gate 7, comp 1.20, style 54.5
  - 2026-11-22 Lillehammer R1: z 1.60, 134.5 m, 88.6 km/h, wind -0.04, gate 6, comp 0.03, style 55.5
  - 2026-11-22 Lillehammer R2: z 0.73, 126.5 m, 88.5 km/h, wind -0.16, gate 6, comp 1.76, style 54.0
  - 2026-11-27 Ruka R1: z 1.36, 135.5 m, 86.3 km/h, wind -0.13, gate 11, comp 0.70, style 55.5

- **LANGMO Isak Andreas (219702)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -1.35, 215.5 m, 104.3 km/h, wind 0.06, gate 13, comp 0.11, style 54.0
  - 2026-03-29 Planica R1: z -0.20, 224.5 m, 102.1 km/h, wind 1.35, gate 10, comp 1.30, style 55.5
  - 2026-03-29 Planica R2: z 0.15, 221.0 m, 101.8 km/h, wind 1.01, gate 10, comp 5.15, style 54.0
  - 2026-11-20 Lillehammer R1: z 1.45, 135.5 m, 86.8 km/h, wind 1.69, gate 4, comp 0.61, style 54.0
  - 2026-11-21 Lillehammer R1: z 0.85, 127.0 m, 87.0 km/h, wind 1.23, gate 4, comp 1.03, style 53.5
  - 2026-11-21 Lillehammer R2: z 0.27, 130.5 m, 87.8 km/h, wind 1.14, gate 5, comp 0.76, style 52.5
  - 2026-11-22 Lillehammer R1: z 1.26, 133.0 m, 89.0 km/h, wind -0.37, gate 7, comp 0.97, style 54.0
  - 2026-11-22 Lillehammer R1: z 1.52, 137.0 m, 88.4 km/h, wind 0.58, gate 6, comp 0.25, style 55.5
  - 2026-11-22 Lillehammer R2: z 2.06, 133.5 m, 88.8 km/h, wind -0.02, gate 6, comp 1.53, style 55.5
  - 2026-11-27 Ruka R1: z 1.26, 135.0 m, 86.5 km/h, wind -0.16, gate 11, comp 0.72, style 54.0

- **HOERL Jan (7450)** (10 recent sessions):
  - 2026-03-07 Lahti R1: z 1.44, 123.5 m, 88.2 km/h, wind -0.31, gate 10, comp 1.02, style 53.5
  - 2026-03-07 Lahti R1: z 1.36, 125.0 m, 88.8 km/h, wind -0.66, gate 11, comp 0.94, style 54.5
  - 2026-03-07 Lahti R2: z 0.45, 124.5 m, 88.3 km/h, wind -0.32, gate 10, comp 0.90, style 54.0
  - 2026-11-20 Lillehammer R1: z 1.11, 130.0 m, 87.1 km/h, wind 1.78, gate 4, comp 0.65, style 55.5
  - 2026-11-21 Lillehammer R1: z 0.85, 129.5 m, 87.1 km/h, wind 1.79, gate 4, comp 1.26, style 54.5
  - 2026-11-21 Lillehammer R2: z 1.01, 136.5 m, 88.3 km/h, wind 1.21, gate 5, comp 0.81, style 53.5
  - 2026-11-22 Lillehammer R1: z 1.38, 133.5 m, 89.2 km/h, wind -0.40, gate 7, comp 0.99, style 55.0
  - 2026-11-22 Lillehammer R1: z 0.93, 131.0 m, 88.0 km/h, wind 0.46, gate 6, comp 0.20, style 52.0
  - 2026-11-22 Lillehammer R2: z 0.67, 129.0 m, 88.3 km/h, wind 0.26, gate 6, comp 1.78, style 54.0
  - 2026-11-27 Ruka R1: z 1.76, 140.0 m, 86.4 km/h, wind -0.09, gate 11, comp 0.66, style 55.5

- **SUNDAL Kristoffer Eriksen (8021)** (10 recent sessions):
  - 2026-03-27 Planica R1: z -1.07, 200.0 m, 103.3 km/h, wind 0.07, gate 12, comp 0.65, style 51.0
  - 2026-03-29 Planica R1: z -0.59, 216.0 m, 100.8 km/h, wind 1.74, gate 9, comp 2.28, style 56.5
  - 2026-03-29 Planica R2: z -0.41, 228.5 m, 101.0 km/h, wind 2.29, gate 10, comp 7.03, style 58.0
  - 2026-11-20 Lillehammer R1: z 1.42, 136.5 m, 87.3 km/h, wind 2.11, gate 4, comp 0.77, style 55.5
  - 2026-11-21 Lillehammer R1: z 1.05, 128.5 m, 87.4 km/h, wind 0.99, gate 4, comp 0.92, style 53.0
  - 2026-11-21 Lillehammer R2: z 0.84, 134.5 m, 88.1 km/h, wind 1.30, gate 5, comp 0.87, style 55.5
  - 2026-11-22 Lillehammer R1: z 1.41, 136.0 m, 89.5 km/h, wind -0.10, gate 7, comp 0.77, style 55.5
  - 2026-11-22 Lillehammer R1: z 1.12, 132.0 m, 88.6 km/h, wind 0.53, gate 6, comp 0.23, style 55.0
  - 2026-11-22 Lillehammer R2: z 2.27, 138.0 m, 88.7 km/h, wind 0.60, gate 6, comp 2.15, style 55.5
  - 2026-11-27 Ruka R1: z 1.33, 136.0 m, 86.5 km/h, wind -0.08, gate 11, comp 0.65, style 55.0

- **PASCHKE Pius (2171)** (10 recent sessions):
  - 2026-03-27 Planica R1: z -0.13, 211.0 m, 104.0 km/h, wind 0.20, gate 12, comp 0.78, style 54.0
  - 2026-03-27 Planica R2: z -0.67, 218.5 m, 104.8 km/h, wind 0.03, gate 13, comp 0.05, style 55.5
  - 2026-03-29 Planica R1: z -0.69, 219.0 m, 102.2 km/h, wind 1.36, gate 10, comp 1.31, style 55.0
  - 2026-03-29 Planica R2: z 0.50, 219.5 m, 100.9 km/h, wind 1.99, gate 8, comp 8.42, style 55.5
  - 2026-11-20 Lillehammer R1: z 0.89, 130.0 m, 87.0 km/h, wind 2.17, gate 4, comp 0.79, style 53.5
  - 2026-11-21 Lillehammer R1: z 0.56, 127.5 m, 87.8 km/h, wind 1.35, gate 5, comp 0.82, style 53.0
  - 2026-11-21 Lillehammer R2: z -0.69, 118.0 m, 87.8 km/h, wind 0.26, gate 5, comp 0.17, style 52.0
  - 2026-11-22 Lillehammer R1: z -0.47, 126.5 m, 90.1 km/h, wind 0.31, gate 9, comp 0.16, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.64, 126.5 m, 88.4 km/h, wind 0.42, gate 6, comp 0.19, style 53.0
  - 2026-11-27 Ruka R1: z 0.00, 123.5 m, 86.4 km/h, wind -0.48, gate 12, comp 0.73, style 51.0

- **ORTNER Maximilian (7763)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -1.01, 214.0 m, 104.7 km/h, wind -0.17, gate 13, comp 0.45, style 54.0
  - 2026-03-29 Planica R1: z 0.37, 225.0 m, 101.7 km/h, wind 1.49, gate 9, comp 2.04, style 56.5
  - 2026-03-29 Planica R2: z -0.43, 212.0 m, 102.4 km/h, wind 0.86, gate 10, comp 4.94, style 57.0
  - 2026-11-20 Lillehammer R1: z 0.64, 123.5 m, 87.5 km/h, wind 1.41, gate 4, comp 0.51, style 51.0
  - 2026-11-21 Lillehammer R1: z 1.43, 135.5 m, 88.5 km/h, wind 1.00, gate 5, comp 0.67, style 55.5
  - 2026-11-21 Lillehammer R2: z 0.04, 126.0 m, 88.3 km/h, wind 0.82, gate 5, comp 0.54, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.49, 121.0 m, 89.6 km/h, wind -0.88, gate 7, comp 1.36, style 53.0
  - 2026-11-22 Lillehammer R1: z 1.07, 129.0 m, 88.7 km/h, wind 0.15, gate 6, comp 0.07, style 55.5
  - 2026-11-22 Lillehammer R2: z -0.27, 127.0 m, 89.4 km/h, wind 0.16, gate 7, comp 1.02, style 54.0
  - 2026-11-27 Ruka R1: z 1.37, 135.0 m, 86.6 km/h, wind -0.28, gate 11, comp 0.84, style 54.0

- **LINDVIK Marius (6734)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 1.46, 225.5 m, 103.3 km/h, wind 0.04, gate 12, comp 1.16, style 56.0
  - 2026-03-29 Planica R1: z 2.08, 238.5 m, 100.0 km/h, wind 1.70, gate 8, comp 2.84, style 60.0
  - 2026-03-29 Planica R2: z 2.05, 231.0 m, 101.4 km/h, wind 0.85, gate 10, comp 4.92, style 58.5
  - 2026-11-20 Lillehammer R1: z 1.36, 137.5 m, 86.3 km/h, wind 1.99, gate 4, comp 0.72, style 51.0
  - 2026-11-21 Lillehammer R1: z 0.51, 126.0 m, 87.0 km/h, wind 1.72, gate 4, comp 1.23, style 52.0
  - 2026-11-21 Lillehammer R2: z 0.42, 130.0 m, 87.0 km/h, wind 1.12, gate 5, comp 0.74, style 55.5
  - 2026-11-22 Lillehammer R1: z 0.84, 133.0 m, 88.4 km/h, wind 0.37, gate 7, comp 0.88, style 55.0
  - 2026-11-22 Lillehammer R1: z 0.37, 123.0 m, 87.8 km/h, wind 0.34, gate 6, comp 0.15, style 52.5
  - 2026-11-22 Lillehammer R2: z 1.17, 130.5 m, 88.3 km/h, wind 0.13, gate 6, comp 1.64, style 54.5
  - 2026-11-27 Ruka R1: z 2.06, 142.5 m, 86.3 km/h, wind -0.19, gate 11, comp 0.75, style 55.0

- **AIGNER Clemens (5518)** (10 recent sessions):
  - 2026-02-27 Kulm R1: z -0.27, 188.5 m, 101.0 km/h, wind -0.52, gate 26, comp 0.46, style 51.0
  - 2026-02-28 Kulm R1: z -0.87, 184.0 m, 101.1 km/h, wind -0.37, gate 26, comp 0.39, style 48.0
  - 2026-03-01 Kulm R1: z -0.82, 180.5 m, 100.1 km/h, wind -0.05, gate 26, comp 0.04, style 49.5
  - 2026-11-20 Lillehammer R1: z -0.42, 104.5 m, 87.0 km/h, wind 0.68, gate 4, comp 0.25, style 49.0
  - 2026-11-21 Lillehammer R1: z -0.07, 117.0 m, 89.2 km/h, wind 0.21, gate 6, comp 0.09, style 51.5
  - 2026-11-21 Lillehammer R2: z -1.43, 116.0 m, 87.8 km/h, wind 0.95, gate 5, comp 0.63, style 51.5
  - 2026-11-22 Lillehammer R1: z 0.39, 130.0 m, 90.9 km/h, wind -0.49, gate 9, comp 0.37, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.84, 133.5 m, 88.8 km/h, wind 1.34, gate 6, comp 0.59, style 54.0
  - 2026-11-22 Lillehammer R2: z 0.71, 135.0 m, 89.4 km/h, wind 0.88, gate 7, comp 1.80, style 55.5
  - 2026-11-27 Ruka R1: z 0.95, 136.0 m, 87.3 km/h, wind -0.12, gate 12, comp 0.40, style 52.5

- **PREVC Domen (7091)** (10 recent sessions):
  - 2026-03-27 Planica R1: z 2.49, 232.5 m, 104.3 km/h, wind -0.49, gate 12, comp 1.28, style 55.0
  - 2026-03-27 Planica R2: z 4.20, 230.5 m, 103.3 km/h, wind -0.33, gate 11, comp 3.04, style 56.0
  - 2026-03-29 Planica R1: z 1.40, 240.5 m, 102.9 km/h, wind 0.58, gate 11, comp 1.18, style 58.5
  - 2026-03-29 Planica R2: z 2.52, 229.5 m, 102.0 km/h, wind 0.37, gate 10, comp 4.22, style 58.0
  - 2026-11-20 Lillehammer R1: z 1.19, 126.0 m, 87.4 km/h, wind 0.66, gate 4, comp 0.24, style 54.0
  - 2026-11-21 Lillehammer R1: z -2.16, 95.0 m, 87.4 km/h, wind 1.19, gate 4, comp 1.01, style 40.0
  - 2026-11-22 Lillehammer R1: z 0.82, 138.0 m, 90.5 km/h, wind 0.02, gate 9, comp 0.01, style 55.5
  - 2026-11-22 Lillehammer R1: z 1.44, 141.5 m, 88.1 km/h, wind 1.63, gate 6, comp 0.71, style 56.0
  - 2026-11-22 Lillehammer R2: z 1.49, 133.5 m, 89.2 km/h, wind -0.11, gate 7, comp 1.02, style 55.0
  - 2026-11-27 Ruka R1: z -0.56, 120.0 m, 86.6 km/h, wind -0.30, gate 12, comp 0.57, style 50.0

- **NIKAIDO Ren (7305)** (10 recent sessions):
  - 2026-03-27 Planica R1: z 1.77, 232.0 m, 104.0 km/h, wind 0.13, gate 12, comp 0.71, style 57.0
  - 2026-03-27 Planica R2: z 3.12, 233.0 m, 104.1 km/h, wind -0.08, gate 12, comp 1.29, style 58.5
  - 2026-03-29 Planica R1: z -0.61, 216.0 m, 102.9 km/h, wind 0.53, gate 11, comp 1.12, style 57.0
  - 2026-03-29 Planica R2: z 0.81, 227.0 m, 101.4 km/h, wind 1.30, gate 10, comp 5.58, style 57.5
  - 2026-11-20 Lillehammer R1: z 1.20, 130.5 m, 87.3 km/h, wind 1.56, gate 4, comp 0.57, style 55.0
  - 2026-11-21 Lillehammer R1: z -0.64, 111.5 m, 87.5 km/h, wind 1.55, gate 4, comp 1.16, style 49.5
  - 2026-11-22 Lillehammer R1: z 0.94, 133.0 m, 91.0 km/h, wind -0.82, gate 9, comp 0.62, style 54.5
  - 2026-11-22 Lillehammer R1: z 1.21, 138.5 m, 88.4 km/h, wind 1.55, gate 6, comp 0.67, style 55.5
  - 2026-11-22 Lillehammer R2: z -1.43, 124.0 m, 88.9 km/h, wind 0.52, gate 6, comp 2.06, style 46.5
  - 2026-11-27 Ruka R1: z 0.50, 129.0 m, 86.7 km/h, wind -0.36, gate -, comp 0.62, style 52.5

- **TSCHOFENIG Daniel (7395)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 3.50, 233.5 m, 103.9 km/h, wind -0.20, gate 12, comp 1.60, style 58.5
  - 2026-03-29 Planica R1: z 0.22, 224.5 m, 102.5 km/h, wind 0.48, gate 11, comp 1.08, style 58.5
  - 2026-03-29 Planica R2: z 2.74, 238.0 m, 101.9 km/h, wind 1.06, gate 10, comp 5.23, style 60.0
  - 2026-11-20 Lillehammer R1: z 0.89, 128.5 m, 87.0 km/h, wind 2.01, gate 4, comp 0.73, style 54.5
  - 2026-11-21 Lillehammer R1: z 0.94, 132.5 m, 88.2 km/h, wind 1.62, gate 5, comp 0.93, style 55.5
  - 2026-11-21 Lillehammer R2: z 1.14, 137.5 m, 88.6 km/h, wind 1.40, gate 5, comp 0.93, style 55.5
  - 2026-11-22 Lillehammer R1: z 0.92, 126.0 m, 89.6 km/h, wind -0.77, gate 7, comp 1.27, style 54.0
  - 2026-11-22 Lillehammer R1: z 1.09, 132.0 m, 88.6 km/h, wind 0.64, gate 6, comp 0.28, style 55.5
  - 2026-11-22 Lillehammer R2: z 0.00, 127.0 m, 88.9 km/h, wind 0.52, gate 6, comp 2.06, style 54.0
  - 2026-11-27 Ruka R1: z 1.62, 139.5 m, 86.6 km/h, wind 0.04, gate 11, comp 0.60, style 56.0

- **LOHER Henry (220341)** (7 recent sessions):
  - 2026-11-20 Lillehammer R1: z 0.55, 126.0 m, 87.5 km/h, wind 1.88, gate 4, comp 0.68, style 48.5
  - 2026-11-21 Lillehammer R1: z 0.31, 126.5 m, 88.4 km/h, wind 0.98, gate 6, comp 0.41, style 51.0
  - 2026-11-21 Lillehammer R2: z -2.08, 112.0 m, 87.8 km/h, wind 0.91, gate 5, comp 0.60, style 48.5
  - 2026-11-22 Lillehammer R1: z -0.22, 132.0 m, 90.8 km/h, wind 0.06, gate 9, comp 0.03, style 46.5
  - 2026-11-22 Lillehammer R1: z -0.59, 120.0 m, 88.0 km/h, wind 1.70, gate 6, comp 0.74, style 49.5
  - 2026-11-22 Lillehammer R2: z -0.28, 133.0 m, 90.3 km/h, wind 0.04, gate 8, comp 0.04, style 49.5
  - 2026-11-27 Ruka R1: z 0.61, 136.5 m, 87.5 km/h, wind -0.01, gate 13, comp 0.01, style 52.5

- **HAUSWIRTH Sandro (6999)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 0.00, 223.0 m, 104.7 km/h, wind -0.06, gate 13, comp 0.16, style 54.0
  - 2026-03-29 Planica R1: z -0.64, 216.0 m, 102.2 km/h, wind 0.89, gate 10, comp 0.85, style 52.5
  - 2026-03-29 Planica R2: z 0.08, 209.5 m, 101.3 km/h, wind 1.42, gate 8, comp 7.58, style 55.0
  - 2026-11-20 Lillehammer R1: z 0.78, 125.0 m, 87.4 km/h, wind 1.32, gate 4, comp 0.48, style 51.0
  - 2026-11-21 Lillehammer R1: z 0.00, 121.0 m, 88.3 km/h, wind 1.25, gate 5, comp 0.78, style 50.5
  - 2026-11-21 Lillehammer R2: z 1.00, 138.5 m, 88.4 km/h, wind 1.33, gate 5, comp 0.89, style 51.0
  - 2026-11-22 Lillehammer R1: z 0.68, 136.5 m, 90.2 km/h, wind 0.31, gate 8, comp 0.46, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.56, 125.0 m, 89.0 km/h, wind 0.29, gate 6, comp 0.13, style 52.5
  - 2026-11-22 Lillehammer R2: z 1.06, 131.5 m, 89.6 km/h, wind -0.09, gate 7, comp 0.98, style 55.0
  - 2026-11-27 Ruka R1: z 1.96, 145.0 m, 87.4 km/h, wind -0.11, gate 12, comp 0.39, style 55.5

- **FOUBERT Valentin (7856)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -0.48, 206.0 m, 103.1 km/h, wind -0.38, gate 12, comp 2.07, style 54.5
  - 2026-03-29 Planica R1: z 0.88, 239.0 m, 101.4 km/h, wind 1.64, gate 10, comp 1.58, style 58.5
  - 2026-03-29 Planica R2: z 0.42, 218.5 m, 101.2 km/h, wind 0.82, gate 10, comp 4.88, style 57.0
  - 2026-11-20 Lillehammer R1: z 0.60, 124.5 m, 87.0 km/h, wind 1.97, gate 4, comp 0.72, style 53.5
  - 2026-11-21 Lillehammer R1: z 1.08, 138.0 m, 88.7 km/h, wind 1.43, gate 6, comp 0.60, style 53.0
  - 2026-11-21 Lillehammer R2: z -0.47, 123.0 m, 88.1 km/h, wind 0.79, gate 5, comp 0.52, style 51.5
  - 2026-11-22 Lillehammer R1: z 0.07, 124.0 m, 89.2 km/h, wind 0.01, gate 7, comp 0.69, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.45, 123.0 m, 88.6 km/h, wind 0.16, gate 6, comp 0.07, style 52.5
  - 2026-11-22 Lillehammer R2: z -0.06, 132.5 m, 90.1 km/h, wind 0.25, gate 8, comp 0.28, style 54.5
  - 2026-11-27 Ruka R1: z 0.02, 123.0 m, 86.7 km/h, wind -0.41, gate 12, comp 0.67, style 53.5

- **KOBAYASHI Ryoyu (6288)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -1.11, 210.5 m, 104.3 km/h, wind -0.33, gate 13, comp 0.86, style 54.0
  - 2026-03-29 Planica R1: z -0.56, 219.0 m, 102.6 km/h, wind 0.73, gate 11, comp 1.32, style 57.0
  - 2026-03-29 Planica R2: z -1.87, 201.5 m, 101.5 km/h, wind 0.87, gate 10, comp 4.95, style 55.5
  - 2026-11-20 Lillehammer R1: z 1.18, 129.5 m, 87.5 km/h, wind 1.42, gate 4, comp 0.52, style 55.0
  - 2026-11-21 Lillehammer R1: z 1.24, 135.0 m, 87.2 km/h, wind 1.91, gate 4, comp 1.31, style 55.0
  - 2026-11-21 Lillehammer R2: z 0.26, 126.5 m, 88.3 km/h, wind 0.63, gate 5, comp 0.42, style 54.5
  - 2026-11-22 Lillehammer R1: z 0.67, 124.0 m, 89.4 km/h, wind -0.69, gate 7, comp 1.21, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.29, 120.5 m, 88.7 km/h, wind 0.24, gate 6, comp 0.11, style 54.0
  - 2026-11-22 Lillehammer R2: z -0.12, 124.5 m, 89.6 km/h, wind -0.28, gate 7, comp 1.30, style 54.0
  - 2026-11-27 Ruka R1: z 0.87, 132.5 m, 86.5 km/h, wind 0.00, gate 11, comp 0.57, style 54.0

- **DESCHWANDEN Gregor (5435)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -0.59, 221.0 m, 105.1 km/h, wind 0.08, gate 13, comp 0.14, style 54.0
  - 2026-03-29 Planica R1: z 0.67, 226.0 m, 102.2 km/h, wind 1.30, gate 9, comp 1.86, style 57.0
  - 2026-03-29 Planica R2: z -1.05, 207.5 m, 102.6 km/h, wind 0.77, gate 10, comp 4.81, style 55.0
  - 2026-11-20 Lillehammer R1: z 1.11, 132.0 m, 87.7 km/h, wind 1.79, gate 4, comp 0.65, style 52.0
  - 2026-11-21 Lillehammer R1: z 0.41, 124.5 m, 88.3 km/h, wind 1.01, gate 5, comp 0.68, style 51.5
  - 2026-11-21 Lillehammer R2: z -0.11, 127.5 m, 88.3 km/h, wind 1.16, gate 5, comp 0.77, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.22, 131.0 m, 90.2 km/h, wind 0.37, gate 8, comp 0.49, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.82, 126.5 m, 88.9 km/h, wind 0.11, gate 6, comp 0.05, style 54.0
  - 2026-11-22 Lillehammer R2: z 0.20, 135.5 m, 90.3 km/h, wind 0.52, gate 8, comp 0.56, style 54.0
  - 2026-11-27 Ruka R1: z 0.83, 131.5 m, 87.4 km/h, wind -0.34, gate 12, comp 0.60, style 54.5

- **LANISEK Anze (6437)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 1.77, 235.0 m, 104.3 km/h, wind 0.20, gate 13, comp 0.35, style 58.5
  - 2026-03-29 Planica R1: z 0.00, 221.0 m, 103.0 km/h, wind 0.31, gate 11, comp 0.91, style 57.0
  - 2026-03-29 Planica R2: z 0.27, 224.5 m, 101.8 km/h, wind 1.39, gate 10, comp 5.71, style 56.5
  - 2026-11-20 Lillehammer R1: z -0.34, 110.5 m, 87.0 km/h, wind 1.51, gate 4, comp 0.55, style 48.5
  - 2026-11-21 Lillehammer R1: z 0.07, 118.0 m, 88.7 km/h, wind -0.01, gate 6, comp 0.00, style 51.0
  - 2026-11-21 Lillehammer R2: z 0.42, 130.5 m, 87.5 km/h, wind 1.01, gate 5, comp 0.67, style 53.5
  - 2026-11-22 Lillehammer R1: z 0.87, 138.0 m, 89.5 km/h, wind 0.50, gate 8, comp 0.56, style 55.5
  - 2026-11-22 Lillehammer R1: z 1.11, 129.5 m, 88.4 km/h, wind 0.04, gate 6, comp 0.02, style 54.5
  - 2026-11-22 Lillehammer R2: z 1.59, 136.5 m, 88.8 km/h, wind 0.84, gate 6, comp 2.41, style 54.5
  - 2026-11-27 Ruka R1: z 1.13, 135.0 m, 86.7 km/h, wind -0.03, gate 11, comp 0.60, style 54.0

- **NAKAMURA Naoki (6392)** (10 recent sessions):
  - 2026-03-27 Planica R1: z 1.52, 226.0 m, 103.5 km/h, wind -0.07, gate 12, comp 0.68, style 57.0
  - 2026-03-27 Planica R2: z 0.20, 219.5 m, 103.4 km/h, wind 0.23, gate 12, comp 1.48, style 55.5
  - 2026-03-29 Planica R1: z 0.70, 222.0 m, 100.3 km/h, wind 1.42, gate 8, comp 2.56, style 55.0
  - 2026-03-29 Planica R2: z 0.36, 221.5 m, 101.3 km/h, wind 0.52, gate 10, comp 4.44, style 48.5
  - 2026-11-21 Lillehammer R1: z 0.65, 128.5 m, 89.3 km/h, wind 0.32, gate 7, comp 0.39, style 55.0
  - 2026-11-21 Lillehammer R2: z 0.55, 133.5 m, 87.5 km/h, wind 1.40, gate 5, comp 0.93, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.52, 130.5 m, 89.0 km/h, wind 0.60, gate 7, comp 0.99, style 55.5
  - 2026-11-22 Lillehammer R1: z -0.15, 116.0 m, 88.5 km/h, wind 0.12, gate 6, comp 0.05, style 51.0
  - 2026-11-22 Lillehammer R2: z -0.21, 127.5 m, 89.3 km/h, wind 0.05, gate 7, comp 0.90, style 52.5
  - 2026-11-27 Ruka R1: z 0.14, 128.5 m, 86.9 km/h, wind 0.03, gate 12, comp 0.31, style 53.5

- **WASEK Pawel (6987)** (10 recent sessions):
  - 2026-03-01 Kulm R1: z -2.00, 181.5 m, 99.5 km/h, wind 0.50, gate 25, comp 0.37, style 49.5
  - 2026-03-07 Lahti R1: z 0.57, 120.0 m, 88.9 km/h, wind -0.31, gate 11, comp 0.68, style 52.5
  - 2026-03-07 Lahti R1: z -1.40, 114.0 m, 88.5 km/h, wind -0.28, gate 11, comp 0.40, style 51.0
  - 2026-03-13 Oslo R1: z -1.25, 113.0 m, 87.0 km/h, wind 1.02, gate 11, comp 0.85, style 49.5
  - 2026-03-15 Oslo R1: z -0.49, 118.5 m, 87.8 km/h, wind 0.29, gate 12, comp 0.23, style 51.0
  - 2026-03-20 Vikersund R1: z -0.23, 194.0 m, 100.7 km/h, wind 0.12, gate 16, comp 0.10, style 50.0
  - 2026-03-21 Vikersund R1: z -0.89, 196.5 m, 99.6 km/h, wind 0.62, gate 13, comp 0.41, style 51.0
  - 2026-11-20 Lillehammer R1: z -0.69, 108.0 m, 87.3 km/h, wind 2.12, gate 4, comp 0.77, style 49.5
  - 2026-11-22 Lillehammer R1: z -0.94, 113.0 m, 88.5 km/h, wind 1.19, gate 6, comp 0.52, style 49.0
  - 2026-11-27 Ruka R1: z 0.44, 133.0 m, 87.9 km/h, wind -0.19, gate 13, comp 0.18, style 52.5

- **AALTO Antti (6996)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 0.64, 235.5 m, 105.0 km/h, wind 0.34, gate 13, comp 0.59, style 50.5
  - 2026-03-29 Planica R1: z -0.09, 229.5 m, 102.0 km/h, wind 1.76, gate 10, comp 1.69, style 57.0
  - 2026-03-29 Planica R2: z 0.38, 222.0 m, 101.8 km/h, wind 1.14, gate 10, comp 5.35, style 57.0
  - 2026-11-20 Lillehammer R1: z 0.43, 122.5 m, 87.1 km/h, wind 1.88, gate 4, comp 0.68, style 51.5
  - 2026-11-21 Lillehammer R1: z -0.00, 125.0 m, 89.4 km/h, wind 1.09, gate 7, comp 0.71, style 53.5
  - 2026-11-21 Lillehammer R2: z -0.16, 127.5 m, 88.3 km/h, wind 1.38, gate 5, comp 0.92, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.49, 136.0 m, 90.6 km/h, wind 0.29, gate 9, comp 0.15, style 55.5
  - 2026-11-22 Lillehammer R1: z 0.11, 123.5 m, 88.0 km/h, wind 0.98, gate 6, comp 0.43, style 52.0
  - 2026-11-22 Lillehammer R2: z -0.31, 129.0 m, 89.3 km/h, wind 0.57, gate 7, comp 1.46, style 54.0
  - 2026-11-27 Ruka R1: z 0.31, 130.0 m, 87.2 km/h, wind 0.05, gate 12, comp 0.32, style 54.0

- **IMHOF Remo (7657)** (10 recent sessions):
  - 2026-01-31 Willingen R1: z -0.92, 114.5 m, 88.3 km/h, wind 1.16, gate 10, comp 0.64, style 49.5
  - 2026-02-01 Willingen R1: z -1.33, 114.0 m, 87.6 km/h, wind 1.85, gate 8, comp 0.96, style 46.5
  - 2026-03-26 Planica R1: z -1.29, 158.0 m, 105.4 km/h, wind -1.60, gate 15, comp 1.05, style 43.5
  - 2026-11-20 Lillehammer R1: z 0.43, 122.0 m, 86.9 km/h, wind 1.82, gate 4, comp 0.66, style 52.0
  - 2026-11-21 Lillehammer R1: z 0.93, 133.0 m, 89.1 km/h, wind 0.53, gate 7, comp 0.48, style 55.5
  - 2026-11-21 Lillehammer R2: z 0.12, 130.0 m, 88.0 km/h, wind 1.32, gate 5, comp 0.88, style 53.0
  - 2026-11-22 Lillehammer R1: z 0.34, 127.5 m, 89.2 km/h, wind 0.21, gate 7, comp 0.80, style 53.5
  - 2026-11-22 Lillehammer R1: z 0.77, 128.0 m, 88.6 km/h, wind 0.50, gate 6, comp 0.22, style 54.0
  - 2026-11-22 Lillehammer R2: z -0.21, 131.0 m, 89.0 km/h, wind 0.74, gate 7, comp 1.65, style 53.0
  - 2026-11-27 Ruka R1: z 0.16, 127.0 m, 87.1 km/h, wind -0.14, gate 12, comp 0.42, style 53.5

- **COLBY Jason (219795)** (10 recent sessions):
  - 2026-02-27 Kulm R1: z -0.59, 188.5 m, 101.0 km/h, wind -0.15, gate 26, comp 0.13, style 51.0
  - 2026-02-28 Kulm R1: z -1.46, 170.5 m, 100.9 km/h, wind -0.60, gate 26, comp 0.63, style 47.0
  - 2026-03-01 Kulm R1: z -1.47, 175.0 m, 100.0 km/h, wind 0.62, gate 26, comp 0.32, style 48.0
  - 2026-03-07 Lahti R1: z -1.07, 112.5 m, 88.3 km/h, wind 0.20, gate 11, comp 0.49, style 50.0
  - 2026-11-20 Lillehammer R1: z -0.39, 110.5 m, 86.9 km/h, wind 1.74, gate 4, comp 0.63, style 49.5
  - 2026-11-21 Lillehammer R1: z -0.90, 110.0 m, 88.6 km/h, wind 0.38, gate 6, comp 0.16, style 46.5
  - 2026-11-22 Lillehammer R1: z -0.05, 128.5 m, 90.7 km/h, wind -0.23, gate 9, comp 0.17, style 52.0
  - 2026-11-22 Lillehammer R1: z 0.31, 125.5 m, 88.2 km/h, wind 0.84, gate 6, comp 0.37, style 51.5
  - 2026-11-22 Lillehammer R2: z -0.52, 132.0 m, 89.6 km/h, wind 0.38, gate 8, comp 0.42, style 52.5
  - 2026-11-27 Ruka R1: z -0.47, 126.0 m, 87.0 km/h, wind 0.00, gate 13, comp 0.00, style 51.5

- **VASSILYEV Danil (7888)** (10 recent sessions):
  - 2026-01-10 Zakopane R1: z -0.88, 121.5 m, 89.1 km/h, wind 1.03, gate 13, comp 0.95, style 49.0
  - 2026-01-11 Zakopane R1: z 0.34, 129.5 m, 90.0 km/h, wind 1.02, gate 14, comp 1.08, style 51.0
  - 2026-01-11 Zakopane R2: z -0.58, 126.5 m, 89.6 km/h, wind 1.50, gate 14, comp 1.16, style 51.0
  - 2026-11-20 Lillehammer R1: z 0.78, 126.5 m, 86.7 km/h, wind 1.65, gate 4, comp 0.60, style 51.5
  - 2026-11-21 Lillehammer R1: z 0.17, 119.0 m, 87.5 km/h, wind 0.54, gate 5, comp 0.48, style 51.0
  - 2026-11-21 Lillehammer R2: z -0.14, 127.5 m, 87.3 km/h, wind 1.21, gate 5, comp 0.81, style 52.5
  - 2026-11-22 Lillehammer R1: z -0.05, 126.5 m, 89.9 km/h, wind -0.44, gate 9, comp 0.33, style 52.5
  - 2026-11-22 Lillehammer R1: z 1.08, 135.0 m, 88.1 km/h, wind 1.07, gate 6, comp 0.47, style 54.0
  - 2026-11-22 Lillehammer R2: z -1.98, 125.5 m, 89.0 km/h, wind 0.38, gate 8, comp 0.42, style 51.0
  - 2026-11-27 Ruka R1: z 0.57, 126.0 m, 86.5 km/h, wind -0.74, gate 12, comp 0.98, style 52.5

- **WELLINGER Andreas (6696)** (10 recent sessions):
  - 2026-03-21 Vikersund R2: z 0.91, 219.0 m, 102.1 km/h, wind -0.55, gate 15, comp 1.56, style 56.0
  - 2026-03-26 Planica R1: z -0.03, 184.0 m, 106.1 km/h, wind -1.41, gate 14, comp 1.19, style 49.0
  - 2026-03-27 Planica R1: z 1.02, 218.5 m, 104.9 km/h, wind -0.20, gate 12, comp 0.87, style 55.5
  - 2026-03-27 Planica R2: z 0.05, 215.5 m, 104.8 km/h, wind -0.01, gate 12, comp 1.11, style 55.5
  - 2026-03-29 Planica R1: z 0.50, 238.5 m, 103.0 km/h, wind 2.10, gate 10, comp 2.02, style 60.0
  - 2026-03-29 Planica R2: z -0.08, 217.0 m, 103.1 km/h, wind 1.00, gate 10, comp 5.14, style 56.5
  - 2026-11-20 Lillehammer R1: z -0.57, 108.0 m, 87.9 km/h, wind 1.72, gate 4, comp 0.62, style 49.0
  - 2026-11-22 Lillehammer R1: z -0.82, 115.5 m, 91.3 km/h, wind -0.80, gate 9, comp 0.61, style 52.0
  - 2026-11-22 Lillehammer R1: z -0.61, 119.5 m, 89.0 km/h, wind 1.96, gate 6, comp 0.86, style 52.5
  - 2026-11-27 Ruka R1: z 0.20, 130.5 m, 88.0 km/h, wind -0.13, gate 13, comp 0.12, style 53.5

- **KRAFT Stefan (5497)** (10 recent sessions):
  - 2026-03-27 Planica R1: z 0.75, 225.0 m, 104.1 km/h, wind 0.64, gate 12, comp 1.19, style 57.0
  - 2026-03-27 Planica R2: z -0.70, 219.0 m, 104.6 km/h, wind 0.08, gate 13, comp 0.14, style 55.5
  - 2026-03-29 Planica R1: z 1.08, 223.5 m, 100.8 km/h, wind 1.39, gate 8, comp 2.54, style 58.5
  - 2026-03-29 Planica R2: z -0.17, 221.0 m, 102.1 km/h, wind 1.43, gate 10, comp 5.77, style 57.0
  - 2026-11-20 Lillehammer R1: z 0.83, 124.5 m, 87.4 km/h, wind 1.38, gate 4, comp 0.50, style 54.0
  - 2026-11-21 Lillehammer R1: z 0.84, 129.5 m, 88.5 km/h, wind 1.30, gate 5, comp 0.80, style 55.5
  - 2026-11-21 Lillehammer R2: z -6.08, 80.0 m, 88.1 km/h, wind 0.30, gate 5, comp 0.20, style 40.5
  - 2026-11-22 Lillehammer R1: z -0.70, 118.5 m, 90.8 km/h, wind -0.56, gate 9, comp 0.42, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.52, 130.5 m, 88.6 km/h, wind 1.52, gate 6, comp 0.66, style 54.0
  - 2026-11-27 Ruka R1: z 0.80, 135.5 m, 87.5 km/h, wind -0.23, gate 13, comp 0.21, style 54.0

- **FORFANG Johann Andre (6100)** (10 recent sessions):
  - 2026-03-21 Vikersund R1: z 1.49, 239.0 m, 100.0 km/h, wind 0.43, gate 14, comp 0.62, style 56.0
  - 2026-03-21 Vikersund R2: z 1.42, 224.0 m, 99.7 km/h, wind -0.03, gate 13, comp 1.76, style 55.5
  - 2026-03-26 Planica R1: z 1.01, 223.5 m, 104.9 km/h, wind -1.11, gate 15, comp 0.73, style 51.5
  - 2026-03-27 Planica R1: z 1.20, 215.5 m, 103.0 km/h, wind -0.49, gate 12, comp 1.28, style 55.5
  - 2026-03-27 Planica R2: z 2.85, 227.5 m, 103.1 km/h, wind -0.33, gate 12, comp 1.94, style 57.5
  - 2026-03-29 Planica R1: z 1.64, 232.5 m, 100.0 km/h, wind 1.45, gate 8, comp 2.60, style 57.0
  - 2026-03-29 Planica R2: z 0.88, 219.5 m, 100.9 km/h, wind 0.59, gate 10, comp 4.54, style 57.0
  - 2026-11-20 Lillehammer R1: z -0.40, 106.0 m, 86.9 km/h, wind 0.99, gate 4, comp 0.36, style 50.0
  - 2026-11-21 Lillehammer R1: z -1.40, 101.0 m, 88.7 km/h, wind 0.24, gate 6, comp 0.10, style 49.5
  - 2026-11-27 Ruka R1: z -0.02, 128.0 m, 86.8 km/h, wind -0.21, gate 13, comp 0.20, style 52.5

- **ZAJC Timi (7147)** (10 recent sessions):
  - 2026-03-27 Planica R2: z 0.00, 222.5 m, 103.8 km/h, wind -0.02, gate 13, comp 0.05, style 55.5
  - 2026-03-29 Planica R1: z 0.03, 226.5 m, 101.5 km/h, wind 1.48, gate 10, comp 1.42, style 58.5
  - 2026-03-29 Planica R2: z -1.81, 202.5 m, 101.0 km/h, wind 0.98, gate 10, comp 5.11, style 56.5
  - 2026-11-20 Lillehammer R1: z 0.66, 125.5 m, 87.3 km/h, wind 1.84, gate 4, comp 0.67, style 52.0
  - 2026-11-21 Lillehammer R1: z 0.05, 118.0 m, 88.2 km/h, wind 0.65, gate 5, comp 0.52, style 51.0
  - 2026-11-21 Lillehammer R2: z -3.69, 100.0 m, 87.1 km/h, wind 0.49, gate 5, comp 0.33, style 42.0
  - 2026-11-22 Lillehammer R1: z 0.51, 131.0 m, 90.5 km/h, wind -0.64, gate 9, comp 0.49, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.16, 121.0 m, 88.2 km/h, wind 0.42, gate 6, comp 0.19, style 52.0
  - 2026-11-22 Lillehammer R2: z 0.19, 130.0 m, 89.1 km/h, wind 0.29, gate 7, comp 1.16, style 54.0
  - 2026-11-27 Ruka R1: z 0.37, 128.0 m, 86.4 km/h, wind -0.24, gate 12, comp 0.51, style 54.0

- **ZOGRAFSKI Vladimir (5168)** (10 recent sessions):
  - 2026-03-26 Planica R1: z -0.65, 195.0 m, 105.4 km/h, wind -0.66, gate 16, comp 0.71, style 49.5
  - 2026-03-29 Planica R1: z -1.11, 206.0 m, 100.7 km/h, wind 1.21, gate 9, comp 1.77, style 53.0
  - 2026-03-29 Planica R2: z -1.76, 215.0 m, 101.4 km/h, wind 1.85, gate 10, comp 6.38, style 54.5
  - 2026-11-20 Lillehammer R1: z 0.01, 116.0 m, 86.5 km/h, wind 1.74, gate 4, comp 0.63, style 50.5
  - 2026-11-21 Lillehammer R1: z -0.09, 122.5 m, 88.4 km/h, wind 0.69, gate 7, comp 0.54, style 52.0
  - 2026-11-21 Lillehammer R2: z -3.08, 112.0 m, 87.4 km/h, wind 1.76, gate 5, comp 1.17, style 42.0
  - 2026-11-22 Lillehammer R1: z -0.09, 130.5 m, 89.8 km/h, wind 0.30, gate 9, comp 0.15, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.00, 124.5 m, 87.5 km/h, wind 1.47, gate 6, comp 0.64, style 52.5
  - 2026-11-22 Lillehammer R2: z -2.07, 122.0 m, 89.0 km/h, wind 0.03, gate 8, comp 0.03, style 53.0
  - 2026-11-27 Ruka R1: z 0.41, 133.5 m, 86.9 km/h, wind -0.10, gate 13, comp 0.10, style 52.5

- **KOT Maciej (5298)** (10 recent sessions):
  - 2026-03-14 Oslo R1: z 0.22, 124.5 m, 88.1 km/h, wind 0.53, gate 12, comp 0.50, style 52.5
  - 2026-03-14 Oslo R2: z -0.57, 117.5 m, 88.1 km/h, wind 0.23, gate 12, comp 0.17, style 49.5
  - 2026-03-15 Oslo R1: z -0.57, 120.0 m, 88.0 km/h, wind 0.36, gate 12, comp 0.28, style 48.0
  - 2026-03-20 Vikersund R1: z -0.10, 196.5 m, 101.1 km/h, wind 0.13, gate 16, comp 0.11, style 49.5
  - 2026-03-21 Vikersund R1: z -0.94, 193.5 m, 99.6 km/h, wind 0.34, gate 13, comp 0.23, style 49.5
  - 2026-11-20 Lillehammer R1: z -0.15, 108.5 m, 87.3 km/h, wind 0.68, gate 4, comp 0.25, style 49.0
  - 2026-11-21 Lillehammer R1: z -0.25, 117.5 m, 89.3 km/h, wind 0.07, gate 7, comp 0.29, style 51.0
  - 2026-11-22 Lillehammer R1: z -0.83, 115.0 m, 90.7 km/h, wind -0.94, gate 9, comp 0.72, style 50.5
  - 2026-11-22 Lillehammer R1: z -0.52, 119.5 m, 88.5 km/h, wind 1.60, gate 6, comp 0.70, style 51.0
  - 2026-11-27 Ruka R1: z -0.43, 123.5 m, 87.5 km/h, wind -0.32, gate 13, comp 0.30, style 51.0

- **NAKAMURA Yuto (8533)** (3 recent sessions):
  - 2026-11-20 Lillehammer R1: z -1.21, 100.5 m, 87.0 km/h, wind 1.71, gate 4, comp 0.62, style 45.0
  - 2026-11-22 Lillehammer R1: z -2.79, 84.0 m, 88.0 km/h, wind -0.13, gate 6, comp 0.08, style 45.5
  - 2026-11-27 Ruka R1: z -1.60, 114.0 m, 86.9 km/h, wind -0.23, gate 13, comp 0.21, style 48.0

- **OBLAK Rok (7537)** (10 recent sessions):
  - 2026-03-27 Planica R1: z -0.65, 217.0 m, 104.6 km/h, wind 0.52, gate 13, comp 0.49, style 52.5
  - 2026-03-29 Planica R1: z -1.95, 200.0 m, 102.2 km/h, wind 0.92, gate 10, comp 0.88, style 52.5
  - 2026-03-29 Planica R2: z -4.94, 185.5 m, 101.7 km/h, wind 1.43, gate 10, comp 5.77, style 52.5
  - 2026-11-20 Lillehammer R1: z 0.40, 124.5 m, 87.6 km/h, wind 2.25, gate 4, comp 0.82, style 51.0
  - 2026-11-21 Lillehammer R1: z 0.41, 127.0 m, 89.4 km/h, wind 0.33, gate 7, comp 0.40, style 52.0
  - 2026-11-21 Lillehammer R2: z -0.65, 127.0 m, 88.5 km/h, wind 1.43, gate 5, comp 0.95, style 48.0
  - 2026-11-22 Lillehammer R1: z -0.22, 127.0 m, 90.9 km/h, wind -0.16, gate 9, comp 0.12, style 52.5
  - 2026-11-22 Lillehammer R1: z 0.27, 124.5 m, 88.5 km/h, wind 0.86, gate 6, comp 0.37, style 52.5
  - 2026-11-22 Lillehammer R2: z -1.81, 126.0 m, 90.1 km/h, wind 0.22, gate 8, comp 0.24, style 50.0
  - 2026-11-27 Ruka R1: z -1.05, 120.0 m, 87.5 km/h, wind -0.11, gate 13, comp 0.10, style 49.5

- **PEIER Killian (6235)** (10 recent sessions):
  - 2026-01-31 Willingen R1: z -0.28, 131.0 m, 87.9 km/h, wind 2.45, gate 8, comp 1.34, style 53.0
  - 2026-01-31 Willingen R1: z -0.97, 113.0 m, 88.2 km/h, wind 0.56, gate 10, comp 0.31, style 44.0
  - 2026-02-01 Willingen R1: z -0.52, 117.5 m, 88.0 km/h, wind 1.13, gate 8, comp 0.59, style 50.0
  - 2026-02-01 Willingen R1: z -0.89, 123.0 m, 88.9 km/h, wind 1.72, gate 11, comp 0.95, style 51.5
  - 2026-03-07 Lahti R1: z -1.42, 110.0 m, 89.8 km/h, wind -0.23, gate 12, comp 0.25, style 49.0
  - 2026-11-20 Lillehammer R1: z 0.38, 123.0 m, 87.8 km/h, wind 2.20, gate 4, comp 0.80, style 52.5
  - 2026-11-21 Lillehammer R1: z -1.07, 111.0 m, 89.4 km/h, wind 0.69, gate 7, comp 0.54, style 49.5
  - 2026-11-22 Lillehammer R1: z -0.40, 125.0 m, 90.7 km/h, wind -0.06, gate 9, comp 0.05, style 54.0
  - 2026-11-22 Lillehammer R1: z -0.40, 120.0 m, 88.2 km/h, wind 1.57, gate 6, comp 0.68, style 52.5
  - 2026-11-27 Ruka R1: z 0.03, 129.0 m, 87.6 km/h, wind -0.08, gate 13, comp 0.07, style 54.0

- **RAIMUND Philipp (7349)** (10 recent sessions):
  - 2026-03-27 Planica R2: z -2.07, 210.5 m, 105.4 km/h, wind 0.06, gate 13, comp 0.11, style 54.0
  - 2026-03-29 Planica R1: z -1.76, 196.0 m, 101.5 km/h, wind 1.56, gate 8, comp 2.70, style 51.5
  - 2026-03-29 Planica R2: z -2.46, 198.0 m, 102.8 km/h, wind 0.84, gate 10, comp 4.91, style 53.5
  - 2026-11-20 Lillehammer R1: z 0.04, 114.5 m, 87.4 km/h, wind 1.43, gate 4, comp 0.52, style 51.0
  - 2026-11-21 Lillehammer R1: z 0.49, 129.0 m, 89.5 km/h, wind 0.75, gate 7, comp 0.57, style 54.5
  - 2026-11-21 Lillehammer R2: z 0.06, 130.0 m, 88.2 km/h, wind 1.41, gate 5, comp 0.94, style 53.0
  - 2026-11-22 Lillehammer R1: z 0.27, 129.5 m, 90.4 km/h, wind 0.14, gate 8, comp 0.37, style 55.5
  - 2026-11-22 Lillehammer R1: z 0.28, 121.0 m, 88.8 km/h, wind 0.24, gate 6, comp 0.11, style 53.0
  - 2026-11-22 Lillehammer R2: z 0.00, 136.5 m, 90.2 km/h, wind 0.93, gate 8, comp 1.02, style 54.5
  - 2026-11-27 Ruka R1: z 0.99, 135.5 m, 87.2 km/h, wind -0.13, gate 12, comp 0.41, style 54.0

- **TOMASIAK Kacper (8585)** (10 recent sessions):
  - 2026-03-14 Oslo R1: z 0.67, 124.5 m, 88.0 km/h, wind 0.37, gate 11, comp 0.67, style 52.5
  - 2026-03-14 Oslo R2: z -0.53, 119.0 m, 88.1 km/h, wind 0.61, gate 12, comp 0.44, style 51.0
  - 2026-03-15 Oslo R1: z -0.14, 122.5 m, 88.4 km/h, wind 0.46, gate 12, comp 0.36, style 50.0
  - 2026-03-20 Vikersund R1: z -1.39, 176.5 m, 101.2 km/h, wind -0.01, gate 16, comp 0.01, style 48.5
  - 2026-11-20 Lillehammer R1: z 1.23, 137.5 m, 87.4 km/h, wind 2.40, gate 4, comp 0.87, style 51.5
  - 2026-11-21 Lillehammer R1: z -1.43, 105.0 m, 87.4 km/h, wind 1.69, gate 4, comp 1.22, style 44.0
  - 2026-11-22 Lillehammer R1: z 0.05, 133.0 m, 90.9 km/h, wind 0.41, gate 9, comp 0.21, style 53.5
  - 2026-11-22 Lillehammer R1: z 0.56, 130.5 m, 88.4 km/h, wind 1.32, gate 6, comp 0.58, style 53.0
  - 2026-11-22 Lillehammer R2: z -1.16, 129.5 m, 90.0 km/h, wind 0.57, gate 8, comp 0.62, style 53.0
  - 2026-11-27 Ruka R1: z 1.11, 139.5 m, 87.5 km/h, wind -0.06, gate 13, comp 0.06, style 55.5

- **KESSELI Juri (8309)** (10 recent sessions):
  - 2026-03-13 Oslo R1: z 0.00, 121.0 m, 88.2 km/h, wind 1.03, gate 11, comp 0.86, style 50.0
  - 2026-03-14 Oslo R1: z 0.20, 123.5 m, 88.7 km/h, wind 0.21, gate 12, comp 0.20, style 51.0
  - 2026-03-14 Oslo R2: z -1.44, 109.5 m, 88.4 km/h, wind -0.05, gate 12, comp 0.05, style 49.0
  - 2026-03-15 Oslo R1: z -1.00, 119.0 m, 88.7 km/h, wind 0.88, gate 12, comp 0.69, style 49.5
  - 2026-03-20 Vikersund R1: z -0.60, 190.5 m, 102.2 km/h, wind 0.21, gate 16, comp 0.17, style 49.0
  - 2026-11-20 Lillehammer R1: z 0.19, 122.0 m, 87.0 km/h, wind 2.38, gate 4, comp 0.87, style 51.0
  - 2026-11-21 Lillehammer R1: z -0.70, 114.0 m, 89.1 km/h, wind 0.45, gate 7, comp 0.45, style 50.5
  - 2026-11-22 Lillehammer R1: z -0.42, 122.0 m, 90.9 km/h, wind -0.60, gate 9, comp 0.45, style 51.0
  - 2026-11-22 Lillehammer R1: z -0.06, 123.5 m, 88.5 km/h, wind 1.32, gate 6, comp 0.58, style 51.5
  - 2026-11-27 Ruka R1: z -0.97, 120.0 m, 87.9 km/h, wind -0.25, gate 13, comp 0.24, style 48.5

- **GRANERUD Halvor Egner (6880)** (10 recent sessions):
  - 2026-03-27 Planica R1: z -0.96, 202.0 m, 103.0 km/h, wind 0.33, gate 12, comp 0.90, style 54.0
  - 2026-03-29 Planica R1: z -1.64, 208.5 m, 101.2 km/h, wind 1.58, gate 10, comp 1.52, style 56.5
  - 2026-03-29 Planica R2: z -1.63, 212.5 m, 101.8 km/h, wind 1.62, gate 10, comp 6.05, style 55.5
  - 2026-11-20 Lillehammer R1: z 1.04, 132.0 m, 87.2 km/h, wind 2.26, gate 4, comp 0.82, style 55.0
  - 2026-11-21 Lillehammer R1: z 1.10, 127.0 m, 88.0 km/h, wind 0.09, gate 5, comp 0.29, style 54.0
  - 2026-11-21 Lillehammer R2: z 1.94, 139.0 m, 88.4 km/h, wind 0.62, gate 5, comp 0.41, style 57.0
  - 2026-11-22 Lillehammer R1: z 1.57, 131.0 m, 89.3 km/h, wind -0.92, gate 7, comp 1.39, style 55.5
  - 2026-11-22 Lillehammer R1: z 0.54, 124.5 m, 88.2 km/h, wind 0.38, gate 6, comp 0.17, style 54.0
  - 2026-11-22 Lillehammer R2: z 0.44, 127.0 m, 88.5 km/h, wind 0.11, gate 6, comp 1.61, style 54.0
  - 2026-11-27 Ruka R1: z 0.19, 122.5 m, 86.4 km/h, wind -0.42, gate 11, comp 0.97, style 52.0

- **VAGUL Kaimar (8546)** (10 recent sessions):
  - 2025-12-29 Oberstdorf R1: z -1.08, 112.5 m, 90.5 km/h, wind -0.33, gate 15, comp 0.43, style 49.0
  - 2026-01-03 Innsbruck R1: z -2.26, 101.0 m, 88.5 km/h, wind -0.67, gate 13, comp 1.11, style 46.5
  - 2026-01-05 Bischofshofen R1: z -2.11, 98.5 m, 89.8 km/h, wind -0.61, gate 15, comp 0.44, style 46.5
  - 2026-03-07 Lahti R1: z -1.20, 113.5 m, 89.0 km/h, wind -0.08, gate 12, comp 0.09, style 48.0
  - 2026-11-20 Lillehammer R1: z 0.69, 127.5 m, 86.9 km/h, wind 2.20, gate 4, comp 0.80, style 53.0
  - 2026-11-21 Lillehammer R1: z -0.00, 121.5 m, 87.9 km/h, wind 1.40, gate 5, comp 0.84, style 51.0
  - 2026-11-21 Lillehammer R2: z -1.51, 120.0 m, 87.6 km/h, wind 1.44, gate 5, comp 0.96, style 48.0
  - 2026-11-22 Lillehammer R1: z -1.18, 119.0 m, 90.1 km/h, wind -0.10, gate 9, comp 0.08, style 49.0
  - 2026-11-22 Lillehammer R1: z 0.80, 134.0 m, 88.3 km/h, wind 1.68, gate 6, comp 0.73, style 55.5
  - 2026-11-27 Ruka R1: z -0.79, 122.0 m, 87.1 km/h, wind -0.09, gate 13, comp 0.09, style 51.0

- **AIGRO Artti (6918)** (10 recent sessions):
  - 2026-03-26 Planica R1: z -0.11, 201.0 m, 103.8 km/h, wind -0.18, gate 14, comp 0.39, style 52.5
  - 2026-03-27 Planica R1: z -0.15, 214.5 m, 103.0 km/h, wind 0.51, gate 12, comp 1.06, style 54.0
  - 2026-03-27 Planica R2: z -1.00, 210.0 m, 104.0 km/h, wind -0.42, gate 13, comp 1.10, style 53.5
  - 2026-11-20 Lillehammer R1: z -0.29, 114.0 m, 86.8 km/h, wind 2.04, gate 4, comp 0.74, style 49.0
  - 2026-11-21 Lillehammer R1: z 0.09, 121.5 m, 89.3 km/h, wind -0.01, gate 7, comp 0.26, style 51.0
  - 2026-11-21 Lillehammer R2: z -0.04, 128.0 m, 87.4 km/h, wind 1.04, gate 5, comp 0.69, style 51.5
  - 2026-11-22 Lillehammer R1: z -0.12, 124.0 m, 90.1 km/h, wind -0.65, gate 9, comp 0.50, style 52.5
  - 2026-11-22 Lillehammer R1: z 1.04, 135.0 m, 88.2 km/h, wind 1.14, gate 6, comp 0.50, style 54.0
  - 2026-11-22 Lillehammer R2: z 0.41, 133.5 m, 89.5 km/h, wind -0.03, gate 8, comp 0.04, style 54.0
  - 2026-11-27 Ruka R1: z 0.47, 128.5 m, 86.5 km/h, wind -0.46, gate 12, comp 0.72, style 51.0

- **FRANTZ Tate (220183)** (10 recent sessions):
  - 2026-03-21 Vikersund R2: z -0.32, 225.5 m, 102.0 km/h, wind 0.00, gate 17, comp 0.00, style 54.0
  - 2026-03-26 Planica R1: z -0.04, 195.0 m, 104.3 km/h, wind -0.77, gate 14, comp 0.77, style 49.5
  - 2026-03-27 Planica R1: z -0.19, 211.5 m, 102.8 km/h, wind 0.30, gate 12, comp 0.87, style 54.0
  - 2026-03-27 Planica R2: z -3.57, 194.0 m, 104.0 km/h, wind -0.44, gate 13, comp 1.14, style 51.0
  - 2026-11-20 Lillehammer R1: z 0.69, 125.5 m, 87.5 km/h, wind 1.65, gate 4, comp 0.60, style 51.0
  - 2026-11-21 Lillehammer R1: z -0.45, 118.5 m, 88.3 km/h, wind 1.37, gate 5, comp 0.83, style 45.5
  - 2026-11-22 Lillehammer R1: z 0.29, 132.0 m, 91.0 km/h, wind -0.12, gate 9, comp 0.09, style 54.0
  - 2026-11-22 Lillehammer R1: z 0.44, 127.5 m, 88.5 km/h, wind 1.17, gate 6, comp 0.51, style 54.0
  - 2026-11-22 Lillehammer R2: z -0.36, 130.5 m, 89.6 km/h, wind 0.79, gate 7, comp 1.70, style 53.0
  - 2026-11-27 Ruka R1: z -0.31, 127.0 m, 87.6 km/h, wind -0.01, gate 13, comp 0.01, style 52.5

- **HOFFMANN Felix (6552)** (10 recent sessions):
  - 2026-03-07 Lahti R2: z -0.67, 122.0 m, 88.7 km/h, wind -0.24, gate 11, comp 0.34, style 52.5
  - 2026-03-13 Oslo R1: z 0.68, 123.0 m, 87.5 km/h, wind 0.83, gate 11, comp 0.69, style 52.5
  - 2026-03-14 Oslo R1: z -0.99, 118.0 m, 87.5 km/h, wind 0.62, gate 11, comp 0.90, style 49.5
  - 2026-03-15 Oslo R1: z -0.71, 121.5 m, 87.3 km/h, wind 0.93, gate 11, comp 0.98, style 46.0
  - 2026-03-29 Planica R1: z -3.21, 177.5 m, 100.3 km/h, wind 1.26, gate 8, comp 2.41, style 47.5
  - 2026-11-20 Lillehammer R1: z -0.18, 111.5 m, 86.8 km/h, wind 1.51, gate 4, comp 0.55, style 51.0
  - 2026-11-21 Lillehammer R1: z -0.16, 119.5 m, 89.2 km/h, wind 0.32, gate 7, comp 0.39, style 52.0
  - 2026-11-22 Lillehammer R1: z -0.59, 117.0 m, 90.4 km/h, wind -0.92, gate 9, comp 0.70, style 52.0
  - 2026-11-22 Lillehammer R1: z 0.04, 123.5 m, 88.2 km/h, wind 1.19, gate 6, comp 0.52, style 52.5
  - 2026-11-27 Ruka R1: z -1.38, 114.5 m, 86.8 km/h, wind -0.32, gate 13, comp 0.30, style 49.5

- **SATO Yukiya (6151)** (10 recent sessions):
  - 2026-03-15 Oslo R1: z 0.22, 126.0 m, 88.2 km/h, wind 0.74, gate 12, comp 0.58, style 51.0
  - 2026-03-20 Vikersund R1: z -0.63, 175.0 m, 103.5 km/h, wind -2.13, gate 20, comp 4.28, style 47.5
  - 2026-03-26 Planica R1: z -0.15, 191.5 m, 106.2 km/h, wind -1.62, gate 16, comp 1.34, style 49.5
  - 2026-03-27 Planica R1: z -1.27, 202.0 m, 104.5 km/h, wind 0.45, gate 12, comp 1.01, style 51.0
  - 2026-11-20 Lillehammer R1: z 1.11, 136.5 m, 87.4 km/h, wind 2.09, gate 4, comp 0.76, style 47.0
  - 2026-11-21 Lillehammer R1: z -0.09, 121.0 m, 87.2 km/h, wind 2.02, gate 4, comp 1.36, style 50.0
  - 2026-11-21 Lillehammer R2: z -0.26, 129.5 m, 87.9 km/h, wind 1.75, gate 5, comp 1.16, style 52.5
  - 2026-11-22 Lillehammer R1: z -0.39, 128.5 m, 90.4 km/h, wind 0.21, gate 9, comp 0.11, style 51.0
  - 2026-11-22 Lillehammer R1: z -0.26, 121.5 m, 88.0 km/h, wind 1.21, gate 6, comp 0.53, style 49.5
  - 2026-11-27 Ruka R1: z -0.54, 126.0 m, 87.2 km/h, wind 0.08, gate 13, comp 0.05, style 51.0

- **KAPUSTIK Hektor (8558)** (10 recent sessions):
  - 2026-03-20 Vikersund R1: z 0.66, 201.0 m, 103.7 km/h, wind -1.58, gate 20, comp 3.60, style 51.0
  - 2026-03-21 Vikersund R1: z 0.61, 223.0 m, 100.5 km/h, wind 0.24, gate 14, comp 0.50, style 53.5
  - 2026-03-21 Vikersund R2: z 0.04, 235.5 m, 101.7 km/h, wind 0.38, gate 17, comp 0.32, style 53.5
  - 2026-03-26 Planica R1: z 0.81, 213.5 m, 104.7 km/h, wind -0.85, gate 14, comp 0.83, style 53.5
  - 2026-03-27 Planica R1: z -0.11, 220.0 m, 103.5 km/h, wind 0.82, gate 12, comp 1.36, style 52.5
  - 2026-03-27 Planica R2: z -0.11, 224.5 m, 104.1 km/h, wind 0.10, gate 13, comp 0.17, style 54.0
  - 2026-11-20 Lillehammer R1: z -1.26, 99.0 m, 87.0 km/h, wind 1.90, gate 4, comp 0.69, style 48.0
  - 2026-11-22 Lillehammer R1: z -1.53, 107.0 m, 90.2 km/h, wind -1.16, gate 9, comp 0.88, style 48.0
  - 2026-11-22 Lillehammer R1: z -0.82, 115.0 m, 88.0 km/h, wind 1.41, gate 6, comp 0.62, style 50.5
  - 2026-11-27 Ruka R1: z -0.57, 124.0 m, 87.0 km/h, wind -0.24, gate 13, comp 0.22, style 49.0

- **KUISMA Tomas (7859)** (6 recent sessions):
  - 2025-03-22 Lahti R1: z -0.10, 108.5 m, 86.5 km/h, wind 0.51, gate 7, comp 0.19, style 48.0
  - 2025-03-22 Lahti R1: z -0.21, 117.5 m, 87.0 km/h, wind 0.67, gate 8, comp 0.45, style 51.5
  - 2025-03-22 Lahti R2: z -1.65, 108.5 m, 86.4 km/h, wind 0.22, gate 7, comp 0.14, style 50.0
  - 2025-03-27 Planica R1: z -0.76, 185.5 m, 104.8 km/h, wind -0.90, gate 14, comp 0.86, style 51.0
  - 2026-01-18 Sapporo R1: z -1.58, 110.0 m, 88.2 km/h, wind 0.58, gate 18, comp 0.39, style 49.0
  - 2026-11-27 Ruka R1: z -0.36, 126.0 m, 87.4 km/h, wind -0.08, gate 13, comp 0.07, style 52.0

- **SONG Qiwu (8520)** (10 recent sessions):
  - 2024-12-01 Ruka R1: z -1.09, 102.5 m, 86.8 km/h, wind 0.12, gate 15, comp 0.29, style 47.0
  - 2025-03-22 Lahti R1: z 0.53, 115.0 m, 85.9 km/h, wind 0.20, gate 7, comp 0.08, style 50.0
  - 2025-03-22 Lahti R1: z -0.39, 115.0 m, 86.3 km/h, wind 0.33, gate 8, comp 0.23, style 50.0
  - 2025-11-29 Ruka R1: z -0.85, 103.0 m, 85.3 km/h, wind 1.52, gate 12, comp 0.50, style 46.5
  - 2025-12-05 Wisla R1: z -4.49, 89.0 m, 90.1 km/h, wind -0.19, gate 18, comp 0.20, style 38.0
  - 2025-12-19 Engelberg R1: z -2.00, 102.0 m, 93.1 km/h, wind -1.91, gate 21, comp 1.43, style 45.0
  - 2026-11-20 Lillehammer R1: z -0.46, 112.5 m, 86.1 km/h, wind 2.09, gate 4, comp 0.76, style 47.5
  - 2026-11-22 Lillehammer R1: z -1.13, 118.0 m, 89.8 km/h, wind -0.25, gate 9, comp 0.19, style 49.5
  - 2026-11-22 Lillehammer R1: z -0.33, 119.0 m, 87.4 km/h, wind 1.23, gate 6, comp 0.54, style 52.5
  - 2026-11-27 Ruka R1: z -2.93, 102.0 m, 86.7 km/h, wind -0.06, gate 13, comp 0.06, style 47.5

- **KOUDELKA Roman (4801)** (10 recent sessions):
  - 2026-01-17 Sapporo R2: z 0.36, 125.0 m, 88.9 km/h, wind -0.37, gate 19, comp 0.57, style 53.0
  - 2026-01-18 Sapporo R1: z -0.20, 122.0 m, 87.3 km/h, wind 1.40, gate 16, comp 1.40, style 51.0
  - 2026-01-18 Sapporo R1: z -0.32, 121.0 m, 86.9 km/h, wind 0.98, gate 15, comp 0.86, style 51.0
  - 2026-03-07 Lahti R1: z -0.50, 117.0 m, 89.1 km/h, wind 0.33, gate 11, comp 0.59, style 51.0
  - 2026-03-07 Lahti R1: z -1.74, 112.5 m, 88.8 km/h, wind -0.40, gate 11, comp 0.56, style 48.5
  - 2026-03-13 Oslo R1: z -1.43, 108.5 m, 87.7 km/h, wind 0.07, gate 11, comp 0.06, style 46.0
  - 2026-03-15 Oslo R1: z -1.75, 113.0 m, 87.9 km/h, wind 0.65, gate 12, comp 0.50, style 48.5
  - 2026-11-20 Lillehammer R1: z -1.33, 100.0 m, 86.7 km/h, wind 2.05, gate 4, comp 0.75, style 46.0
  - 2026-11-22 Lillehammer R1: z -1.03, 109.5 m, 88.1 km/h, wind 0.85, gate 6, comp 0.37, style 50.0
  - 2026-11-27 Ruka R1: z 0.00, 126.5 m, 86.9 km/h, wind -0.39, gate 13, comp 0.36, style 52.5

- **BRESADOLA Giovanni (7333)** (10 recent sessions):
  - 2026-03-14 Oslo R1: z -4.95, 100.0 m, 88.2 km/h, wind 0.29, gate 12, comp 0.28, style 41.0
  - 2026-03-15 Oslo R1: z -1.27, 114.5 m, 87.9 km/h, wind 0.35, gate 12, comp 0.28, style 49.0
  - 2026-03-20 Vikersund R1: z 0.40, 195.5 m, 104.3 km/h, wind -2.42, gate 22, comp 5.48, style 49.5
  - 2026-03-21 Vikersund R1: z -0.42, 208.5 m, 100.1 km/h, wind 0.55, gate 14, comp 0.70, style 53.0
  - 2026-03-21 Vikersund R2: z -2.42, 191.0 m, 101.6 km/h, wind -0.46, gate 17, comp 0.58, style 49.5
  - 2026-03-26 Planica R1: z -0.76, 184.5 m, 104.2 km/h, wind -0.39, gate 14, comp 0.52, style 46.5
  - 2026-11-20 Lillehammer R1: z -0.32, 114.5 m, 87.0 km/h, wind 2.17, gate 4, comp 0.79, style 48.5
  - 2026-11-21 Lillehammer R1: z -0.45, 114.5 m, 89.2 km/h, wind -0.04, gate 7, comp 0.28, style 50.5
  - 2026-11-22 Lillehammer R1: z -1.19, 106.0 m, 88.1 km/h, wind 0.38, gate 6, comp 0.17, style 48.0
  - 2026-11-27 Ruka R1: z -0.54, 122.5 m, 87.3 km/h, wind -0.34, gate 13, comp 0.32, style 50.5

- **BICKNER Kevin (6671)** (10 recent sessions):
  - 2026-03-14 Oslo R2: z 0.85, 129.5 m, 88.1 km/h, wind 0.53, gate 12, comp 0.38, style 50.0
  - 2026-03-15 Oslo R1: z 0.10, 124.5 m, 88.3 km/h, wind 0.58, gate 12, comp 0.45, style 50.5
  - 2026-03-20 Vikersund R1: z -3.20, 161.0 m, 104.4 km/h, wind -1.68, gate 22, comp 4.57, style 43.5
  - 2026-03-26 Planica R1: z 0.34, 202.5 m, 104.5 km/h, wind -0.72, gate 13, comp 1.01, style 45.0
  - 2026-03-27 Planica R1: z -1.44, 200.0 m, 103.6 km/h, wind 0.47, gate 12, comp 1.03, style 51.0
  - 2026-11-20 Lillehammer R1: z -1.38, 99.5 m, 87.6 km/h, wind 1.45, gate 4, comp 0.53, style 39.5
  - 2026-11-22 Lillehammer R1: z 0.15, 129.5 m, 91.2 km/h, wind -0.38, gate 9, comp 0.29, style 52.0
  - 2026-11-22 Lillehammer R1: z -0.69, 112.0 m, 88.7 km/h, wind 0.42, gate 6, comp 0.19, style 49.0
  - 2026-11-22 Lillehammer R2: z -2.05, 124.0 m, 90.6 km/h, wind 0.17, gate 8, comp 0.19, style 51.0
  - 2026-11-27 Ruka R1: z 0.36, 132.5 m, 87.7 km/h, wind -0.19, gate 13, comp 0.18, style 52.0

- **VALTO Kasperi (7873)** (10 recent sessions):
  - 2025-03-27 Planica R1: z -0.48, 195.5 m, 104.1 km/h, wind -0.78, gate 14, comp 0.74, style 48.0
  - 2025-11-23 Lillehammer R1: z -2.11, 108.5 m, 90.4 km/h, wind 0.38, gate 9, comp 0.24, style 46.5
  - 2025-11-25 Falun R1: z -1.47, 80.0 m, 81.3 km/h, wind -0.12, gate 13, comp 0.15, style 46.5
  - 2025-11-26 Falun R1: z -1.39, 110.5 m, 88.7 km/h, wind 0.47, gate 19, comp 0.33, style 48.0
  - 2025-11-29 Ruka R1: z -1.94, 81.5 m, 86.1 km/h, wind 1.02, gate 12, comp 0.33, style 40.5
  - 2026-11-20 Lillehammer R1: z 0.50, 125.0 m, 87.1 km/h, wind 2.17, gate 4, comp 0.79, style 52.0
  - 2026-11-21 Lillehammer R1: z -1.21, 105.0 m, 88.6 km/h, wind 0.18, gate 6, comp 0.08, style 46.0
  - 2026-11-22 Lillehammer R1: z -1.04, 122.0 m, 90.4 km/h, wind 0.33, gate 9, comp 0.17, style 51.0
  - 2026-11-22 Lillehammer R1: z -0.29, 119.0 m, 88.2 km/h, wind 0.99, gate 6, comp 0.43, style 51.0
  - 2026-11-27 Ruka R1: z -0.56, 126.5 m, 87.2 km/h, wind 0.09, gate 13, comp 0.06, style 50.0

- **WOLNY Jakub (6165)** (10 recent sessions):
  - 2025-03-27 Planica R1: z -0.30, 198.5 m, 103.8 km/h, wind -0.59, gate 14, comp 0.56, style 52.5
  - 2025-03-28 Planica R1: z -0.72, 203.5 m, 103.6 km/h, wind -0.26, gate 14, comp 0.29, style 53.5
  - 2025-03-28 Planica R2: z -1.51, 199.5 m, 104.0 km/h, wind -0.46, gate 15, comp 0.74, style 51.0
  - 2025-03-30 Planica R1: z -0.87, 205.5 m, 103.4 km/h, wind 0.00, gate 13, comp 0.00, style 53.0
  - 2025-03-30 Planica R2: z -1.28, 205.5 m, 103.9 km/h, wind -0.20, gate 14, comp 0.23, style 54.0
  - 2025-12-05 Wisla R1: z -1.83, 108.0 m, 90.2 km/h, wind -0.24, gate 18, comp 0.25, style 44.0
  - 2026-11-20 Lillehammer R1: z -0.06, 115.0 m, 86.6 km/h, wind 1.80, gate 4, comp 0.65, style 51.0
  - 2026-11-21 Lillehammer R1: z -1.45, 105.0 m, 88.6 km/h, wind 0.39, gate 7, comp 0.42, style 48.5
  - 2026-11-22 Lillehammer R1: z -3.96, 76.5 m, 87.9 km/h, wind 0.62, gate 6, comp 0.27, style 40.5
  - 2026-11-27 Ruka R1: z -1.38, 115.0 m, 87.0 km/h, wind -0.27, gate 13, comp 0.25, style 49.5

- **JONIAK Klemens (8289)** (10 recent sessions):
  - 2026-02-01 Willingen R1: z 0.04, 125.0 m, 87.2 km/h, wind 1.29, gate 8, comp 0.67, style 51.0
  - 2026-02-01 Willingen R1: z 0.04, 132.5 m, 88.4 km/h, wind 1.60, gate 11, comp 0.89, style 52.5
  - 2026-02-01 Willingen R2: z -2.20, 115.0 m, 89.2 km/h, wind 0.45, gate 13, comp 0.27, style 48.0
  - 2026-02-27 Kulm R1: z -0.82, 181.0 m, 100.8 km/h, wind -0.49, gate 26, comp 0.43, style 47.0
  - 2026-03-01 Kulm R1: z -0.83, 188.0 m, 99.8 km/h, wind 0.60, gate 26, comp 0.31, style 50.0
  - 2026-03-26 Planica R1: z -0.82, 181.5 m, 104.5 km/h, wind -0.82, gate 15, comp 0.54, style 47.5
  - 2026-11-20 Lillehammer R1: z -0.78, 106.0 m, 87.3 km/h, wind 1.50, gate 4, comp 0.54, style 44.5
  - 2026-11-22 Lillehammer R1: z -0.77, 120.0 m, 90.8 km/h, wind -0.48, gate 9, comp 0.36, style 49.5
  - 2026-11-22 Lillehammer R1: z 0.16, 127.5 m, 88.7 km/h, wind 1.39, gate 6, comp 0.61, style 50.0
  - 2026-11-27 Ruka R1: z -1.68, 115.0 m, 87.8 km/h, wind -0.01, gate 13, comp 0.01, style 48.5

## How to read it

- M# / P# disagreement is the comparable signal; P-M is dominated by the model's deliberate damping.
- `form` adjustment: the last sessions in the evidence trail, not the season average.
- `volatility`: the Vol column; the model's sigma multiplier is around 1.
- `hill.<class>`: the hill offset is already inside P now; do not double-count it.
- The corpus is World Cup only; if the evidence trail is thin, the model has jumps the profile does not.
- Reliable means n>=10 sessions in two or more seasons at SE<=0.25 on the class; everything else is withheld above.
