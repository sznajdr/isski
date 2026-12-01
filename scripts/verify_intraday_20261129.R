# One-off check (2026-11-29, intraday adoption): the PRODUCTION blend path
# (blend_scores, current config: intraday_cutoff on for both genders, config betas)
# reproduces experiment variant I for M (same betas 2.5/1.5) and reports W at the
# kept betas 3/1.75 vs the same path with the cutoff off. Offline.
# Usage: Rscript scripts/verify_intraday_20261129.R outputs/experiments/intraday-131a623a-20261129-023134
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config(); p <- load_processed()
run_dir <- commandArgs(trailingOnly = TRUE)[1]
elo <- list.files("scratch/experiments", pattern = "^elo_scores_.*\\.rds$", full.names = TRUE)
scores <- NULL
for (e in elo) { s <- readRDS(e); if (all(c(2020:2022, 2025, 2026) %in% s$season) && !any(s$season %in% c(2023, 2024))) { scores <- s; break } }
if (is.null(scores)) scores <- collect_all_scores(p, cfg)
bcfg <- blend_config(cfg$predict$blend)
irep <- utils::read.csv(file.path(run_dir, "intraday_targets.csv"), stringsAsFactors = FALSE)
for (g in c("M", "W")) {
  jcfg <- jump_config(cfg$jump, gender = g)
  if (!isTRUE(jcfg$intraday_cutoff)) stop("config: intraday_cutoff is not on for ", g, call. = FALSE)
  pc <- c(pred_rating = "s_legacy", composite = "s_composite", elo_race = "s_elo_race")[[per_gender(cfg$predict$coherent$score, g)]]
  bw <- per_gender(bcfg$beta_win, g); bh <- per_gender(bcfg$beta_h2h, g); a <- per_gender(bcfg$a, g)
  on <- evaluate_scores(blend_scores(p, cfg, scores, g, pc, a, bcfg, jcfg), "s_blend", bw, bh)
  j0 <- jcfg; j0$intraday_cutoff <- FALSE
  off <- evaluate_scores(blend_scores(p, cfg, scores, g, pc, a, bcfg, j0), "s_blend", bw, bh)
  if (g == "M") {
    ref <- utils::read.csv(file.path(run_dir, "per_race_I.csv"), stringsAsFactors = FALSE)
    ref <- ref[ref$gender == g, ]
    i <- match(as.character(ref$race_id), on$race_id)
    dw <- max(abs(on$win_ll[i] - ref$win_ll)); dh <- max(abs(on$h2h_ll[i] - ref$h2h_ll))
    cat(sprintf("M vs experiment I: %d races, max |d win_ll| %.2g, max |d h2h_ll| %.2g\n", nrow(ref), dw, dh))
    if (anyNA(i) || dw > 1e-9 || dh > 1e-9) stop("production path does not reproduce I for M", call. = FALSE)
  }
  m <- merge(on, off, by = "race_id", suffixes = c(".on", ".off"))
  m$season <- scores$season[match(m$race_id, scores$race_id)]
  m$aff <- paste(g, m$race_id) %in% with(irep[irep$rule == "html_then_pdf" & irep$n_candidates > 0, ], paste(gender, race_id))
  for (sp in c("dev", "fit")) for (sub in c("all", "affected")) {
    x <- m[(if (sp == "fit") m$season == 2025 else m$season != 2025) & (sub == "all" | m$aff), ]
    dw <- x$win_ll.on - x$win_ll.off; dh <- x$h2h_ll.on - x$h2h_ll.off
    cat(sprintf("%s %s %-8s betas %.2f/%.2f n=%3d dwin %+.4f (se %.4f) dh2h %+.4f (se %.4f)\n", g, sp, sub, bw, bh,
                nrow(x), mean(dw), stats::sd(dw) / sqrt(nrow(x)), mean(dh), stats::sd(dh) / sqrt(nrow(x))))
  }
}
cat("VERIFIED\n")
