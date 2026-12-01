# Offline analysis on saved backtest scores: does one PL scale fit both winner and
# H2H markets? Fit D_win and D_h2h separately per gender on 2025, evaluate on 2026.
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
# Usage: Rscript scripts/analysis_split_scale.R [outputs/backtest/<stamp>]
args <- commandArgs(trailingOnly = TRUE)
bt_dir <- if (length(args)) args[1] else tail(sort(list.dirs("outputs/backtest", recursive = FALSE)), 1)
s <- readRDS(file.path(bt_dir, "scores.rds"))
grid <- c(150, 200, 250, 300, 350, 400, 500, 600, 800, 1000, 1300, 1600, 2000)
ln10 <- log(10)
rows <- list()
for (g in c("M", "W")) for (col in c("s_legacy", "s_elo_race", "s_composite")) {
  fit <- s[s$gender == g & s$season == 2025, ]; ev <- s[s$gender == g & s$season == 2026, ]
  f <- fit_beta(fit, col, ln10 / grid)
  dw <- grid[which.min(f$win_ll)]; dh <- grid[which.min(f$h2h_ll)]
  m_single <- evaluate_scores(ev, col, ln10 / grid[which.min(f$total)], ln10 / grid[which.min(f$total)])
  m_split <- evaluate_scores(ev, col, ln10 / dw, ln10 / dh)
  rows[[length(rows) + 1]] <- data.frame(gender = g, score = col, D_single = grid[which.min(f$total)], D_win = dw, D_h2h = dh,
    ev_win_ll_single = mean(m_single$win_ll), ev_h2h_ll_single = mean(m_single$h2h_ll),
    ev_win_ll_split = mean(m_split$win_ll), ev_h2h_ll_split = mean(m_split$h2h_ll), ev_h2h_acc = mean(m_split$h2h_acc))
}
r <- do.call(rbind, rows); r[, 6:10] <- round(r[, 6:10], 4); print(r, row.names = FALSE)
# rough standard error of per-race win log-loss differences (held-out 2026)
for (g in c("M", "W")) {
  ev <- s[s$gender == g & s$season == 2026, ]
  a <- evaluate_scores(ev, "s_composite", ln10 / 300, ln10 / 300)$win_ll
  b <- evaluate_scores(ev, "s_legacy", ln10 / 250, ln10 / 1000)$win_ll
  d <- b - a
  cat(sprintf("%s: legacy - composite win_ll = %.3f +/- %.3f (SE, %d races)\n", g, mean(d), sd(d) / sqrt(length(d)), length(d)))
}
