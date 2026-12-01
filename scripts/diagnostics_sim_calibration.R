# scripts/diagnostics_sim_calibration.R — Tier-2 D6 (gated on Tier-1 signal,
# 2026-11-28 session): simulation calibration of the production jump model.
#
# Tier-1 justification (measured): hot-streak over-expectation (strong3 residual
# -0.67 dev / -0.61 conf M) and sigma compression (|resid|/sigma ~0.99 at low
# sigma vs ~0.67 at high) both question jump_sim's probability calibration.
# This script measures, per race, jump_sim's Final%/win/top-10 probabilities vs
# realized outcomes, by history group (n_mu bucket), gender and split; the
# t4-tail assumption vs the empirical residual quantiles; and sigma clamp hits.
#
# Outputs: outputs/diagnostics/d6_sim_calibration.csv (tracked),
#           outputs/diagnostics/d6_tails.csv (tracked).
#
# Usage: Rscript scripts/diagnostics_sim_calibration.R   (from the repo root)

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config()
frame <- readRDS(path_in("scratch", "diagnostics", "frame.rds"))
jcfg <- jump_config(cfg$jump)

frame$cur_resid <- frame$outcome_z1 - frame$z_jump
frame$nmu_bucket <- cut(frame$n_mu, c(-1, 0, 10, 30, Inf), labels = c("0", "1-10", "11-30", ">30"))

cat(sprintf("sigma clamp hits (state table): at min %.1f%%, at max %.1f%% of rated rows\n",
            100 * mean(frame$jump_sigma[frame$jump_rated] <= jcfg$sigma_min + 1e-9),
            100 * mean(frame$jump_sigma[frame$jump_rated] >= jcfg$sigma_max - 1e-9)))

# ---------------------------------------------------------------------------
# 1. jump_sim calibration per race (Final%, win, top-10)
# ---------------------------------------------------------------------------
rows <- list()
race_ids <- unique(frame$race_id)
pb <- 0L
for (rid in race_ids) {
  d <- frame[frame$race_id == rid, , drop = FALSE]
  pr <- jump_sim(d$jump_mean, d$jump_sigma, n_rounds = 2, cut_size = jcfg$cut_size,
                 round2_dispersion = jcfg$round2_dispersion, nu = jcfg$nu,
                 n_sims = 3000, seed = as.numeric(d$date[1]) + (jcfg$seed %||% 1))
  rows[[length(rows) + 1]] <- data.frame(
    race_id = rid, gender = d$gender[1], season = d$season[1], split = d$split[1],
    fis_code = d$fis_code, nmu_bucket = d$nmu_bucket,
    p_final = pr$makes_final, p_win = pr$win, p_top10 = pr$top10,
    made_final = d$made_final, won = d$rank == 1, top10 = d$rank <= 10)
  pb <- pb + 1L
  if (pb %% 50 == 0) cat(sprintf("sim calibration: %d/%d races\n", pb, length(race_ids)))
}
cal <- do.call(rbind, rows)
saveRDS(cal, path_in("scratch", "diagnostics", "battery_rows", "d6_sim_rows.rds"))

tab <- do.call(rbind, lapply(c("all", "0", "1-10", "11-30", ">30"), function(L) {
  do.call(rbind, lapply(c("dev", "confirmation"), function(sp) {
    do.call(rbind, lapply(c("M", "W"), function(g) {
      d <- cal[cal$split == sp & cal$gender == g, , drop = FALSE]
      if (L != "all") d <- d[!is.na(d$nmu_bucket) & d$nmu_bucket == L, , drop = FALSE]
      if (nrow(d) < 40) return(NULL)
      data.frame(split = sp, gender = g, nmu_bucket = L, n_rows = nrow(d),
                 p_final_pred = mean(d$p_final), p_final_obs = mean(d$made_final),
                 final_brier = mean((d$p_final - d$made_final)^2),
                 p_win_pred = mean(d$p_win), p_win_obs = mean(d$won),
                 p_top10_pred = mean(d$p_top10), p_top10_obs = mean(d$top10))
    }))
  }))
}))
report <- function(t, f) {
  utils::write.csv(t, path_in("outputs", "diagnostics", f), row.names = FALSE)
  cat("\n==", f, "\n"); print(t, row.names = FALSE)
}
report(as.data.frame(tab), "d6_sim_calibration.csv")

# ---------------------------------------------------------------------------
# 2. t4 tail assumption vs empirical standardized residuals (no sims needed)
# ---------------------------------------------------------------------------
e <- frame$cur_resid[frame$jump_rated] / frame$jump_sigma[frame$jump_rated]
e <- e[is.finite(e)]
qs <- c(0.01, 0.05, 0.25, 0.5, 0.75, 0.95, 0.99)
emp <- quantile(e, qs, na.rm = TRUE, names = FALSE)
# unit-variance t4: X = t4 / sqrt(2); the model's e is exactly unit-variance t4
# if the assumption holds
thy <- stats::qt(qs, df = jcfg$nu) / sqrt(jcfg$nu / (jcfg$nu - 2))
tails <- data.frame(quantile = qs, empirical = emp, t4_theory = thy,
                    ratio = emp / thy)
report(tails, "d6_tails.csv")
cat(sprintf("residual 4th moment: empirical %.2f (t4 has no finite 4th moment; the\n",
            mean(e^4, na.rm = TRUE)))
cat("within-round kurtosis ~4.5 that motivated nu=4 was measured on raw z, 2026-11-26)\n")

cat("\nD6 done.\n")
