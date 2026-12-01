# One-off check (2026-11-29): the PRODUCTION blend path (blend_scores with the
# current config: M run_gamma 0.5 + COC offset 1.6, W unchanged) reproduces the
# experiment-runner C13g (M) / B0 (W) per-race metrics. Offline.
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config(); p <- load_processed()
run_dir <- commandArgs(trailingOnly = TRUE)[1]
elo <- list.files("scratch/experiments", pattern = "^elo_scores_.*\\.rds$", full.names = TRUE)
scores <- NULL
for (e in elo) { s <- readRDS(e); if (all(c(2020:2022, 2025, 2026) %in% s$season) && !any(s$season %in% c(2023, 2024))) { scores <- s; break } }
if (is.null(scores)) scores <- collect_all_scores(p, cfg)
bcfg <- blend_config(cfg$predict$blend)
want <- c(M = "C13g", W = "B0")
for (g in c("M", "W")) {
  jcfg <- jump_config(cfg$jump, gender = g)
  prod_col <- c(pred_rating = "s_legacy", composite = "s_composite", elo_race = "s_elo_race")[[per_gender(cfg$predict$coherent$score, g)]]
  m <- blend_scores(p, cfg, scores, g, prod_col, per_gender(bcfg$a, g), bcfg, jcfg)
  ev <- evaluate_scores(m, "s_blend", per_gender(bcfg$beta_win, g), per_gender(bcfg$beta_h2h, g))
  ref <- utils::read.csv(file.path(run_dir, sprintf("per_race_%s.csv", want[[g]])), stringsAsFactors = FALSE)
  ref <- ref[ref$gender == g, ]
  i <- match(as.character(ref$race_id), ev$race_id)
  dw <- max(abs(ev$win_ll[i] - ref$win_ll)); dh <- max(abs(ev$h2h_ll[i] - ref$h2h_ll))
  cat(sprintf("%s vs %s: %d races, max |d win_ll| %.2g, max |d h2h_ll| %.2g\n", g, want[[g]], nrow(ref), dw, dh))
  if (anyNA(i) || dw > 1e-9 || dh > 1e-9) stop("production path does not reproduce ", want[[g]], call. = FALSE)
}
cat("VERIFIED: production config reproduces the experiment numbers\n")
