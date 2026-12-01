# PDF diagnostics B1-B3 — pre-registered stop rules and outcomes

Stop rules were fixed before any result was seen (see the module docstring of
`scripts/pdfdiag/diagnose.py`). A stop means the mechanism does not justify a model
experiment; it is not evidence against the PDF data as a record.

## DEV

| diagnostic | gender | statistic | value | rule | outcome |
|---|---|---|---|---|---|
| B1 composition | M | Wald p (equal coefficients) | 0.0003 | stop if > 0.05 | continue |
| B2 reliability | M | e x comp_abs coef (t) | -0.031 (-2.11) | stop if \|coef\| < 0.1 or \|t\| < 2 | STOP |
| B3 speed | M | speed_z (level) coef (t) | +0.044 (2.97) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |
| B3 speed | M | speed_dev (own norm) coef (t) | +0.001 (0.03) | stop if \|coef\| < 0.05 and \|t\| < 2 | STOP |
| B3 speed | M | eff_z (speed->distance) coef (t) | +0.068 (4.01) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |
| B1 composition | W | Wald p (equal coefficients) | 0.9497 | stop if > 0.05 | STOP |
| B2 reliability | W | e x comp_abs coef (t) | -0.056 (-2.72) | stop if \|coef\| < 0.1 or \|t\| < 2 | STOP |
| B3 speed | W | speed_z (level) coef (t) | +0.045 (3.26) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |
| B3 speed | W | speed_dev (own norm) coef (t) | +0.002 (0.07) | stop if \|coef\| < 0.05 and \|t\| < 2 | STOP |
| B3 speed | W | eff_z (speed->distance) coef (t) | +0.139 (7.75) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |

## CONF

| diagnostic | gender | statistic | value | rule | outcome |
|---|---|---|---|---|---|
| B1 composition | M | Wald p (equal coefficients) | 0.2454 | stop if > 0.05 | STOP |
| B2 reliability | M | e x comp_abs coef (t) | -0.027 (-1.57) | stop if \|coef\| < 0.1 or \|t\| < 2 | STOP |
| B3 speed | M | speed_z (level) coef (t) | +0.013 (0.69) | stop if \|coef\| < 0.05 and \|t\| < 2 | STOP |
| B3 speed | M | speed_dev (own norm) coef (t) | -0.014 (-0.48) | stop if \|coef\| < 0.05 and \|t\| < 2 | STOP |
| B3 speed | M | eff_z (speed->distance) coef (t) | +0.055 (2.68) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |
| B1 composition | W | Wald p (equal coefficients) | 0.1475 | stop if > 0.05 | STOP |
| B2 reliability | W | e x comp_abs coef (t) | -0.071 (-2.34) | stop if \|coef\| < 0.1 or \|t\| < 2 | STOP |
| B3 speed | W | speed_z (level) coef (t) | +0.042 (2.44) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |
| B3 speed | W | speed_dev (own norm) coef (t) | -0.010 (-0.40) | stop if \|coef\| < 0.05 and \|t\| < 2 | STOP |
| B3 speed | W | eff_z (speed->distance) coef (t) | +0.119 (4.57) | stop if \|coef\| < 0.05 and \|t\| < 2 | continue |

