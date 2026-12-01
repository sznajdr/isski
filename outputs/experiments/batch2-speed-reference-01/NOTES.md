# Batch 2: stopped before fitting at the production parity gate

Measured: full men's replay took 7.89 seconds and matched archived intraday I race-level losses (max difference 4.89e-15). On the latest affected eligible field, race 7571 (48 identical entrant IDs; same-day qualification 7569 included), the single-card production jump state did not reproduce that replay. Holding the Elo inputs and field fixed, the largest absolute differences were 0.1328902 jump mean, 0.1645452 jump z, 0.003505463 analytic winner probability and 0.07316409 analytic H2H probability, versus tolerance 1e-8. See parity.csv and card_parity.csv. No PDF variants were fitted; no performance or coverage verdict, no cloud or production change.

Likely explanation, not isolated experimentally: blend_scores anchors the history start to the earliest evaluation date; jump_card_state computes the start for the individual card date. Next: test identical windows on this field before proposing a card-faithful research reference; retain the historical regression separately. Do not relax the gate.

Offline reproduction from repository root (use an unused output path):

```powershell
& $R scripts/batch2_reference.R outputs/experiments/batch2-speed-reference-repro
& $R scripts/batch2_card_gate.R outputs/experiments/batch2-speed-reference-repro
```

The second command is expected to exit nonzero for the frozen inputs. The paired differences above are between two baseline paths, not evidence for or against inrun speed.
