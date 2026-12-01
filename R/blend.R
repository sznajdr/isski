# Blend model: within-field z of the production Elo score + within-field z of
# the jump-model mean, Plackett-Luce link with split win/H2H betas.
#
# Measured 2026-11-27 (offline experiment, fit season 2025, held-out 2020-2022 +
# 2026 = 189 races): the fit season independently picks a = 0.50 for both genders,
# and the judged blend beats every single model on BOTH held-out log-losses:
#   M: win_ll 2.281 vs coherent 2.411 (-0.123 +/- 0.054), h2h 0.481 vs 0.495
#      (-0.013 +/- 0.003)
#   W: win_ll 1.740 vs coherent 2.030 (-0.222 +/- 0.080), h2h 0.411 vs 0.434
#      (-0.025 +/- 0.006); also better than the pure jump model.
# Production default since 2026-11-27 (MODEL_LOG 2026-11-27).

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------

blend_config <- function(cfg = NULL) {
  d <- list(
    a = list(M = 0.5, W = 0.5),            # weight on the production z
    beta_win = list(M = 2, W = 3),         # PL link on the blend (win markets)
    beta_h2h = list(M = 1.5, W = 2),       # logistic link (H2H)
    # fitted on backtest.fit_season, never on the judged seasons
    fit_a_grid = c(0.25, 0.5, 0.75),
    fit_beta_grid = c(0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 3, 3.5, 4)
  )
  if (is.null(cfg)) return(d)
  utils::modifyList(d, cfg)
}

# ---------------------------------------------------------------------------
# Pure blend math (unit-tested)
# ---------------------------------------------------------------------------

# z-scores of both signals within one field and their blend. Degenerate fields
# (0 variance, single athlete) give zeros, never NA.
blend_field <- function(prod_score, jump_mean, a, g = 0, perm_seed = NULL) {
  zp <- as.numeric(prod_score)
  zj <- as.numeric(jump_mean)
  z1 <- function(v) {
    s <- stats::sd(v)
    if (!is.finite(s) || s < 1e-9) rep(0, length(v)) else (v - mean(v)) / s
  }
  zp <- z1(zp); zj <- z1(zj)
  if (g == 0) return(list(z_prod = zp, z_jump = zj, s_blend = a * zp + (1 - a) * zj))
  # Research-only (E2): per-athlete weight a(d) = clip(a + g*|z_prod - z_jump|, 0, 1);
  # perm_seed permutes |d| within the field (null control).
  ad <- abs(zp - zj)
  if (!is.null(perm_seed)) { set.seed(perm_seed); ad <- ad[sample.int(length(ad))] }
  aa <- pmin(pmax(a + g * ad, 0), 1)
  list(z_prod = zp, z_jump = zj, s_blend = aa * zp + (1 - aa) * zj)
}

# ---------------------------------------------------------------------------
# Point-in-time blend scores for the backtest frame
# ---------------------------------------------------------------------------

# Adds z_prod / z_jump / s_blend (weight `a`) to a scores frame (one row per
# athlete per race, as built by collect_elo_scores). Jump means come from the
# replay hook (state strictly before each race date; window anchored at the
# earliest target date like collect_elo_scores).
blend_scores <- function(processed, cfg, scores, gender, prod_col,
                        a, bcfg = blend_config(), jcfg = jump_config()) {
  sc <- scores[scores$gender == gender, , drop = FALSE]
  if (!nrow(sc)) return(NULL)
  dates <- unique(as.Date(sc$date))
  j <- jump_rows_for(processed, gender, jcfg, as_of = max(dates) + 1,
                     start = jump_window_start(min(dates), jcfg))
  rows <- list()
  if (isTRUE(jcfg$intraday_cutoff)) {
    tg <- unique(sc[, c("race_id", "date")])
    plan <- jump_intraday_plan(tg, processed, jcfg)
    hook <- function(d, tab, rid) {
      i <- sc$race_id == rid
      par <- jump_params(tab, sc$fis_code[i], sc$hill_type[i][1])
      rows[[length(rows) + 1]] <<- data.frame(race_id = rid, fis_code = sc$fis_code[i],
                                              jump_mean = par$mean, stringsAsFactors = FALSE)
    }
    run_jump_model(j, jcfg, hook = hook, intraday = plan)
  } else if (nrow(j)) {
    hook <- function(d, tab) {
      tr <- sc[as.Date(sc$date) == as.Date(d), , drop = FALSE]
      for (rid in unique(tr$race_id)) {
        i <- tr$race_id == rid
        par <- jump_params(tab, tr$fis_code[i], tr$hill_type[i][1])
        rows[[length(rows) + 1]] <<- data.frame(race_id = rid, fis_code = tr$fis_code[i],
                                                jump_mean = par$mean, stringsAsFactors = FALSE)
      }
    }
    run_jump_model(j, jcfg, hook = hook, hook_dates = dates)
  } else {
    rows[[1]] <- data.frame(race_id = sc$race_id, fis_code = sc$fis_code,
                            jump_mean = rep(0, nrow(sc)), stringsAsFactors = FALSE)
  }
  m <- merge(sc, do.call(rbind, rows), by = c("race_id", "fis_code"), sort = FALSE)
  # per-race z + blend (degenerate fields -> zeros)
  m$.row <- seq_len(nrow(m))
  zz <- do.call(rbind, lapply(split(m, m$race_id), function(d) {
    bf <- blend_field(d[[prod_col]], d$jump_mean, a)
    data.frame(.row = d$.row, z_prod = bf$z_prod, z_jump = bf$z_jump)
  }))
  zz <- zz[order(zz$.row), , drop = FALSE]
  m$z_prod <- zz$z_prod; m$z_jump <- zz$z_jump
  m$.row <- NULL
  m$s_blend <- a * m$z_prod + (1 - a) * m$z_jump
  m
}

# ---------------------------------------------------------------------------
# Backtest: fit a and betas on the fit season, judge on the rest
# ---------------------------------------------------------------------------

# Fits the blend weight a and the split betas per gender on backtest.fit_season
# (a by total of both markets, betas by market like the Elo divisors), then
# evaluates the chosen configuration on every season in the frame. Analytic
# PL — no simulation. Returns per-race metrics + the fit table.
blend_backtest <- function(processed, cfg, scores) {
  bcfg <- blend_config(cfg$predict$blend)
  cc <- cfg$predict$coherent
  fit_s <- cfg$backtest$fit_season
  metrics <- list(); fits <- list(); best <- list()
  for (g in unlist(cfg$backtest$genders)) {
    jcfg <- jump_config(cfg$jump, gender = g)   # priced == judged parameters
    prod_col <- c(pred_rating = "s_legacy", composite = "s_composite",
                  elo_race = "s_elo_race")[[per_gender(cc$score, g)]]
    grid <- do.call(rbind, lapply(bcfg$fit_a_grid, function(a) {
      m <- blend_scores(processed, cfg, scores, g, prod_col, a, bcfg, jcfg)
      if (is.null(m)) return(NULL)
      fit <- m[m$season == fit_s, , drop = FALSE]
      if (!nrow(fit)) return(NULL)
      fb <- fit_beta(fit, "s_blend", bcfg$fit_beta_grid)
      bw <- fb$beta[which.min(fb$win_ll)]
      bh <- fb$beta[which.min(fb$h2h_ll)]
      data.frame(gender = g, a = a, beta_win = bw, beta_h2h = bh,
                 fit_win_ll = min(fb$win_ll), fit_h2h_ll = min(fb$h2h_ll),
                 fit_total = min(fb$win_ll) + min(fb$h2h_ll))
    }))
    if (is.null(grid) || !nrow(grid)) next
    row <- grid[which.min(grid$fit_total), , drop = FALSE]
    m <- blend_scores(processed, cfg, scores, g, prod_col, row$a, bcfg, jcfg)
    ev <- evaluate_scores(m, "s_blend", row$beta_win, row$beta_h2h)
    ev$season <- m$season[match(ev$race_id, m$race_id)]
    ev$gender <- g
    metrics[[g]] <- ev
    fits[[g]] <- grid[order(grid$fit_total), , drop = FALSE]
    best[[g]] <- list(gender = g, a = row$a, beta_win = row$beta_win, beta_h2h = row$beta_h2h)
    log_msg(sprintf("blend %s: a=%.2f beta_win=%.2f beta_h2h=%.2f (fit total %.4f)",
                    g, row$a, row$beta_win, row$beta_h2h, row$fit_total))
  }
  if (!length(metrics)) return(NULL)
  list(metrics = do.call(rbind, metrics), fits = do.call(rbind, fits), best = best)
}
