# Manual adjustment audit

Requested overrides, not proof of application or improved forecasts. One append per prediction invocation.
Skill/form/hill values add jump z units; volatility multiplies sigma; Elo adds score units. Only compatible components affect each mode.
Compare adjusted and unadjusted forecasts separately. Details: [output dictionary](../docs/OUTPUTS.md).

| Requested at | Card | Athlete FIS code | Component | Value | Reason | Mode | Config reference |
|---|---|---|---|---|---|---|---|
| 2026-12-01 17:51:30 | 2026-12-05_wisla_M_WC_race_fis-7805 | 7450 | skill | 0.1 | profile rank 2 vs model 7; class 0.96 vs mu 0.49 over 86 sessions; small part of the damping gap, not the full P-M | blend | 1331728fdc |
| 2026-12-01 17:51:30 | 2026-12-05_wisla_M_WC_race_fis-7805 | 7091 | skill | 0.1 | profile rank 5 vs model 14; highest class in the field (1.10) vs mu 0.13 over 98 sessions; one bad qualification only | blend | 1331728fdc |
| 2026-12-01 17:51:30 | 2026-12-05_wisla_M_WC_race_fis-7805 | 5497 | form | -0.05 | profile form -0.24 vs model -0.15 after the Lillehammer 80 m jump and the NQ; small negative form test | blend | 1331728fdc |
| 2026-12-01 18:57:20 | 2026-12-05_wisla_M_WC_race_fis-7805 | 7450 | skill | 0.1 | sheet M#7/P#2; class 0.96 vs mu 0.49 over 86 sessions; small part of the damping gap, not the full P-M | blend | 1331728fdc |
| 2026-12-01 18:57:20 | 2026-12-05_wisla_M_WC_race_fis-7805 | 7091 | skill | 0.1 | sheet M#14/P#5; highest class in the field (1.10) vs mu 0.13 over 98 sessions; one bad qualification only | blend | 1331728fdc |
| 2026-12-01 18:57:20 | 2026-12-05_wisla_M_WC_race_fis-7805 | 5497 | form | -0.05 | profile form -0.24 vs model -0.15 after the Lillehammer 80 m jump and the NQ; small negative form test | blend | 1331728fdc |
| 2026-12-01 18:57:20 | 2026-12-05_wisla_M_WC_race_fis-7805 | 219702 | skill | 0.15 | level persistence: WC-only mu +0.02 vs production -0.17 (34 old COC jumps offset -1.6, mu has no forgetting); recent WC median +1.06 over 15 jumps; 2nd Ruka, 3rd Lillehammer; half the measured gap | blend | 1331728fdc |
| 2026-12-01 18:58:00 | 2026-12-06_wisla_M_WC_race_fis-7806 | 219702 | skill | 0.15 | level persistence: WC-only mu +0.02 vs production -0.17 (34 old COC jumps offset -1.6, mu has no forgetting); recent WC median +1.06 over 15 jumps; 2nd Ruka, 3rd Lillehammer; half the measured gap | blend | 1331728fdc |
| 2026-12-01 18:58:19 | 2026-12-12_titiseeneustadt_M_WC_race_fis-7810 | 219702 | skill | 0.15 | level persistence: WC-only mu +0.02 vs production -0.17 (34 old COC jumps offset -1.6, mu has no forgetting); recent WC median +1.06 over 15 jumps; 2nd Ruka, 3rd Lillehammer; half the measured gap | blend | 1331728fdc |
| 2026-12-01 18:58:35 | 2026-12-13_titiseeneustadt_M_WC_race_fis-7811 | 219702 | skill | 0.15 | level persistence: WC-only mu +0.02 vs production -0.17 (34 old COC jumps offset -1.6, mu has no forgetting); recent WC median +1.06 over 15 jumps; 2nd Ruka, 3rd Lillehammer; half the measured gap | blend | 1331728fdc |
