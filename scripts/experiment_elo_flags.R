# Offline Elo-flag experiments on cached data. One variant changed at a time vs v2.
# Fit divisors on 2025, evaluate on 2026 (held out), per gender.
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config(); p <- load_processed()
ln10 <- log(10); grid <- c(150, 200, 250, 300, 350, 400, 500, 600, 800, 1000, 1300, 1600, 2000)
variants <- list(
  v2 = list(),
  kexp_075 = list(k_field_exponent = 0.75),
  kexp_100 = list(k_field_exponent = 1.0),
  kexp_100_k64 = list(k_field_exponent = 1.0, base_k = 64),
  kexp_100_k128 = list(k_field_exponent = 1.0, base_k = 128),
  no_qual_overall = list(qual_in_overall = FALSE),
  no_streak = list(streak = list(enabled = FALSE)),
  simultaneous = list(update_mode = "simultaneous"),
  lookback2 = "lookback2"
)
rows <- list()
for (vn in names(variants)) {
  c2 <- cfg
  v <- variants[[vn]]
  if (identical(v, "lookback2")) c2$elo$lookback_seasons <- 2 else c2$elo <- utils::modifyList(c2$elo, v)
  t0 <- Sys.time()
  s <- collect_all_scores(p, c2)
  for (g in c("M", "W")) for (col in c("s_composite", "s_legacy", "s_elo_race")) {
    fit <- s[s$gender == g & s$season == 2025, ]; ev <- s[s$gender == g & s$season == 2026, ]
    f <- fit_beta(fit, col, ln10 / grid)
    dw <- grid[which.min(f$win_ll)]; dh <- grid[which.min(f$h2h_ll)]
    m <- evaluate_scores(ev, col, ln10 / dw, ln10 / dh)
    rows[[length(rows) + 1]] <- data.frame(variant = vn, gender = g, score = col, D_win = dw, D_h2h = dh,
      win_ll = mean(m$win_ll), h2h_ll = mean(m$h2h_ll), h2h_acc = mean(m$h2h_acc), n = nrow(m))
  }
  cat(vn, "done in", round(as.numeric(Sys.time() - t0, units = "secs")), "s\n")
}
r <- do.call(rbind, rows); r[, c("win_ll", "h2h_ll", "h2h_acc")] <- round(r[, c("win_ll", "h2h_ll", "h2h_acc")], 4)
dir.create("outputs/experiments", showWarnings = FALSE, recursive = TRUE)
write.csv(r, "outputs/experiments/elo_flags_20261124.csv", row.names = FALSE)
for (g in c("M", "W")) { cat("\n==", g, "(held-out 2026)\n"); x <- r[r$gender == g, ]; print(x[order(x$win_ll + x$h2h_ll), ], row.names = FALSE) }
