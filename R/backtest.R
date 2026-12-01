# Walk-forward backtest, settlement scoring and divisor fitting.
#
# For each evaluated race the model only sees results strictly before the race date
# (Elo state captured by a hook before the first race of that date). The field is
# the athletes who were ranked in the race (known starters; DSQ/DNS excluded — a
# small optimistic leak, the same for every model, documented in docs/MODEL.md).
#
# Every model produces a per-athlete "score"; probabilities come from a
# Plackett–Luce model with log-strength = beta * score. Win and H2H probabilities
# are analytic; top-k probabilities are simulated.

LL_FLOOR <- 1e-6

# ---------------------------------------------------------------------------
# Metrics for one race
# ---------------------------------------------------------------------------

pl_win_prob <- function(log_w) { z <- exp(log_w - max(log_w)); z / sum(z) }

pair_logloss <- function(score, rank, beta) {
  n <- length(score)
  if (n < 2) return(c(ll = NA, acc = NA, n = 0))
  d <- outer(score, score, "-") * beta              # d[i,j] = beta*(s_i - s_j)
  p <- 1 / (1 + exp(-d))                             # P(i ahead of j)
  ahead <- outer(rank, rank, "<")
  up <- upper.tri(p)
  pij <- p[up]; y <- ahead[up]
  pij <- pmin(pmax(pij, LL_FLOOR), 1 - LL_FLOOR)
  c(ll = -mean(ifelse(y, log(pij), log(1 - pij))),
    acc = mean(ifelse(pij == 0.5, 0.5, (pij > 0.5) == y)),   # coin-flip ties count half
    n = sum(up))
}

race_metrics <- function(score, rank, beta_race, beta_h2h = beta_race, n_sims = 0, seed = 1) {
  pw <- pl_win_prob(beta_race * score)
  winner <- which(rank == min(rank))[1]
  out <- c(win_ll = -log(max(pw[winner], LL_FLOOR)),
           win_brier = sum((pw - (seq_along(pw) == winner))^2),
           pair_logloss(score, rank, beta_h2h)[c("ll", "acc")])
  names(out)[3:4] <- c("h2h_ll", "h2h_acc")
  if (n_sims > 0) {
    P <- sim_pl(beta_race * score, n_sims, seed, ks = c(3, 10))
    out["top3_brier"] <- mean((P[, "top3"] - (rank <= 3))^2)
    out["top10_brier"] <- mean((P[, "top10"] - (rank <= 10))^2)
  }
  out
}

# rbind for model summary frames whose column sets differ (the jump model reports
# final_brier, the score-link models do not); missing columns become NA.
rbind_fill <- function(rows) {
  if (!length(rows)) return(NULL)
  all_nms <- unique(unlist(lapply(rows, names)))
  rows <- lapply(rows, function(r) {
    for (m in setdiff(all_nms, names(r))) r[[m]] <- rep(NA, nrow(r))
    r[, all_nms, drop = FALSE]
  })
  do.call(rbind, rows)
}

# ---------------------------------------------------------------------------
# Collect point-in-time Elo scores for evaluated races
# ---------------------------------------------------------------------------

eval_races <- function(processed, gender, seasons, cfg) {
  r <- processed$races
  r[r$gender == gender & r$season %in% seasons & r$category == "World Cup" & !r$is_qual &
      r$has_results & !r$cancelled & r$n_ranked >= (cfg$backtest$min_field %||% 20), , drop = FALSE]
}

# Returns a long data.frame: race_id, date, season, gender, venue, hill_type, fis_code,
# rank, plus one column per score (legacy pred_rating, elo_race, composite_rating...).
collect_elo_scores <- function(processed, gender, season, cfg, targets) {
  if (!nrow(targets)) return(NULL)
  ecfg <- elo_config(cfg$elo)
  ecfg$record_history <- FALSE
  last_date <- max(targets$date)
  x <- elo_rows_for(processed, gender, cfg, as_of = last_date + 1)
  x <- x[x$date >= elo_window_start(min(targets$date), cfg), , drop = FALSE]
  res <- processed$results
  pcfg <- cfg$predict
  collected <- list()
  hook <- function(d, snap) {
    tr <- targets[targets$date == d, , drop = FALSE]
    for (k in seq_len(nrow(tr))) {
      rr <- res[res$race_id == tr$race_id[k] & !is.na(res$rank), c("fis_code", "rank")]
      a <- build_prediction_ratings(snap, rr$fis_code, tr$venue[k], "WC", tr$hill_type[k], pcfg,
                                    include_unrated = TRUE, initial_rating = ecfg$initial_rating)
      a <- a[match(rr$fis_code, a$fis_code), , drop = FALSE]
      collected[[length(collected) + 1]] <<- data.frame(
        race_id = tr$race_id[k], date = d, season = tr$season[k], gender = gender, venue = tr$venue[k],
        hill_type = tr$hill_type[k], fis_code = rr$fis_code, rank = rr$rank, rated = a$rated,
        s_legacy = a$pred_rating, s_elo_race = a$elo_race, s_elo_overall = a$elo_overall,
        s_composite = ifelse(is.na(a$composite_rating), ecfg$initial_rating, a$composite_rating),
        stringsAsFactors = FALSE)
    }
  }
  run_elo(x, ecfg, hook = hook, hook_dates = unique(targets$date), progress = FALSE)
  do.call(rbind, collected)
}

collect_all_scores <- function(processed, cfg, genders = unlist(cfg$backtest$genders),
                               seasons = unlist(cfg$backtest$seasons)) {
  out <- list()
  for (g in genders) for (s in seasons) {
    t <- eval_races(processed, g, s, cfg)
    log_msg(sprintf("backtest scores: %s season %d, %d races", g, s, nrow(t)))
    out[[paste(g, s)]] <- collect_elo_scores(processed, g, s, cfg, t)
  }
  do.call(rbind, out)
}

# ---------------------------------------------------------------------------
# Evaluate score columns
# ---------------------------------------------------------------------------

evaluate_scores <- function(scores, col, beta_race, beta_h2h = beta_race, n_sims = 0) {
  by_race <- split(scores, scores$race_id)
  m <- t(vapply(by_race, function(d) {
    s <- d[[col]]
    if (is.null(s)) stop("unknown score column ", col)
    race_metrics(s, d$rank, beta_race, beta_h2h, n_sims = n_sims, seed = as.numeric(d$date[1]))
  }, numeric(if (n_sims > 0) 6 else 4)))
  data.frame(race_id = names(by_race), m, row.names = NULL)
}

summarise_metrics <- function(m, scores) {
  info <- unique(scores[, c("race_id", "season", "gender")])
  m <- merge(m, info, by = "race_id")
  num <- setdiff(names(m), c("race_id", "season", "gender"))
  agg <- stats::aggregate(m[num], by = list(gender = m$gender, season = m$season), FUN = mean, na.rm = TRUE)
  agg$races <- as.vector(table(paste(m$gender, m$season))[paste(agg$gender, agg$season)])
  agg
}

uniform_metrics <- function(scores, n_sims = 0) {
  s <- scores; s$s_uniform <- 0
  evaluate_scores(s, "s_uniform", 1, 1, n_sims)
}

fit_beta <- function(scores, col, grid) {
  res <- t(vapply(grid, function(b) {
    m <- evaluate_scores(scores, col, b, b)
    c(beta = b, win_ll = mean(m$win_ll), h2h_ll = mean(m$h2h_ll))
  }, numeric(3)))
  res <- as.data.frame(res)
  res$total <- res$win_ll + res$h2h_ll
  res
}

# ---------------------------------------------------------------------------
# Jump-level challenger: probabilities come from the format-faithful
# simulation (R/jumpmodel.R), not from a score + PL link.
# ---------------------------------------------------------------------------

# Metrics for one race from simulated probabilities (same names as race_metrics,
# plus final_brier = Brier of P(makes final) when made_final is given).
jump_race_metrics <- function(pr, rank, made_final = NULL) {
  n <- length(rank)
  winner <- which(rank == min(rank))[1]
  pw <- pmax(pr$win, LL_FLOOR)
  out <- c(win_ll = -log(max(pw[winner], LL_FLOOR)),
           win_brier = sum((pr$win - (seq_along(pw) == winner))^2),
           h2h_ll = NA_real_, h2h_acc = NA_real_,
           top3_brier = mean((pr$top3 - (rank <= 3))^2),
           top10_brier = mean((pr$top10 - (rank <= 10))^2))
  ij <- which(upper.tri(pr$P), arr.ind = TRUE)
  ii <- ij[, "row"]; jj <- ij[, "col"]
  pij <- pmin(pmax(pr$P[cbind(ii, jj)], LL_FLOOR), 1 - LL_FLOOR)
  y <- rank[ii] < rank[jj]
  out["h2h_ll"] <- -mean(ifelse(y, log(pij), log(1 - pij)))
  out["h2h_acc"] <- mean(ifelse(pij == 0.5, 0.5, (pij > 0.5) == y))
  if (!is.null(made_final)) out["final_brier"] <- mean((pr$makes_final - made_final)^2)
  out
}

# Per-race metrics for the target races, states point-in-time via the jump
# replay hook (state = jumps strictly before the race date; same discipline as
# collect_elo_scores). Field = ranked finishers, like every other model.
jump_eval_rows <- function(j, jcfg, targets, results, n_sims = 3000, progress = FALSE, processed = NULL) {
  if (!nrow(targets)) return(NULL)
  collected <- list()
  intraday <- NULL
  if (isTRUE(jcfg$intraday_cutoff)) {
    if (is.null(processed)) stop("jump_eval_rows: intraday_cutoff needs `processed`", call. = FALSE)
    intraday <- jump_intraday_plan(targets, processed, jcfg)
  }
  hook <- function(d, tab, rid = NULL) {
    tr <- targets[as.Date(targets$date) == as.Date(d), , drop = FALSE]
    if (!is.null(rid)) tr <- tr[as.character(tr$race_id) == rid, , drop = FALSE]
    for (k in seq_len(nrow(tr))) {
      rr <- results[results$race_id == tr$race_id[k] & !is.na(results$rank),
                    c("fis_code", "rank", "pts2"), drop = FALSE]
      rr <- rr[order(rr$rank, method = "radix"), , drop = FALSE]
      par <- jump_params(tab, rr$fis_code, tr$hill_type[k])
      pr <- jump_sim(par$mean, par$sigma, n_rounds = 2, cut_size = jcfg$cut_size,
                     round2_dispersion = jcfg$round2_dispersion, nu = jcfg$nu,
                     n_sims = n_sims, seed = as.numeric(d) + (jcfg$seed %||% 1))
      m <- jump_race_metrics(pr, rr$rank, made_final = !is.na(rr$pts2))
      collected[[length(collected) + 1]] <<- data.frame(
        race_id = tr$race_id[k], date = as.Date(d), season = tr$season[k], gender = tr$gender[k],
        as.list(m), row.names = NULL, stringsAsFactors = FALSE)
    }
  }
  run_jump_model(j, jcfg, hook = hook, hook_dates = unique(as.Date(targets$date)), progress = progress,
                 intraday = intraday)
  if (!length(collected)) return(NULL)
  do.call(rbind, collected)
}

# Grid fit on the fit season (mean win log-loss), best combo judged on all
# seasons. Same protocol as the Elo divisor fits.
jump_backtest <- function(processed, cfg, n_sims = 3000, progress = FALSE) {
  jcfg0 <- jump_config(cfg$jump)
  grid <- jump_fit_grid(cfg$jump$fit_grid)
  fit_s <- cfg$backtest$fit_season
  res <- processed$results
  metrics <- list(); fits <- list(); best <- list()
  for (g in unlist(cfg$backtest$genders)) {
    tg <- eval_races(processed, g, unlist(cfg$backtest$seasons), cfg)
    if (!nrow(tg)) next
    # window anchored at the EARLIEST target date (same pattern as
    # collect_elo_scores); anchoring at the latest date left pre-window states
    # empty for backfilled seasons (measured 2026-11-27).
    j <- jump_rows_for(processed, g, jcfg0, as_of = max(as.Date(tg$date)) + 1,
                       start = jump_window_start(min(as.Date(tg$date)), jcfg0))
    tg_fit <- tg[tg$season == fit_s, , drop = FALSE]
    ft <- do.call(rbind, lapply(seq_along(grid), function(gi) {
      jcfg <- jump_config(utils::modifyList(cfg$jump %||% list(), grid[[gi]]), gender = g)
      m <- jump_eval_rows(j, jcfg, tg_fit, res, n_sims = n_sims, processed = processed)
      if (is.null(m) || !nrow(m)) return(NULL)
      data.frame(combo = gi, form_gain = jcfg$form_gain, form_halflife_days = jcfg$form_halflife_days,
                 win_ll = mean(m$win_ll), h2h_ll = mean(m$h2h_ll), races = nrow(m))
    }))
    if (is.null(ft) || !nrow(ft)) next
    gi <- which.min(ft$win_ll)
    jcfg <- jump_config(utils::modifyList(cfg$jump %||% list(), grid[[ft$combo[gi]]]), gender = g)
    m <- jump_eval_rows(j, jcfg, tg, res, n_sims = n_sims, progress = progress, processed = processed)
    if (is.null(m) || !nrow(m)) next
    log_msg(sprintf("jump %s: best combo form_gain=%.2f halflife=%dd (fit win_ll %.4f, %d races)",
                    g, jcfg$form_gain, jcfg$form_halflife_days, ft$win_ll[gi], ft$races[gi]))
    metrics[[g]] <- m
    fits[[g]] <- cbind(gender = g, ft[order(ft$win_ll), , drop = FALSE])
    best[[g]] <- list(gender = g, combo = ft$combo[gi], form_gain = jcfg$form_gain,
                      form_halflife_days = jcfg$form_halflife_days)
  }
  if (!length(metrics)) return(NULL)
  list(metrics = do.call(rbind, metrics), fits = do.call(rbind, fits), best = best, n_sims = n_sims)
}

# Full backtest: legacy_v2, coherent (fitted divisor), raw-Elo variants, uniform,
# optionally the RF+XGB challenger and the jump-level challenger. Both challengers
# produce probabilities directly. Writes outputs/backtest/<stamp>/ and returns summary.
run_backtest <- function(cfg, processed = load_processed(), with_challenger = TRUE,
                        with_jump = TRUE, with_blend = TRUE, n_sims = 5000) {
  stamp <- format(Sys.time(), "%Y%m%d-%H%M")
  out_dir <- path_in("outputs", "backtest", stamp)
  ensure_dir(out_dir)
  scores <- collect_all_scores(processed, cfg)
  if (is.null(scores) || !nrow(scores)) stop("No evaluable races (fetch/build first).", call. = FALSE)
  fit_s <- cfg$backtest$fit_season
  fit <- scores[scores$season == fit_s, , drop = FALSE]
  ev <- scores[scores$season != fit_s, , drop = FALSE]
  if (!nrow(ev)) ev <- scores

  ln10 <- log(10)
  div_grid <- c(100, 150, 200, 250, 300, 400, 500, 600, 800, 1000, 1500)
  fits <- list()
  fits$legacy <- fit_beta(fit, "s_legacy", ln10 / div_grid)
  fits$elo_race <- fit_beta(fit, "s_elo_race", ln10 / div_grid)
  fits$composite <- fit_beta(fit, "s_composite", ln10 / div_grid)
  best <- function(f) f$beta[which.min(f$total)]

  rows <- list()
  add <- function(name, m, note) {
    s <- summarise_metrics(m, scores)
    s$model <- name; s$note <- note
    rows[[length(rows) + 1]] <<- s
  }
  add("uniform", uniform_metrics(scores, n_sims), "1/n baseline")
  add("legacy_v2", evaluate_scores(scores, "s_legacy", ln10 / cfg$predict$legacy$race_divisor,
                                   ln10 / cfg$predict$legacy$h2h_divisor, n_sims),
      sprintf("race D=%s, h2h D=%s (as used Jan 2026)", cfg$predict$legacy$race_divisor, cfg$predict$legacy$h2h_divisor))
  b <- best(fits$legacy)
  add("coherent", evaluate_scores(scores, "s_legacy", b, b, n_sims), sprintf("pred_rating, D=%.0f fitted on %s", ln10 / b, fit_s))
  b <- best(fits$elo_race)
  add("elo_race_only", evaluate_scores(scores, "s_elo_race", b, b, n_sims), sprintf("raw race Elo, D=%.0f", ln10 / b))
  b <- best(fits$composite)
  add("composite", evaluate_scores(scores, "s_composite", b, b, n_sims), sprintf("v2 composite_rating, D=%.0f", ln10 / b))

  # The configured production setting (predict.coherent), per gender.
  cc <- cfg$predict$coherent
  if (!is.null(cc$divisor_win)) {
    prod <- do.call(rbind, lapply(unique(scores$gender), function(g) {
      sc <- scores[scores$gender == g, , drop = FALSE]
      col <- c(pred_rating = "s_legacy", composite = "s_composite", elo_race = "s_elo_race")[[per_gender(cc$score, g)]]
      evaluate_scores(sc, col, ln10 / per_gender(cc$divisor_win, g), ln10 / per_gender(cc$divisor_h2h, g), n_sims)
    }))
    add("production", prod, sprintf("config predict.coherent (score M=%s W=%s)",
                                    per_gender(cc$score, "M"), per_gender(cc$score, "W")))
  }

  if (with_challenger) {
    ch <- tryCatch(challenger_scores(processed, cfg, scores), error = function(e) {
      log_msg("challenger failed: ", conditionMessage(e), .level = "WARN"); NULL })
    if (!is.null(ch)) {
      scores$s_challenger <- ch[match(paste(scores$race_id, scores$fis_code), paste(ch$race_id, ch$fis_code)), "s_challenger"]
      scores$s_challenger[is.na(scores$s_challenger)] <- min(scores$s_challenger, na.rm = TRUE)
      fits$challenger <- fit_beta(scores[scores$season == fit_s, ], "s_challenger", c(0.02, 0.05, 0.1, 0.15, 0.2, 0.3, 0.5))
      b <- best(fits$challenger)
      add("challenger_rf_xgb", evaluate_scores(scores, "s_challenger", b, b, n_sims), sprintf("RF+XGB rank, beta=%.2f", b))
    }
  }

  # Jump-level challenger: per-race probability tables from the simulation.
  jump_best <- NULL
  if (with_jump) {
    jcfg0 <- jump_config(cfg$jump)
    jb <- tryCatch(jump_backtest(processed, cfg, n_sims = n_sims), error = function(e) {
      log_msg("jump model failed: ", conditionMessage(e), .level = "WARN"); NULL })
    if (!is.null(jb)) {
      jm <- jb$metrics
      keep <- setdiff(names(jm), c("date", "season", "gender"))
      for (b in jb$best) {
        mg <- jm[jm$gender == b$gender, keep, drop = FALSE]
        add("jump_model", mg, sprintf("t-EWMA jump model, form_gain=%.2f, halflife=%dd, nu=%d, r2d=%.2f, fitted on %s",
                                      b$form_gain, b$form_halflife_days, jcfg0$nu,
                                      jcfg0$round2_dispersion, fit_s))
      }
      utils::write.csv(jb$fits, file.path(out_dir, "fit_jump.csv"), row.names = FALSE)
      saveRDS(jb, file.path(out_dir, "jump_model.rds"))
      jump_best <- lapply(jb$best, function(b)
        list(gender = b$gender, form_gain = b$form_gain, form_halflife_days = b$form_halflife_days))
    }
  }

  # Blend challenger/production: analytic PL on z(coherent) + z(jump).
  if (with_blend) {
    bl <- tryCatch(blend_backtest(processed, cfg, scores), error = function(e) {
      log_msg("blend model failed: ", conditionMessage(e), .level = "WARN"); NULL })
    if (!is.null(bl)) {
      utils::write.csv(bl$fits, file.path(out_dir, "fit_blend.csv"), row.names = FALSE)
      for (b in bl$best) {
        mg <- bl$metrics[bl$metrics$gender == b$gender, , drop = FALSE]
        mg <- mg[, setdiff(names(mg), c("gender", "season")), drop = FALSE]
        add("blend", mg, sprintf("z(coherent) + z(jump), a=%.2f, beta_win=%.2f, beta_h2h=%.2f, fitted on %s",
                                 b$a, b$beta_win, b$beta_h2h, fit_s))
      }
    }
  }

  summary <- rbind_fill(rows)
  summary$held_out <- summary$season != fit_s
  num <- c("win_ll", "win_brier", "h2h_ll", "h2h_acc", "top3_brier", "top10_brier", "final_brier")
  summary[intersect(num, names(summary))] <- lapply(summary[intersect(num, names(summary))], round, 4)
  utils::write.csv(summary, file.path(out_dir, "summary.csv"), row.names = FALSE)
  for (n in names(fits)) utils::write.csv(fits[[n]], file.path(out_dir, paste0("fit_", n, ".csv")), row.names = FALSE)
  saveRDS(scores, file.path(out_dir, "scores.rds"))
  yaml::write_yaml(list(stamp = stamp, config_hash = config_hash(cfg[c("elo", "predict", "backtest", "jump")]),
                        fit_season = fit_s, n_races = length(unique(scores$race_id)),
                        best_divisor_coherent = round(ln10 / best(fits$legacy)),
                        jump_best = jump_best),
                   file.path(out_dir, "meta.yml"))
  write_backtest_report(summary, cfg, file.path(out_dir, "summary.md"))
  log_msg("Backtest tables and metric guide written to ", out_dir)
  invisible(list(summary = summary, fits = fits, dir = out_dir, scores = scores))
}

# ---------------------------------------------------------------------------
# Settlement of a race card prediction
# ---------------------------------------------------------------------------

find_card_race <- function(card, processed) {
  if (!is.null(card$race_id)) return(as.character(card$race_id))
  r <- processed$races
  want_qual <- identical(card$event, "QUA")
  hit <- r[r$date == card$date & r$gender == card$gender & r$is_qual == want_qual &
             r$venue == venue_key(card$venue), , drop = FALSE]
  if (nrow(hit) != 1) stop(sprintf("Cannot identify race for card %s (%d candidates). Set race_id in the card.",
                                  card$id, nrow(hit)), call. = FALSE)
  hit$race_id
}

settle_card <- function(card, processed, mode, pred_root = path_in("outputs", "predictions")) {
  dir <- resolve_forecast_dir(pred_root, card$id, mode)
  mode <- forecast_relative(dir, file.path(pred_root, card$id))
  rid <- find_card_race(card, processed)
  res <- processed$results[processed$results$race_id == rid, , drop = FALSE]
  if (!any(!is.na(res$rank))) stop("Race ", rid, " has no results yet. Run fetch + build.", call. = FALSE)
  race <- read_prediction_csv(file.path(dir, "race.csv"), "race")
  race$rank <- res$rank[match(race$fis_code, res$fis_code)]
  fin <- race[!is.na(race$rank), , drop = FALSE]
  pw <- fin$`Win%` / 100
  winner <- which.min(fin$rank)
  row <- data.frame(card = card$id, mode = mode, race_id = rid, date = as.character(card$date),
                    gender = card$gender, event = card$event, venue = card$venue,
                    n_pred = nrow(race), n_finished = nrow(fin),
                    winner = fin$Name[winner], winner_p = round(pw[winner], 4),
                    win_ll = round(-log(max(pw[winner], LL_FLOOR)), 4),
                    top3_brier = round(mean((fin$`Top3%` / 100 - (fin$rank <= 3))^2), 4),
                    top10_brier = round(mean((fin$`Top10%` / 100 - (fin$rank <= 10))^2), 4),
                    h2h_n = NA_integer_, h2h_hits = NA_integer_, h2h_ll = NA_real_,
                    settled_at = format(Sys.time(), "%Y-%m-%d %H:%M"), stringsAsFactors = FALSE)
  hf <- file.path(dir, "h2h.csv")
  if (file.exists(hf)) {
    h <- read_prediction_csv(hf, "h2h")
    r1 <- res$rank[match(h$fis1, res$fis_code)]; r2 <- res$rank[match(h$fis2, res$fis_code)]
    ok <- !is.na(r1) & !is.na(r2)
    p1 <- pmin(pmax(h$`P1%`[ok] / 100, LL_FLOOR), 1 - LL_FLOOR)
    y <- r1[ok] < r2[ok]
    row$h2h_n <- sum(ok)
    row$h2h_hits <- sum((p1 > 0.5) == y)
    row$h2h_ll <- round(-mean(ifelse(y, log(p1), log(1 - p1))), 4)
  }
  f <- path_in("outputs", "scorecard.csv")
  prev <- if (file.exists(f)) utils::read.csv(f, stringsAsFactors = FALSE) else NULL
  if (!is.null(prev)) prev <- prev[!(prev$card == row$card & prev$mode == row$mode), , drop = FALSE]
  all <- rbind(prev, row)
  ensure_dir(dirname(f))
  utils::write.csv(all, f, row.names = FALSE)
  report <- all[, c("date", "venue", "gender", "race_id", "mode", "winner", "winner_p", "win_ll", "h2h_hits", "h2h_n"), drop = FALSE]
  names(report) <- c("Race date", "Venue", "Gender", "FIS race", "Forecast version", "Best-ranked matched athlete", "Saved win probability (0-1)", "Winner log-loss", "H2H correct", "H2H scored")
  writeLines(enc2utf8(c("# Forecast scorecard", "", "Forecast accuracy, not bet settlement or profit. Lower log-loss is better. Missing H2H scores mean no evaluable pairs.", "", md_table(report), "", "Definitions and matching limits: [output dictionary](../docs/OUTPUTS.md).")), path_in("outputs", "scorecard.md"), useBytes = TRUE)
  log_msg(sprintf("Scored forecast %s [%s]: best-ranked matched athlete %s (saved win probability %.3f), winner log-loss %.3f, H2H favourites correct %s/%s. This is forecast scoring, not betting profit.",
                  card$id, mode, row$winner, row$winner_p, row$win_ll, row$h2h_hits, row$h2h_n))
  invisible(row)
}
