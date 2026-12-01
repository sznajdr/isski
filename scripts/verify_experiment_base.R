# scripts/verify_experiment_base.R — prove a gate's production variant IS production.
#
# Why: scripts/experiment_runner.R builds its B0 as the PRE-batch-1 reference, so a
# gate that pairs "production + change" (`simpler: P`) against "production alone"
# (`P`) is only valid if P really carries today's mechanisms. Comparing P's refitted
# betas with the config betas does NOT prove that (the runner refits betas on the fit
# season by design); comparing its per-race log-losses with the production path does.
#
# The check: run the PRODUCTION path (blend_scores with jump_config(cfg$jump, gender))
# at P's own refitted betas, and require every per-race win_ll / h2h_ll to match the
# variant's per-race table. Any mechanism difference in the jump state, the blend
# weight or the intraday plan moves at least one race by more than 1e-9.
#
# Usage (repo root):
#   Rscript scripts/verify_experiment_base.R outputs/experiments/<run> [P]
#
# Offline. Read-only: nothing is written outside stdout.

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)

TOL <- 1e-9
args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) stop("usage: verify_experiment_base.R <run dir> [variant id]", call. = FALSE)
run_dir <- args[1]
want_id <- if (length(args) >= 2L && nzchar(args[2])) args[2] else "P"
if (!dir.exists(run_dir)) stop("no such run dir: ", run_dir, call. = FALSE)

cfg <- load_config(); p <- load_processed()
bcfg <- blend_config(cfg$predict$blend)

# Same Elo scores the runner used: the scratch cache it wrote for fit+dev seasons.
elo <- list.files(path_in("scratch", "experiments"), pattern = "^elo_scores_.*\\.rds$", full.names = TRUE)
scores <- NULL
for (e in elo) {
  s <- readRDS(e)
  if (all(c(2020:2022, 2025, 2026) %in% s$season) && !any(s$season %in% c(2023, 2024))) { scores <- s; break }
}
if (is.null(scores)) scores <- collect_all_scores(p, cfg)

for (g in c("M", "W")) {
  sm <- utils::read.csv(file.path(run_dir, sprintf("summary_%s.csv", g)), stringsAsFactors = FALSE)
  row <- sm[sm$variant == want_id, , drop = FALSE]
  if (!nrow(row)) stop(sprintf("%s: no variant %s in summary_%s.csv", g, want_id, g), call. = FALSE)
  beta <- c(beta_win = row$beta_win[1], beta_h2h = row$beta_h2h[1])
  prod_col <- c(pred_rating = "s_legacy", composite = "s_composite",
                elo_race = "s_elo_race")[[per_gender(cfg$predict$coherent$score, g)]]
  jcfg <- jump_config(cfg$jump, gender = g)      # production mechanisms, resolved per gender
  m <- blend_scores(p, cfg, scores, g, prod_col, per_gender(bcfg$a, g), bcfg, jcfg)
  ev <- evaluate_scores(m, "s_blend", beta[["beta_win"]], beta[["beta_h2h"]])
  ref <- utils::read.csv(file.path(run_dir, sprintf("per_race_%s.csv", want_id)), stringsAsFactors = FALSE)
  ref <- ref[ref$gender == g, , drop = FALSE]
  i <- match(as.character(ref$race_id), as.character(ev$race_id))
  if (anyNA(i)) stop(sprintf("%s: %d races of %s are missing from the production path",
                             g, sum(is.na(i)), want_id), call. = FALSE)
  dw <- max(abs(ev$win_ll[i] - ref$win_ll)); dh <- max(abs(ev$h2h_ll[i] - ref$h2h_ll))
  cat(sprintf("%s %s (betas %.2f/%.2f): %d races, max |d win_ll| %.2g, max |d h2h_ll| %.2g\n",
              g, want_id, beta[["beta_win"]], beta[["beta_h2h"]], nrow(ref), dw, dh))
  if (dw > TOL || dh > TOL)
    stop(sprintf("%s: production path does not reproduce %s — the variant is not production", g, want_id),
         call. = FALSE)
}
cat(sprintf("VERIFIED: %s reproduces the production path (tolerance %g)\n", want_id, TOL))
