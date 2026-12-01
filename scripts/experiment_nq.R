# Non-qualifier (single missed final) experiments. Offline, cached data only.
# Protocol = MODEL_LOG 2026-11-24: divisors fitted on season 2025, judged on held-out 2026.
# Reports the production score per gender (M composite, W pred_rating) plus elo_race,
# and a paired SE of the per-race win log-loss difference vs v2.
# Usage: Rscript scripts/experiment_nq.R   (~6-8 min)
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config(); p <- load_processed()
ln10 <- log(10); grid <- c(150, 200, 250, 300, 350, 400, 500, 600, 800, 1000, 1300, 1600, 2000)
variants <- list(
  v2            = list(),
  w0.50         = list(nq = list(weight = 0.5)),
  w0.25         = list(nq = list(weight = 0.25)),
  w0.00         = list(nq = list(weight = 0)),
  reg_w0.25     = list(nq = list(weight = 0.25, only_if_regular = TRUE)),
  reg_w0.00     = list(nq = list(weight = 0, only_if_regular = TRUE)),
  tie           = list(nq = list(tie_among = TRUE)),
  tie_w0.50     = list(nq = list(weight = 0.5, tie_among = TRUE)),
  cap31         = list(nq = list(form_rank_cap = 31)),
  reg_w0.25_cap = list(nq = list(weight = 0.25, only_if_regular = TRUE, form_rank_cap = 31))
)
prod_score <- c(M = "s_composite", W = "s_legacy")
rows <- list(); per_race <- list()
for (vn in names(variants)) {
  c2 <- cfg; c2$elo <- utils::modifyList(c2$elo, variants[[vn]])
  s <- suppressMessages(collect_all_scores(p, c2))
  for (g in c("M", "W")) for (col in unique(c(prod_score[[g]], "s_elo_race"))) {
    fit <- s[s$gender == g & s$season == 2025, ]; ev <- s[s$gender == g & s$season == 2026, ]
    f <- fit_beta(fit, col, ln10 / grid)
    dw <- grid[which.min(f$win_ll)]; dh <- grid[which.min(f$h2h_ll)]
    m <- evaluate_scores(ev, col, ln10 / dw, ln10 / dh)
    rows[[length(rows) + 1]] <- data.frame(variant = vn, gender = g, score = col, prod = col == prod_score[[g]],
      D_win = dw, D_h2h = dh, win_ll = mean(m$win_ll), win_brier = mean(m$win_brier),
      h2h_ll = mean(m$h2h_ll), h2h_acc = mean(m$h2h_acc), n = nrow(m))
    per_race[[paste(vn, g, col)]] <- data.frame(variant = vn, gender = g, score = col, race_id = m$race_id,
                                                win_ll = m$win_ll, h2h_ll = m$h2h_ll)
  }
  cat(vn, "done\n")
}
r <- do.call(rbind, rows)
pr <- do.call(rbind, per_race)
# paired difference vs v2 (same gender/score), per race
r$d_win_ll <- NA_real_; r$se_win <- NA_real_; r$d_h2h_ll <- NA_real_; r$se_h2h <- NA_real_
for (i in seq_len(nrow(r))) {
  a <- pr[pr$variant == r$variant[i] & pr$gender == r$gender[i] & pr$score == r$score[i], ]
  b <- pr[pr$variant == "v2" & pr$gender == r$gender[i] & pr$score == r$score[i], ]
  b <- b[match(a$race_id, b$race_id), ]
  d <- a$win_ll - b$win_ll; h <- a$h2h_ll - b$h2h_ll
  r$d_win_ll[i] <- mean(d); r$se_win[i] <- sd(d) / sqrt(length(d))
  r$d_h2h_ll[i] <- mean(h); r$se_h2h[i] <- sd(h) / sqrt(length(h))
}
num <- c("win_ll", "win_brier", "h2h_ll", "h2h_acc", "d_win_ll", "se_win", "d_h2h_ll", "se_h2h")
r[num] <- lapply(r[num], round, 4)
dir.create("outputs/experiments", showWarnings = FALSE, recursive = TRUE)
out <- sprintf("outputs/experiments/nq_%s.csv", format(Sys.Date(), "%Y%m%d"))
write.csv(r, out, row.names = FALSE)
for (g in c("M", "W")) for (pp in c(TRUE, FALSE)) {
  cat(sprintf("\n== %s, %s score (held-out 2026; d_* = variant - v2, negative = better)\n", g, if (pp) "production" else "elo_race"))
  x <- r[r$gender == g & r$prod == pp, c("variant", "D_win", "D_h2h", "win_ll", "h2h_ll", "h2h_acc", "d_win_ll", "se_win", "d_h2h_ll", "se_h2h")]
  print(x[order(x$win_ll + x$h2h_ll), ], row.names = FALSE)
}
cat("\nwritten", out, "\n")
