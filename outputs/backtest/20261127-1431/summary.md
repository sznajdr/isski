# Backtest - forecast accuracy

Fit season: 2025. Held-out rows exclude that season. Lower log-loss/Brier is better; higher H2H accuracy is better.
Historical CSV model identifiers remain unchanged. The production row is the Elo-based comparator, not today's Blend default.
WC individual races; field = ranked finishers, excluding DSQ/DNS. These results do not measure betting profit.
All metrics are averages of per-race scores. Fit tables select parameters on the fit season only.

| gender | season | Winner log-loss | win_brier | H2H log-loss | h2h_acc | top3_brier | top10_brier | races | model | note | final_brier | Held-out season |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| M | 2020 | 3.9123 | 0.98 | 0.6931 | 0.5 | 0.0565 | 0.1601 | 27 | uniform | 1/n baseline | NA | TRUE |
| W | 2020 | 3.6613 | 0.9742 | 0.6931 | 0.5 | 0.0713 | 0.1924 | 16 | uniform | 1/n baseline | NA | TRUE |
| M | 2021 | 3.8814 | 0.9792 | 0.6931 | 0.5 | 0.0586 | 0.164 | 25 | uniform | 1/n baseline | NA | TRUE |
| W | 2021 | 3.6464 | 0.9738 | 0.6931 | 0.5 | 0.0724 | 0.1935 | 13 | uniform | 1/n baseline | NA | TRUE |
| M | 2022 | 3.8663 | 0.9789 | 0.6931 | 0.5 | 0.0593 | 0.1658 | 28 | uniform | 1/n baseline | NA | TRUE |
| W | 2022 | 3.6477 | 0.9735 | 0.6931 | 0.5 | 0.0729 | 0.1927 | 19 | uniform | 1/n baseline | NA | TRUE |
| M | 2025 | 3.853 | 0.9786 | 0.6931 | 0.5 | 0.0599 | 0.1672 | 29 | uniform | 1/n baseline | NA | FALSE |
| W | 2025 | 3.6204 | 0.9729 | 0.6931 | 0.5 | 0.0745 | 0.1957 | 24 | uniform | 1/n baseline | NA | FALSE |
| M | 2026 | 3.862 | 0.9788 | 0.6931 | 0.5 | 0.0595 | 0.1665 | 29 | uniform | 1/n baseline | NA | TRUE |
| W | 2026 | 3.6343 | 0.9729 | 0.6931 | 0.5 | 0.0742 | 0.1932 | 32 | uniform | 1/n baseline | NA | TRUE |
| M | 2020 | 3.2332 | 0.9841 | 0.5194 | 0.7407 | 0.0521 | 0.1377 | 27 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| W | 2020 | 2.1561 | 0.9744 | 0.4454 | 0.7955 | 0.0493 | 0.112 | 16 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| M | 2021 | 2.5132 | 0.8643 | 0.5448 | 0.7244 | 0.0588 | 0.1453 | 25 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| W | 2021 | 2.6379 | 1.0185 | 0.4365 | 0.8018 | 0.0524 | 0.0999 | 13 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| M | 2022 | 2.5562 | 0.9049 | 0.5307 | 0.7325 | 0.0576 | 0.1395 | 28 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| W | 2022 | 1.9023 | 0.8096 | 0.4565 | 0.7831 | 0.0519 | 0.1002 | 19 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| M | 2025 | 2.5844 | 1.0297 | 0.4956 | 0.7596 | 0.0459 | 0.1142 | 29 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | FALSE |
| W | 2025 | 1.6821 | 0.6429 | 0.4419 | 0.8049 | 0.0559 | 0.0978 | 24 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | FALSE |
| M | 2026 | 2.4852 | 0.9025 | 0.5289 | 0.7363 | 0.0549 | 0.1422 | 29 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| W | 2026 | 1.9775 | 0.7452 | 0.4481 | 0.7856 | 0.0409 | 0.104 | 32 | legacy_v2 | race D=250, h2h D=1000 (as used Jan 2026) | NA | TRUE |
| M | 2020 | 2.6877 | 0.8902 | 0.6688 | 0.7407 | 0.0479 | 0.1248 | 27 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| W | 2020 | 1.9484 | 0.8377 | 0.4743 | 0.7955 | 0.0464 | 0.1037 | 16 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| M | 2021 | 2.3717 | 0.843 | 0.7338 | 0.7244 | 0.0529 | 0.1338 | 25 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| W | 2021 | 2.3121 | 0.893 | 0.4477 | 0.8018 | 0.0494 | 0.0925 | 13 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| M | 2022 | 2.2443 | 0.8275 | 0.7097 | 0.7325 | 0.0511 | 0.1265 | 28 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| W | 2022 | 1.82 | 0.7798 | 0.4887 | 0.7831 | 0.0473 | 0.0932 | 19 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| M | 2025 | 2.2972 | 0.9 | 0.6373 | 0.7596 | 0.043 | 0.1048 | 29 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | FALSE |
| W | 2025 | 1.7629 | 0.6923 | 0.4471 | 0.8049 | 0.0529 | 0.0926 | 24 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | FALSE |
| M | 2026 | 2.2429 | 0.8439 | 0.7018 | 0.7363 | 0.0492 | 0.1288 | 29 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| W | 2026 | 1.701 | 0.6708 | 0.4939 | 0.7856 | 0.0411 | 0.0964 | 32 | Prediction-score single-scale experiment | pred_rating, D=400 fitted on 2025 | NA | TRUE |
| M | 2020 | 2.6027 | 0.8721 | 0.4968 | 0.7719 | 0.0467 | 0.1102 | 27 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| W | 2020 | 2.0324 | 0.8329 | 0.3954 | 0.8247 | 0.0475 | 0.1026 | 16 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| M | 2021 | 2.5218 | 0.8808 | 0.5833 | 0.7502 | 0.0516 | 0.1237 | 25 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| W | 2021 | 2.5763 | 0.9303 | 0.42 | 0.813 | 0.0527 | 0.0925 | 13 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| M | 2022 | 2.3705 | 0.8625 | 0.5323 | 0.7613 | 0.0517 | 0.1138 | 28 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| W | 2022 | 1.819 | 0.7968 | 0.4277 | 0.805 | 0.0498 | 0.0901 | 19 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| M | 2025 | 2.4616 | 0.8993 | 0.5065 | 0.7805 | 0.0455 | 0.0992 | 29 | elo_race_only | raw race Elo, D=250 | NA | FALSE |
| W | 2025 | 1.7152 | 0.6786 | 0.3816 | 0.8281 | 0.0519 | 0.0906 | 24 | elo_race_only | raw race Elo, D=250 | NA | FALSE |
| M | 2026 | 2.0895 | 0.7996 | 0.5603 | 0.7555 | 0.0462 | 0.1199 | 29 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| W | 2026 | 1.8194 | 0.6947 | 0.4372 | 0.8067 | 0.0427 | 0.0988 | 32 | elo_race_only | raw race Elo, D=250 | NA | TRUE |
| M | 2020 | 2.6627 | 0.8906 | 0.4866 | 0.773 | 0.0478 | 0.1097 | 27 | composite | v2 composite_rating, D=300 | NA | TRUE |
| W | 2020 | 2.1119 | 0.884 | 0.3917 | 0.8231 | 0.0482 | 0.1016 | 16 | composite | v2 composite_rating, D=300 | NA | TRUE |
| M | 2021 | 2.4576 | 0.868 | 0.5611 | 0.7511 | 0.051 | 0.1236 | 25 | composite | v2 composite_rating, D=300 | NA | TRUE |
| W | 2021 | 2.5696 | 0.9728 | 0.4106 | 0.8134 | 0.0549 | 0.0923 | 13 | composite | v2 composite_rating, D=300 | NA | TRUE |
| M | 2022 | 2.3588 | 0.8598 | 0.5175 | 0.7609 | 0.0514 | 0.1123 | 28 | composite | v2 composite_rating, D=300 | NA | TRUE |
| W | 2022 | 1.8724 | 0.8151 | 0.4211 | 0.803 | 0.0504 | 0.0897 | 19 | composite | v2 composite_rating, D=300 | NA | TRUE |
| M | 2025 | 2.4817 | 0.9101 | 0.4886 | 0.7795 | 0.0463 | 0.0988 | 29 | composite | v2 composite_rating, D=300 | NA | FALSE |
| W | 2025 | 1.6379 | 0.6485 | 0.3767 | 0.8278 | 0.0526 | 0.0905 | 24 | composite | v2 composite_rating, D=300 | NA | FALSE |
| M | 2026 | 2.0877 | 0.7891 | 0.5388 | 0.7556 | 0.0459 | 0.1189 | 29 | composite | v2 composite_rating, D=300 | NA | TRUE |
| W | 2026 | 1.8481 | 0.723 | 0.4284 | 0.8053 | 0.0425 | 0.098 | 32 | composite | v2 composite_rating, D=300 | NA | TRUE |
| M | 2020 | 2.65 | 0.881 | 0.4735 | 0.773 | 0.0469 | 0.1084 | 27 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| W | 2020 | 2.0202 | 0.9049 | 0.4321 | 0.7955 | 0.0479 | 0.1087 | 16 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| M | 2021 | 2.5037 | 0.8735 | 0.514 | 0.7511 | 0.0503 | 0.1213 | 25 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| W | 2021 | 2.4602 | 0.9561 | 0.4153 | 0.8018 | 0.0511 | 0.0968 | 13 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| M | 2022 | 2.3767 | 0.8527 | 0.4923 | 0.7609 | 0.0501 | 0.1112 | 28 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| W | 2022 | 1.8322 | 0.7913 | 0.445 | 0.7831 | 0.0497 | 0.0971 | 19 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| M | 2025 | 2.4753 | 0.8938 | 0.4659 | 0.7795 | 0.0457 | 0.0981 | 29 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | FALSE |
| W | 2025 | 1.6789 | 0.6516 | 0.4186 | 0.8049 | 0.0544 | 0.0954 | 24 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | FALSE |
| M | 2026 | 2.1128 | 0.7901 | 0.4999 | 0.7556 | 0.0452 | 0.1163 | 29 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| W | 2026 | 1.8076 | 0.7051 | 0.443 | 0.7856 | 0.0406 | 0.1007 | 32 | Elo-based comparator (configured coherent) | config predict.coherent (score M=composite W=pred_rating) | NA | TRUE |
| M | 2020 | 2.9322 | 0.8952 | 0.4973 | 0.7564 | 0.044 | 0.1159 | 27 | jump_model | t-EWMA jump model, form_gain=0.35, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1741 | TRUE |
| M | 2021 | 2.2557 | 0.7848 | 0.5135 | 0.7463 | 0.0471 | 0.1113 | 25 | jump_model | t-EWMA jump model, form_gain=0.35, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1823 | TRUE |
| M | 2022 | 2.5566 | 0.8277 | 0.5113 | 0.7516 | 0.0468 | 0.1115 | 28 | jump_model | t-EWMA jump model, form_gain=0.35, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.174 | TRUE |
| M | 2025 | 2.2015 | 0.8301 | 0.4778 | 0.7707 | 0.0424 | 0.0998 | 29 | jump_model | t-EWMA jump model, form_gain=0.35, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1676 | FALSE |
| M | 2026 | 2.3316 | 0.8181 | 0.5041 | 0.7558 | 0.0428 | 0.1139 | 29 | jump_model | t-EWMA jump model, form_gain=0.35, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1782 | TRUE |
| W | 2020 | 1.8205 | 0.7684 | 0.4191 | 0.8066 | 0.0445 | 0.1 | 16 | jump_model | t-EWMA jump model, form_gain=0.20, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1526 | TRUE |
| W | 2021 | 1.7966 | 0.7044 | 0.4231 | 0.8091 | 0.0389 | 0.0905 | 13 | jump_model | t-EWMA jump model, form_gain=0.20, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1943 | TRUE |
| W | 2022 | 1.8803 | 0.7642 | 0.4183 | 0.7988 | 0.0408 | 0.084 | 19 | jump_model | t-EWMA jump model, form_gain=0.20, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.224 | TRUE |
| W | 2025 | 1.5576 | 0.6089 | 0.3943 | 0.8202 | 0.0471 | 0.0912 | 24 | jump_model | t-EWMA jump model, form_gain=0.20, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.1738 | FALSE |
| W | 2026 | 1.6367 | 0.6603 | 0.4213 | 0.8018 | 0.0441 | 0.0944 | 32 | jump_model | t-EWMA jump model, form_gain=0.20, halflife=60d, nu=4, r2d=0.77, fitted on 2025 | 0.196 | TRUE |
| M | 2020 | 2.878 | 0.9041 | 0.4783 | 0.7675 | NA | NA | 27 | blend | z(coherent) + z(jump), a=0.25, beta_win=2.50, beta_h2h=1.50, fitted on 2025 | NA | TRUE |
| M | 2021 | 2.0522 | 0.7692 | 0.5041 | 0.7566 | NA | NA | 25 | blend | z(coherent) + z(jump), a=0.25, beta_win=2.50, beta_h2h=1.50, fitted on 2025 | NA | TRUE |
| M | 2022 | 2.2819 | 0.7879 | 0.4901 | 0.761 | NA | NA | 28 | blend | z(coherent) + z(jump), a=0.25, beta_win=2.50, beta_h2h=1.50, fitted on 2025 | NA | TRUE |
| M | 2025 | 2.1341 | 0.8372 | 0.4621 | 0.7798 | NA | NA | 29 | blend | z(coherent) + z(jump), a=0.25, beta_win=2.50, beta_h2h=1.50, fitted on 2025 | NA | FALSE |
| M | 2026 | 2.2424 | 0.8301 | 0.4958 | 0.7632 | NA | NA | 29 | blend | z(coherent) + z(jump), a=0.25, beta_win=2.50, beta_h2h=1.50, fitted on 2025 | NA | TRUE |
| W | 2020 | 1.8252 | 0.8138 | 0.4093 | 0.8067 | NA | NA | 16 | blend | z(coherent) + z(jump), a=0.50, beta_win=3.00, beta_h2h=1.75, fitted on 2025 | NA | TRUE |
| W | 2021 | 2.1512 | 0.81 | 0.3957 | 0.811 | NA | NA | 13 | blend | z(coherent) + z(jump), a=0.50, beta_win=3.00, beta_h2h=1.75, fitted on 2025 | NA | TRUE |
| W | 2022 | 1.7266 | 0.7492 | 0.4214 | 0.7963 | NA | NA | 19 | blend | z(coherent) + z(jump), a=0.50, beta_win=3.00, beta_h2h=1.75, fitted on 2025 | NA | TRUE |
| W | 2025 | 1.5343 | 0.5938 | 0.3883 | 0.8191 | NA | NA | 24 | blend | z(coherent) + z(jump), a=0.50, beta_win=3.00, beta_h2h=1.75, fitted on 2025 | NA | FALSE |
| W | 2026 | 1.6203 | 0.6683 | 0.4255 | 0.7999 | NA | NA | 32 | blend | z(coherent) + z(jump), a=0.50, beta_win=3.00, beta_h2h=1.75, fitted on 2025 | NA | TRUE |

Metric units, denominators and mode definitions: [output dictionary](../../../docs/OUTPUTS.md).
