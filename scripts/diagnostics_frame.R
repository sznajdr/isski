# scripts/diagnostics_frame.R — point-in-time diagnostic frame (2026-11-28 session).
#
# Purpose: one row per ranked finisher per WC race over seasons 2020-2026
# (dev 2020/2021/2022/2026 + fit 2025 + confirmation 2023/2024), assembling
# everything the production model knew strictly before the race (Elo scores,
# jump-model state, blend z-scores, analytic win/H2H probabilities) plus the
# race outcome and previous/next-race context. Backtest config is untouched.
#
# Method (existing machinery only, no new model code):
#   - Elo side: collect_all_scores(..., seasons = 2020:2026) — per-season
#     point-in-time replays, the exact code path that wrote
#     outputs/backtest/20261127-1431/scores.rds.
#   - Jump side: one run_jump_model replay per gender anchored at the EARLIEST
#     target date (the 2026-11-27 bug pattern), a hook capturing the full
#     jump_state_table per race date (form decayed to the date), the same
#     window blend_scores uses.
#   - Blend: blend_field per race with production a (M 0.25 / W 0.50) and the
#     judged betas; analytic PL metrics (no simulations).
#
# Sanity gate (hard, runs before anything is written): dev-season rows must
# reproduce outputs/backtest/20261127-1431 — Elo score columns vs scores.rds
# (expected exact), blend win_ll/h2h_ll/win_brier/h2h_acc vs the "blend" rows
# of summary.csv (rounded to 4 dp there, so tolerance 1e-4). A gate failure
# stops the script.
#
# Outputs:
#   scratch/diagnostics/frame.rds       full frame (ignored)
#   scratch/diagnostics/jumps_M.rds    per-gender jump rows (ignored)
#   scratch/diagnostics/jumps_W.rds
#   scratch/diagnostics/frame_meta.rds  provenance (ignored)
#   outputs/diagnostics/frame_dictionary.csv   tracked column dictionary
#
# Usage: Rscript scripts/diagnostics_frame.R   (from the repo root)

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config()
p <- load_processed()
res <- p$results; races <- p$races

ref_stamp <- "20261127-1431"
ref_dir <- path_in("outputs", "backtest", ref_stamp)
dev_seasons <- unlist(cfg$backtest$seasons)          # 2020 2021 2022 2025 2026
conf_seasons <- c(2023, 2024)
all_seasons <- sort(unique(c(dev_seasons, conf_seasons)))
genders <- unlist(cfg$backtest$genders)
cc <- cfg$predict$coherent
bcfg <- cfg$predict$blend

log_msg(sprintf("frame: dev seasons %s, confirmation %s; config_hash(elo,predict,backtest,jump)=%s",
                paste(dev_seasons, collapse = ","),
                paste(conf_seasons, collapse = ","),
                config_hash(cfg[c("elo", "predict", "backtest", "jump")])))
if (!dir.exists(ref_dir)) stop("reference backtest outputs/backtest/", ref_stamp, " missing", call. = FALSE)

# ---------------------------------------------------------------------------
# 1. Elo side: point-in-time scores over all 7 seasons
# ---------------------------------------------------------------------------
scores <- collect_all_scores(p, cfg, seasons = all_seasons)
if (is.null(scores) || !nrow(scores)) stop("no evaluable races", call. = FALSE)
frame <- scores
frame$split <- ifelse(frame$season == cfg$backtest$fit_season, "fit",
                ifelse(frame$season %in% conf_seasons, "confirmation", "dev"))

# ---------------------------------------------------------------------------
# 2. Jump side: full state table per race date, per gender
# ---------------------------------------------------------------------------
z1_map <- list(); jump_rows_saved <- list()
for (g in genders) {
  sc <- scores[scores$gender == g, , drop = FALSE]
  dates <- sort(unique(sc$date))
  jcfg <- jump_config(cfg$jump, gender = g)
  j <- jump_rows_for(p, g, jcfg, as_of = max(dates) + 1,
                     start = jump_window_start(min(dates), jcfg))
  jump_rows_saved[[g]] <- j
  z1 <- j[j$round == 1, , drop = FALSE]
  z1_map[[g]] <- setNames(z1$z, paste(z1$race_id, z1$fis_code))

  collected <- list()
  if (nrow(j)) {
    hook <- function(d, tab) {
      tr <- sc[sc$date == d, , drop = FALSE]
      for (rid in unique(tr$race_id)) {
        i <- tr$race_id == rid
        fc <- tr$fis_code[i]
        ht <- tr$hill_type[i][1]
        par <- jump_params(tab, fc, ht)
        mi <- match(fc, tab$fis_code)
        collected[[length(collected) + 1]] <<- data.frame(
          race_id = rid, fis_code = fc,
          jump_mu = par$mu, jump_form = par$form, jump_hill_off = par$hill,
          jump_mean = par$mean, jump_sigma = par$sigma, jump_rated = par$rated,
          n_mu = ifelse(is.na(mi), 0L, tab$n_mu[mi]),
          n_sigma = ifelse(is.na(mi), 0L, tab$n_sigma[mi]),
          hill_normal = ifelse(is.na(mi), 0, tab$hill_normal[mi]),
          hill_large = ifelse(is.na(mi), 0, tab$hill_large[mi]),
          hill_flying = ifelse(is.na(mi), 0, tab$hill_flying[mi]),
          days_since_last_jump = ifelse(is.na(mi), NA_real_, as.numeric(d - tab$last_jump[mi])),
          stringsAsFactors = FALSE)
      }
    }
    run_jump_model(j, jcfg, hook = hook, hook_dates = dates)
    jf <- do.call(rbind, collected)
  } else {
    # mirror blend_scores' empty-window fallback: prior jump_mean = 0
    jf <- data.frame(race_id = sc$race_id, fis_code = sc$fis_code,
                     jump_mu = 0, jump_form = 0, jump_hill_off = 0, jump_mean = 0,
                     jump_sigma = 1, jump_rated = FALSE, n_mu = 0L, n_sigma = 0L,
                     hill_normal = 0, hill_large = 0, hill_flying = 0,
                     days_since_last_jump = NA_real_, stringsAsFactors = FALSE)
  }
  log_msg(sprintf("frame: jump state captured for %s, %d athlete-race rows over %d races",
                  g, nrow(jf), length(unique(jf$race_id))))
  assign(paste0("jf_", g), jf)
}

# ---------------------------------------------------------------------------
# 3. Blend z-scores with production weights + analytic PL metrics
# ---------------------------------------------------------------------------
parts <- list()
for (g in genders) {
  sc <- scores[scores$gender == g, , drop = FALSE]
  jf <- get(paste0("jf_", g))
  m <- merge(sc, jf, by = c("race_id", "fis_code"), sort = FALSE)
  if (nrow(m) != nrow(sc)) stop("jump state merge lost rows for gender ", g, call. = FALSE)
  prod_col <- c(pred_rating = "s_legacy", composite = "s_composite",
                elo_race = "s_elo_race")[[per_gender(cc$score, g)]]
  a <- per_gender(bcfg$a, g)
  m$.row <- seq_len(nrow(m))
  zz <- do.call(rbind, lapply(split(m, m$race_id), function(d) {
    bf <- blend_field(d[[prod_col]], d$jump_mean, a)
    data.frame(.row = d$.row, z_prod = bf$z_prod, z_jump = bf$z_jump)
  }))
  zz <- zz[order(zz$.row), , drop = FALSE]
  m$z_prod <- zz$z_prod; m$z_jump <- zz$z_jump; m$.row <- NULL
  m$s_blend <- a * m$z_prod + (1 - a) * m$z_jump
  m$a <- a
  m$prod_col <- prod_col

  m$win_ll <- NA_real_; m$win_brier <- NA_real_
  m$h2h_ll <- NA_real_; m$h2h_acc <- NA_real_
  bw <- per_gender(bcfg$beta_win, g); bh <- per_gender(bcfg$beta_h2h, g)
  for (rid in unique(m$race_id)) {
    i <- m$race_id == rid
    d <- m[i, , drop = FALSE]
    mm <- race_metrics(d$s_blend, d$rank, bw, bh, n_sims = 0)
    m$win_ll[i] <- unname(mm["win_ll"]); m$win_brier[i] <- unname(mm["win_brier"])
    m$h2h_ll[i] <- unname(mm["h2h_ll"]); m$h2h_acc[i] <- unname(mm["h2h_acc"])
  }
  m$beta_win <- bw; m$beta_h2h <- bh
  parts[[g]] <- m
}
frame <- do.call(rbind, parts)
frame$split <- ifelse(frame$season == cfg$backtest$fit_season, "fit",
                ifelse(frame$season %in% conf_seasons, "confirmation", "dev"))
fs_tab <- table(frame$race_id)
frame$field_size <- as.integer(fs_tab[as.character(frame$race_id)])

# ---------------------------------------------------------------------------
# 4. Context: outcome, previous/next WC race, same-weekend qualification
#    prev/next are over ALL WC non-qual races with results for that gender
#    (not just eval races), so absences and small-field races count.
# ---------------------------------------------------------------------------
pts2_map <- setNames(res$pts2, paste(res$race_id, res$fis_code))
has_final <- tapply(!is.na(res$pts2), res$race_id, any)

# safe lookup in a named numeric vector: NA instead of an out-of-bounds error
zlook <- function(zm, k) {
  if (is.na(k)) return(NA_real_)
  i <- match(k, names(zm))
  if (is.na(i)) NA_real_ else unname(zm[i])
}

ctx_cols <- c("outcome_z1", "made_final", "missed_final", "race_has_final",
              "days_since_prev_race", "prev_race_id", "prev_rank", "prev_z1",
              "prev_made_final", "prev_missed_final", "same_weekend_prev",
              "weekend_qual_race_id", "weekend_qual_z",
              "next_race_id", "next_days", "next_rank", "next_z1",
              "next_made_final", "next_missed_final")
for (nm in ctx_cols) frame[[nm]] <- switch(nm,
  outcome_z1 = NA_real_, days_since_prev_race = NA_real_, prev_rank = NA_real_,
  prev_z1 = NA_real_, weekend_qual_z = NA_real_, next_days = NA_real_,
  next_rank = NA_real_, next_z1 = NA_real_,
  if (nm %in% c("prev_race_id", "weekend_qual_race_id", "next_race_id")) NA_character_ else NA)

for (g in genders) {
  idx <- which(frame$gender == g)
  n_g <- length(idx)
  sc_g <- frame[idx, , drop = FALSE]
  zm <- z1_map[[g]]

  wcg <- races[races$gender == g & races$category == "World Cup" & !races$is_qual &
                 races$has_results & !races$cancelled,
               c("race_id", "date", "venue"), drop = FALSE]
  rg <- res[res$race_id %in% wcg$race_id & !is.na(res$rank),
            c("race_id", "fis_code", "rank", "pts2"), drop = FALSE]
  rg <- merge(rg, wcg, by = "race_id", sort = FALSE)
  rg <- rg[order(rg$date, rg$race_id, method = "radix"), , drop = FALSE]
  ath <- split(rg[, c("date", "race_id", "rank", "pts2")], rg$fis_code)

  qg <- races[races$gender == g & races$is_qual & races$has_results & !races$cancelled,
              c("race_id", "date", "venue"), drop = FALSE]
  rid_g <- unique(sc_g$race_id)
  qual_pick <- setNames(vapply(rid_g, function(rid) {
    d <- sc_g$date[sc_g$race_id == rid][1]; v <- sc_g$venue[sc_g$race_id == rid][1]
    kk <- which(qg$venue == v & qg$date < d & qg$date >= d - 2)
    if (!length(kk)) NA_character_ else as.character(qg$race_id[kk[which.max(qg$date[kk])]])
  }, character(1)), rid_g)

  V <- vector("list", length(ctx_cols)); names(V) <- ctx_cols
  num_cols <- c("outcome_z1", "days_since_prev_race", "prev_rank", "prev_z1",
                "weekend_qual_z", "next_days", "next_rank", "next_z1")
  chr_cols <- c("prev_race_id", "weekend_qual_race_id", "next_race_id")
  log_cols <- setdiff(ctx_cols, c(num_cols, chr_cols))
  for (nm in num_cols) V[[nm]] <- rep(NA_real_, n_g)
  for (nm in chr_cols) V[[nm]] <- rep(NA_character_, n_g)
  for (nm in log_cols) V[[nm]] <- rep(NA, n_g)

  for (jj in seq_len(n_g)) {
    i <- idx[jj]
    rid <- frame$race_id[i]; A <- frame$fis_code[i]; d <- frame$date[i]
    k <- paste(rid, A)
    V$outcome_z1[jj] <- zlook(zm, k)
    V$made_final[jj] <- !is.na(pts2_map[[k]])
    V$race_has_final[jj] <- isTRUE(has_final[[rid]])
    V$missed_final[jj] <- isTRUE(V$race_has_final[jj]) && is.na(pts2_map[[k]])
    qid <- qual_pick[[rid]]
    if (!is.na(qid)) {
      V$weekend_qual_race_id[jj] <- qid
      kq <- paste(qid, A)
      V$weekend_qual_z[jj] <- zlook(zm, kq)
    }
    h <- ath[[A]]
    if (!is.null(h) && nrow(h)) {
      kprev <- findInterval(d, h$date)
      while (kprev > 0 && h$date[kprev] == d) kprev <- kprev - 1L
      if (kprev > 0) {
        prid <- as.character(h$race_id[kprev])
        V$days_since_prev_race[jj] <- as.numeric(d - h$date[kprev])
        V$prev_race_id[jj] <- prid
        V$prev_rank[jj] <- h$rank[kprev]
        V$prev_made_final[jj] <- !is.na(h$pts2[kprev])
        V$prev_missed_final[jj] <- isTRUE(has_final[[prid]]) && is.na(h$pts2[kprev])
        V$same_weekend_prev[jj] <- as.numeric(d - h$date[kprev]) <= 2
        kp <- paste(prid, A)
        V$prev_z1[jj] <- zlook(zm, kp)
      }
      knext <- kprev + 1L + sum(h$date == d)
      if (knext <= nrow(h)) {
        nrid <- as.character(h$race_id[knext])
        V$next_race_id[jj] <- nrid
        V$next_days[jj] <- as.numeric(h$date[knext] - d)
        V$next_rank[jj] <- h$rank[knext]
        V$next_made_final[jj] <- !is.na(h$pts2[knext])
        V$next_missed_final[jj] <- isTRUE(has_final[[nrid]]) && is.na(h$pts2[knext])
        kn <- paste(nrid, A)
        V$next_z1[jj] <- zlook(zm, kn)
      }
    }
  }
  for (nm in ctx_cols) frame[idx, nm] <- V[[nm]]
  log_msg(sprintf("frame: context built for %s (%d athlete-race rows)", g, n_g))
}

# ---------------------------------------------------------------------------
# 5. Sanity gate vs outputs/backtest/20261127-1431
#    The reference predates the a4b8f2d start-list fix (2026-11-28): 26 cached
#    qualification pages had been parsed as ranked results (rank == bib order,
#    no points) and moved only the OVERALL Elo (qual_in_overall). The current
#    data is the corrected one, so s_elo_overall drifts vs the stale reference
#    by design (measured: up to ~75 Elo in season 2020) — it is reported, not
#    gated. Everything the production blend uses must still be exact.
# ---------------------------------------------------------------------------
ref_scores <- readRDS(file.path(ref_dir, "scores.rds"))
fr_dev <- frame[frame$season %in% dev_seasons, , drop = FALSE]
k1 <- paste(fr_dev$race_id, fr_dev$fis_code)
k2 <- paste(ref_scores$race_id, ref_scores$fis_code)
if (!identical(sort(k1), sort(k2)))
  stop("sanity gate failed: dev-season race/athlete set differs from scores.rds", call. = FALSE)
mo <- match(k1, k2)
cat("== sanity gate 1: production score columns vs scores.rds (dev seasons)\n")
for (col in c("s_legacy", "s_elo_race", "s_composite", "rank")) {
  dd <- max(abs(fr_dev[[col]] - ref_scores[[col]][mo]), na.rm = TRUE)
  cat(sprintf("   %-14s max abs diff %.3g\n", col, dd))
  if (!is.finite(dd) || dd > 1e-8) stop("sanity gate failed on ", col, call. = FALSE)
}
if (!all(fr_dev$rated == ref_scores$rated[mo]))
  stop("sanity gate failed on rated", call. = FALSE)
dd_o <- abs(fr_dev$s_elo_overall - ref_scores$s_elo_overall[mo])
n_drift <- sum(dd_o > 1e-8, na.rm = TRUE)
mx_o <- if (any(is.finite(dd_o))) max(dd_o[is.finite(dd_o)]) else 0
cat(sprintf("   %-14s max abs diff %.3g over %d/%d rows (MEASURED DRIFT: the reference\n",
            "s_elo_overall", mx_o, n_drift, length(dd_o)))
cat("                predates the a4b8f2d start-list fix; s_elo_overall feeds no production blend input)\n")

ref_sum <- utils::read.csv(file.path(ref_dir, "summary.csv"), stringsAsFactors = FALSE)
bl <- ref_sum[ref_sum$model == "blend", , drop = FALSE]
rr <- unique(fr_dev[, c("race_id", "gender", "season", "win_ll", "win_brier", "h2h_ll", "h2h_acc")])
nrace <- table(paste(rr$gender, rr$season))
mine <- aggregate(cbind(win_ll, win_brier, h2h_ll, h2h_acc) ~ gender + season, data = rr, FUN = mean)
cat("== sanity gate 2: blend metrics vs summary.csv blend rows (dev seasons)\n")
gate2 <- TRUE
for (i in seq_len(nrow(bl))) {
  g <- bl$gender[i]; s <- bl$season[i]
  mm_ <- mine[mine$gender == g & mine$season == s, , drop = FALSE]
  n_r <- unname(nrace[paste(g, s)])
  if (!nrow(mm_)) { gate2 <- FALSE; cat(sprintf("   %s %d: MISSING\n", g, s)); next }
  d1 <- abs(mm_$win_ll - bl$win_ll[i]); d2 <- abs(mm_$h2h_ll - bl$h2h_ll[i])
  d3 <- abs(mm_$win_brier - bl$win_brier[i]); d4 <- abs(mm_$h2h_acc - bl$h2h_acc[i])
  cat(sprintf("   %s %d: win_ll %.5f vs %.4f (%.2g)  h2h_ll %.5f vs %.4f (%.2g)  win_brier %.2g  h2h_acc %.2g  races %d vs %d\n",
              g, s, mm_$win_ll, bl$win_ll[i], d1, mm_$h2h_ll, bl$h2h_ll[i], d2, d3, d4, n_r, bl$races[i]))
  if (d1 > 1e-4 || d2 > 1e-4 || d3 > 1e-4 || d4 > 1e-4 || n_r != bl$races[i]) gate2 <- FALSE
}
if (!gate2) stop("sanity gate failed: blend metrics do not reproduce summary.csv", call. = FALSE)
cat("== sanity gate PASSED (Elo exact, blend metrics reproduce summary.csv)\n")

# ---------------------------------------------------------------------------
# 6. Save frame + dictionary
# ---------------------------------------------------------------------------
ensure_dir(path_in("scratch", "diagnostics"))
ensure_dir(path_in("outputs", "diagnostics"))
saveRDS(frame, path_in("scratch", "diagnostics", "frame.rds"))
saveRDS(jump_rows_saved, path_in("scratch", "diagnostics", "jump_rows.rds"))
saveRDS(list(created = Sys.time(), ref = ref_stamp, config_hash = config_hash(cfg[c("elo", "predict", "backtest", "jump")]),
             dev_seasons = dev_seasons, conf_seasons = conf_seasons, genders = genders,
             a = bcfg$a, beta_win = bcfg$beta_win, beta_h2h = bcfg$beta_h2h),
        path_in("scratch", "diagnostics", "frame_meta.rds"))

dict <- rbind(
  data.frame(column = "race_id, date, season, gender, split, venue, hill_type, fis_code",
             description = "race identity from eval_races (WC non-qual, has results, n_ranked >= backtest.min_field, not cancelled); split = fit (2025) / dev (2020,2021,2022,2026) / confirmation (2023,2024)"),
  data.frame(column = "rank, rated", description = "finish rank among ranked finishers (the model's optimistic field, same as every backtest); rated = Elo-rated before the race"),
  data.frame(column = "s_legacy, s_elo_race, s_elo_overall, s_composite",
             description = "point-in-time Elo-based scores (collect_elo_scores; strictly before the race date) in score units"),
  data.frame(column = "jump_mu, jump_form, jump_hill_off, jump_mean, jump_sigma, jump_rated",
             description = "jump-model state as of the race date (form decayed to the date): long-run skill, current form, hill-class offset, their sum (mean), volatility multiplier, state-known flag; z units (jump_mean, jump_sigma)"),
  data.frame(column = "n_mu, n_sigma", description = "number of jumps feeding mu / sigma at the race date (0 if unknown)"),
  data.frame(column = "hill_normal, hill_large, hill_flying", description = "raw per-class hill offsets in the state table, z units (0 if unknown athlete)"),
  data.frame(column = "days_since_last_jump", description = "calendar days from the athlete's last parsed round (any jcfg category) to the race date; NA if unknown"),
  data.frame(column = "z_prod, z_jump, s_blend, a, prod_col, beta_win, beta_h2h",
             description = "within-field standardized production score / jump mean, their production-weighted blend (a: M 0.25, W 0.50; prod_col: M s_composite, W s_legacy), and the PL link betas used"),
  data.frame(column = "win_ll, win_brier, h2h_ll, h2h_acc",
             description = "analytic PL winner log-loss / winner Brier and logistic H2H log-loss / accuracy for this race at the production betas (per-race values, identical on all rows of a race)"),
  data.frame(column = "field_size", description = "number of ranked finishers in the frame field of this race"),
  data.frame(column = "outcome_z1, made_final, missed_final, race_has_final",
             description = "this race's outcome: round-1 robust within-round z of FIS points, made the final round (has round-2 points), missed the final (ranked, no round-2 points, in a race that had one), and whether the race had a final round"),
  data.frame(column = "days_since_prev_race, prev_race_id, prev_rank, prev_z1, prev_made_final, prev_missed_final, same_weekend_prev",
             description = "the athlete's previous WC non-qual race with results (any field size): days back, race id, rank, round-1 z, made/missed final, and whether it was within 2 calendar days"),
  data.frame(column = "weekend_qual_race_id, weekend_qual_z",
             description = "same-weekend qualification (same venue, strictly earlier date, within 2 days): race id and the athlete's round-1 z; NA when none"),
  data.frame(column = "next_race_id, next_days, next_rank, next_z1, next_made_final, next_missed_final",
             description = "the athlete's next WC non-qual race with results: race id, days ahead, rank, round-1 z, made/missed final — the response variable for next-error diagnostics"))
utils::write.csv(dict, path_in("outputs", "diagnostics", "frame_dictionary.csv"), row.names = FALSE)

cat("\n== frame summary\n")
tab <- unique(frame[, c("race_id", "gender", "season", "split")])
print(table(gender = tab$gender, season = tab$season))
cat(sprintf("races %d, athlete-race rows %d, athletes %d\n",
            length(unique(frame$race_id)), nrow(frame), length(unique(frame$fis_code))))
log_msg("frame written to scratch/diagnostics/frame.rds; dictionary to outputs/diagnostics/frame_dictionary.csv")
