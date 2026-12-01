# scripts/jump_dense_score.R -- dense one-step-ahead scoring of the jump state.
#
# Research only. Nothing here changes a model, config, card or default.
#
# Why: the card-faithful frame measures the under-reaction on the NEXT race's
# round 1 only (one residual per athlete-race, outputs/experiments/pdfdiag-01).
# The same prediction exists for every parsed round, with the model's own
# predictive scale (jump_sigma), so a proper scoring rule over every jump is a
# denser and better-powered instrument than the race-level residual means.
#
# Metrics per gender x season x candidate:
#   nll_per_jump  mean of jump_t_nll(z, loc, scale, nu): the negative log
#                 density of the model's own unit-variance t_nu predictive law
#   d_jump        candidate minus B0, row-weighted (nats/jump; negative = better)
#   d_race        candidate minus B0, equal-race mean, with a t over races
#                 (the repo's paired-delta style: SE over races)
#
# Pre-registered selection (fixed before the first run, 2026-12-01; extended the
# same day for mu forgetting: docs/_20261201_mu_forgetting_run.md §5):
#   candidates  this run's pre-registration: B0 (production) and F010/F020/F040
#               (mu_gain_floor 0.01/0.02/0.04). The 2026-12-01 under-reaction
#               candidates (G125/G150/N7/N5) are NOT re-scored here; their numbers
#               are in outputs/experiments/underreact-01 and were rejected or held
#               (_20261201_underreaction.md §6). No other parameter is touched.
#   scored      World Cup + Qualification rows only (the races the model prices);
#               COC/GP are reported separately, never in the selection.
#   windows     one replay per season, state warmed from jump_window_start of the
#               season's FIRST date. Production uses the window of each card's
#               own date, so a late-season row here carries at most one extra
#               oldest season. Every candidate sees the identical window, so the
#               comparison is like-for-like; the absolute NLL is not a
#               production-exact number and is not reported as one.
#               NOTE: B0 here IS production (base = jump_config(cfg$jump, gender)),
#               unlike scripts/experiment_runner.R, whose B0 is pre-batch-1. So the
#               floor candidates are paired against the production mechanisms.
#   select      fit season 2025 only: lowest d_jump among the candidates with
#               d_jump <= -0.001 and t_race <= -2.
#   judge       pooled dev (2020, 2021, 2022, 2026): d_jump < 0 with
#               t_race <= -2, and d_jump < 0 in at least 3 of the 4 dev seasons.
#               A candidate that passes goes to ONE card-faithful race-level gate
#               run (scripts/experiment_runner.R). 2023/24 stay sealed: this
#               script never reads them.
#   stop        no candidate passes -> no gate run, document and close.
#
# Usage (repo root):
#   Rscript scripts/jump_dense_score.R outputs/experiments/underreact-01 [M|W]

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)

args <- commandArgs(TRUE)
if (!length(args)) stop("usage: jump_dense_score.R <out-dir> [M|W]", call. = FALSE)
out <- args[1]
genders <- if (length(args) >= 2L && nzchar(args[2])) args[2] else c("M", "W")
stopifnot(all(genders %in% c("M", "W")))
if (!dir.exists(out)) dir.create(out, recursive = TRUE)

FIT_SEASON <- 2025L
DEV_SEASONS <- c(2020L, 2021L, 2022L, 2026L)
SCORED_SEASONS <- c(DEV_SEASONS, FIT_SEASON)
SCORE_CATEGORIES <- c("World Cup", "Qualification")
CANDIDATES <- list(
  B0   = list(),
  F010 = list(jump.mu_gain_floor = 0.01),
  F020 = list(jump.mu_gain_floor = 0.02),
  F040 = list(jump.mu_gain_floor = 0.04))
BAR_JUMP <- -0.001     # nats/jump improvement required on the fit season
BAR_T <- -2            # paired t over races

p <- load_processed(); cfg <- load_config()
skill_n0_ref <- jump_config()$skill_n0   # production prior weight, for bind_share below
rows <- list(); t_start <- proc.time()[3]
for (gender in genders) {
  base <- jump_config(cfg$jump, gender = gender)
  for (season in SCORED_SEASONS) {
    season_start <- as.Date(sprintf("%d-07-01", season - 1L))
    season_end <- as.Date(sprintf("%d-07-01", season))
    start <- jump_window_start(season_start, base)
    j <- jump_rows_for(p, gender, base, as_of = season_end, start = start)
    if (!nrow(j)) next
    keep <- j$date >= season_start & j$date < season_end & j$category %in% SCORE_CATEGORIES
    message(sprintf("%s %d: %d jumps in the window, %d scored", gender, season, nrow(j), sum(keep)))
    if (!any(keep)) next
    for (nm in names(CANDIDATES)) {
      jc <- exp_apply_point(CANDIDATES[[nm]], base, NULL)$jcfg
      tr <- attr(run_jump_model(j, jc, trace = TRUE), "trace")
      sel <- keep & is.finite(tr$z) & is.finite(tr$loc) & is.finite(tr$scale)
      rows[[length(rows) + 1L]] <- data.frame(
        gender = gender, season = season, candidate = nm,
        race_id = tr$race_id[sel], fis_code = tr$fis_code[sel], round = tr$round[sel],
        n_jumps = tr$n_jumps[sel],
        nll = jump_t_nll(tr$z[sel], tr$loc[sel], tr$scale[sel], jc$nu),
        e = (tr$z[sel] - tr$loc[sel]) / tr$scale[sel], stringsAsFactors = FALSE)
    }
    rm(j, tr); invisible(gc())
  }
}
d <- do.call(rbind, rows)
write.csv(d, file.path(out, "dense_jumps.csv"), row.names = FALSE)

agg <- stats::aggregate(cbind(nll, e) ~ gender + season + candidate, data = d, FUN = mean)
agg <- agg[order(agg$gender, agg$season, agg$candidate), ]
names(agg)[names(agg) == "nll"] <- "nll_per_jump"
names(agg)[names(agg) == "e"] <- "mean_e"
n_by <- stats::aggregate(nll ~ gender + season + candidate, data = d, FUN = length)
names(n_by)[names(n_by) == "nll"] <- "n_jumps"
agg <- merge(agg, n_by, by = c("gender", "season", "candidate"))
write.csv(agg, file.path(out, "dense_by_season.csv"), row.names = FALSE)

# paired per-race deltas against B0
per_race <- stats::aggregate(nll ~ gender + season + candidate + race_id, data = d, FUN = mean)
b0 <- per_race[per_race$candidate == "B0", c("gender", "season", "race_id", "nll")]
names(b0)[4] <- "nll0"
per_race <- merge(per_race[per_race$candidate != "B0", ], b0, by = c("gender", "season", "race_id"))
per_race$delta <- per_race$nll - per_race$nll0

paired <- function(x, gender, candidate, seasons, label) {
  s <- x[x$gender == gender & x$candidate == candidate & x$season %in% seasons, ]
  if (!nrow(s)) return(NULL)
  dd <- s$delta
  data.frame(gender = gender, candidate = candidate, sample = label, n_races = length(dd),
             d_race = mean(dd), se_race = stats::sd(dd) / sqrt(length(dd)),
             t_race = mean(dd) / (stats::sd(dd) / sqrt(length(dd))), stringsAsFactors = FALSE)
}
summ <- list()
for (gender in genders) {
  for (nm in setdiff(names(CANDIDATES), "B0")) {
    for (lab in list(c("fit", FIT_SEASON), c("dev", DEV_SEASONS))) {
      r <- paired(per_race, gender, nm, lab[-1], lab[1])
      if (!is.null(r)) summ[[length(summ) + 1L]] <- r
    }
  }
}
summ <- do.call(rbind, summ)
# row-weighted d_jump over the same samples
wmean <- function(gender, candidate, seasons) {
  s <- d[d$gender == gender & d$candidate %in% c(candidate, "B0") & d$season %in% seasons, ]
  m <- tapply(s$nll, s$candidate, mean)
  if (!all(c("B0", candidate) %in% names(m))) return(NA_real_)
  unname(m[[candidate]] - m[["B0"]])
}
summ$d_jump <- mapply(function(g, c, lab) {
  wmean(g, c, if (lab == "fit") FIT_SEASON else DEV_SEASONS)
}, summ$gender, summ$candidate, summ$sample)
summ$dev_seasons_better <- mapply(function(g, c) {
  s <- agg[agg$gender == g & agg$season %in% DEV_SEASONS, ]
  cc <- s[s$candidate == c, "nll_per_jump"]; z <- s[s$candidate == "B0", "nll_per_jump"]
  sum(cc < z, na.rm = TRUE)
}, summ$gender, summ$candidate)
summ$passes_fit <- with(summ, !is.na(d_jump) & sample == "fit" &
                          d_jump <= BAR_JUMP & t_race <= BAR_T)
summ$passes_dev <- with(summ, !is.na(d_jump) & sample == "dev" &
                          d_jump < 0 & t_race <= BAR_T & dev_seasons_better >= 3)
summ <- summ[order(summ$gender, summ$sample, summ$d_jump), ]
# Binding share (DESCRIPTIVE, not a bar): the share of scored jumps at which the
# floor actually exceeds the production gain 1/(skill_n0 + n), i.e. how much of the
# scored pool the lever can touch at all. 0 for candidates without a floor.
floor_of <- function(nm) {
  p1 <- CANDIDATES[[nm]]
  if (is.null(p1) || is.null(p1$jump.mu_gain_floor)) 0 else as.numeric(p1$jump.mu_gain_floor)
}
summ$bind_share <- mapply(function(g, c, lab) {
  s <- d[d$gender == g & d$candidate == c &
           d$season %in% (if (lab == "fit") FIT_SEASON else DEV_SEASONS), ]
  f <- floor_of(c)
  if (!is.finite(f) || f <= 0 || !nrow(s)) return(0)
  mean(f > 1 / (skill_n0_ref + s$n_jumps))
}, summ$gender, summ$candidate, summ$sample)
write.csv(summ, file.path(out, "dense_summary.csv"), row.names = FALSE)

# Attribution (DESCRIPTIVE, not the gate): where does a candidate's gain come from?
# Paired per-jump deltas by the model's cumulative jump count. The interaction
# diagnostics said the gap lives at low n_mu; this shows whether the gain does too.
# The join key MUST include `round`: an athlete has up to two jumps per race
# (round 1 + round 2), so (race_id, fis_code) alone pairs a candidate row with the
# OTHER round's baseline and silently misstates every bucket (measured 2026-12-01:
# 26,752 duplicated keys in 116,092 rows; the first version of this table was
# contaminated and its numbers were discarded).
JOIN_KEY <- c("gender", "season", "race_id", "fis_code", "round")
d$bucket <- cut(d$n_jumps, breaks = c(-1, 9, 19, 39, 69, Inf),
                labels = c("0-9", "10-19", "20-39", "40-69", "70+"))
base_j <- d[d$candidate == "B0", c(JOIN_KEY, "nll")]
names(base_j)[length(base_j)] <- "nll0"
cand_j <- merge(d[d$candidate != "B0", c(JOIN_KEY, "candidate", "bucket", "nll")],
                base_j, by = JOIN_KEY)
if (nrow(cand_j) != sum(d$candidate != "B0"))
  stop("attribution join is not one-to-one; a key column is missing", call. = FALSE)
cand_j$delta <- cand_j$nll - cand_j$nll0
cand_j$split <- ifelse(cand_j$season == FIT_SEASON, "fit", "dev")
by_bucket <- stats::aggregate(delta ~ gender + candidate + split + bucket, data = cand_j,
                              FUN = function(x) c(d = mean(x), n = length(x)))
out_b <- data.frame(by_bucket[, 1:4], d_jump = by_bucket$delta[, "d"], n_jumps = by_bucket$delta[, "n"])
write.csv(out_b, file.path(out, "dense_by_bucket.csv"), row.names = FALSE)

meta <- data.frame(
  key = c("created", "seasons_scored", "scored_categories", "fit_season", "dev_seasons",
          "bar_jump", "bar_t", "candidates", "config_hash", "git_head", "window_policy"),
  value = c(format(Sys.time()), paste(SCORED_SEASONS, collapse = ","),
            paste(SCORE_CATEGORIES, collapse = ","), FIT_SEASON,
            paste(DEV_SEASONS, collapse = ","), BAR_JUMP, BAR_T,
            paste(paste(names(CANDIDATES), vapply(CANDIDATES, function(x) if (!length(x)) "production" else
              paste(names(x), unlist(x), sep = "="), ""), sep = ":"), collapse = ";"),
            config_hash(cfg[c("jump")]),
            tryCatch(system2("git", c("rev-parse", "--short", "HEAD"), stdout = TRUE), error = function(e) NA),
            "one replay per season, window = jump_window_start(first date of the season)"),
  stringsAsFactors = FALSE)
write.csv(meta, file.path(out, "dense_meta.csv"), row.names = FALSE)

cat(sprintf("dense score: %.0f s, %d scored jumps -> %s\n",
            proc.time()[3] - t_start, nrow(d), file.path(out, "dense_summary.csv")))
print(summ[, c("gender", "candidate", "sample", "n_races", "d_jump", "d_race", "t_race",
               "dev_seasons_better", "bind_share", "passes_fit", "passes_dev")], row.names = FALSE)
fit <- summ[summ$sample == "fit" & summ$passes_fit, ]
if (nrow(fit)) {
  cat("fit-season candidates that clear the bar:\n")
  print(fit[, c("gender", "candidate", "d_jump", "t_race")], row.names = FALSE)
} else cat("no candidate clears the fit-season bar: do not run the race-level gate\n")
