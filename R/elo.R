# Ski jumping Elo engine — faithful port of legacy skijumpingelo.R ("Elo v2").
#
# Defaults reproduce v2 bit-for-bit (see tests/testthat/test-elo-regression.R).
# Every known v2 weakness is exposed as a config flag in config/settings.yml
# (section `elo`) whose default keeps v2 behaviour; flip a flag only after the
# backtest shows it helps (docs/MODEL_LOG.md).
#
# Input `x`: one row per ranked athlete per race with columns
#   race_id, date, venue, category, is_qual, hill_type, fis_code, name, rank
# Rows are processed race by race in (date, race_id) order (C-locale on race_id,
# like dplyr::arrange), athletes inside a race by rank (stable, ties keep input order).

RATING_COLS <- c("overall", "race_only", "qual_only", "large_hill", "normal_hill", "flying_hill")
STAT_COLS <- c("total_events", "races", "quals", "wins", "podiums", "qual_wins", "wc_races", "wc_wins",
               "wc_podiums", "lh_races", "nh_races", "fh_races", "rank_sum", "rank_sq_sum")

elo_config <- function(cfg = NULL) {
  d <- list(
    initial_rating = 1500, base_k = 32, divisor = 400,
    qual_k_mult = 2,
    streak = list(enabled = TRUE, window = 3, min_wins = 2, mult = 1.5),
    form_window = 10, recent_window = 5,
    form_scores = list(rank1 = 100, rank2 = 70, rank3 = 50, top10 = 20, other = 0),
    consistency = list(min_races = 3, neutral_sd = 5, scale = 10, cap = 50),
    composite = list(form = 0.6, recent = 0.55, consistency = 0.15, wc_win_rate = 150, podium_rate = 35),
    comp_weights = list(
      list(pattern = "^Qualification$", weight = 0.25),
      list(pattern = "World Championship", weight = 1.35),
      list(pattern = "Ski-Flying World", weight = 1.25),
      list(pattern = "^Olympic Winter Games$", weight = 1.35),  # not in v2 data (extension)
      list(pattern = "^World Cup$", weight = 1.15),
      list(pattern = "^Grand Prix$", weight = 0.8),
      list(pattern = "^Continental Cup$", weight = 0.6),
      list(pattern = "^FIS Cup$", weight = 0.4),
      list(pattern = "^Alpen Cup$", weight = 0.3)
    ),
    default_comp_weight = 0.5,
    wc_pattern = "World Cup|World Champ|^Olympic Winter Games$",
    # --- flags (v2 behaviour by default) ---
    update_mode = "sequential",   # "sequential" (v2) | "simultaneous" (all pairs vs pre-race ratings)
    qual_in_overall = TRUE,        # v2: qualification rounds move the overall Elo
    h2h_include_qual = TRUE,       # v2: H2H record counts qualification rounds
    k_field_exponent = 0.5,      # v2: K / n^0.5 -> per-race swing grows ~sqrt(n); 1 = bounded per race
    # Non-qualifiers = jumpers who did not reach the final round of a race that had one
    # (detected from a missing 2nd-round distance; input column `nq`). v2: no special case.
    nq = list(
      weight = 1,            # K multiplier for pair games lost by a non-qualifier (1 = v2)
      only_if_regular = FALSE,  # apply only to athletes who usually make the final ("single" slips)
      regular_window = 5,    # ... judged on their last N races with a final round
      regular_share = 0.8,   # ... made the final in at least this share of them
      tie_among = FALSE,     # non-qualifier vs non-qualifier counts as a draw (one-jump order is noise)
      form_rank_cap = NULL   # cap a non-qualifier's rank in form/venue stats (e.g. 31); NULL = v2
    ),
    record_history = FALSE
  )
  if (is.null(cfg)) return(d)
  utils::modifyList(d, cfg)
}

comp_weight_of <- function(category, ecfg) {
  w <- rep(NA_real_, length(category))
  for (rule in ecfg$comp_weights) {
    hit <- is.na(w) & grepl(rule$pattern, category)
    w[hit] <- rule$weight
  }
  w[is.na(w)] <- ecfg$default_comp_weight
  w
}

calc_form_rating <- function(ranks, window, scores) {
  if (length(ranks) == 0) return(0)
  r <- utils::tail(ranks, window)
  s <- ifelse(r == 1, scores$rank1, ifelse(r == 2, scores$rank2, ifelse(r == 3, scores$rank3,
         ifelse(r <= 10, scores$top10, scores$other))))
  mean(s)
}

calc_consistency <- function(ranks, ccfg) {
  if (length(ranks) < ccfg$min_races) return(0)
  b <- (ccfg$neutral_sd - stats::sd(ranks)) * ccfg$scale
  max(-ccfg$cap, min(ccfg$cap, b))
}

# Internal state ------------------------------------------------------------

new_elo_state <- function(ids, names, ecfg) {
  n <- length(ids)
  list(
    ids = ids, names = names,
    R = matrix(ecfg$initial_rating, n, length(RATING_COLS), dimnames = list(NULL, RATING_COLS)),
    S = matrix(0, n, length(STAT_COLS), dimnames = list(NULL, STAT_COLS)),
    form = replicate(n, numeric(0), simplify = FALSE),
    qform = replicate(n, numeric(0), simplify = FALSE),
    final_hist = replicate(n, logical(0), simplify = FALSE),   # made final round? (races with one)
    venue = new.env(hash = TRUE, parent = emptyenv()),
    venue_order = character(0),
    h2h = matrix(0L, n, n)
  )
}

# Final athlete table in v2 column layout (jp_elo_ratings_v2.rds).
elo_ratings_table <- function(st, ecfg) {
  S <- st$S
  form_rating <- vapply(st$form, calc_form_rating, 0, window = ecfg$form_window, scores = ecfg$form_scores)
  recent_form <- vapply(st$form, calc_form_rating, 0, window = ecfg$recent_window, scores = ecfg$form_scores)
  qual_form <- vapply(st$qform, calc_form_rating, 0, window = ecfg$form_window, scores = ecfg$form_scores)
  consistency <- vapply(st$form, calc_consistency, 0, ccfg = ecfg$consistency)
  races <- S[, "races"]; wc_races <- S[, "wc_races"]
  df <- data.frame(fis_code = st$ids, name = st$names, stringsAsFactors = FALSE)
  for (c in STAT_COLS) df[[c]] <- S[, c]
  df$elo_overall <- st$R[, "overall"]
  df$elo_race <- st$R[, "race_only"]
  df$elo_qual <- st$R[, "qual_only"]
  df$elo_large_hill <- st$R[, "large_hill"]
  df$elo_normal_hill <- st$R[, "normal_hill"]
  df$elo_flying_hill <- st$R[, "flying_hill"]
  df$form_rating <- form_rating
  df$recent_form <- recent_form
  df$qual_form <- qual_form
  df$consistency <- consistency
  df$qual_race_diff <- df$elo_race - df$elo_qual
  df$win_rate <- ifelse(races > 0, S[, "wins"] / races, 0)
  df$wc_win_rate <- ifelse(wc_races > 0, S[, "wc_wins"] / wc_races, 0)
  df$podium_rate <- ifelse(races > 0, S[, "podiums"] / races, 0)
  df$wc_podium_rate <- ifelse(wc_races > 0, S[, "wc_podiums"] / wc_races, 0)
  cw <- ecfg$composite
  df$composite_rating <- df$elo_race + cw$form * df$form_rating + cw$recent * df$recent_form +
    cw$consistency * df$consistency + df$wc_win_rate * cw$wc_win_rate + df$podium_rate * cw$podium_rate
  df <- df[order(-df$composite_rating, method = "radix"), , drop = FALSE]
  rownames(df) <- NULL
  df
}

venue_stats_list <- function(st) {
  out <- lapply(st$venue_order, function(k) {
    v <- get(k, envir = st$venue)
    list(races = v[["races"]], qual_races = v[["qual_races"]], total_rank = v[["total_rank"]],
         qual_total_rank = v[["qual_total_rank"]], wins = v[["wins"]], qual_wins = v[["qual_wins"]])
  })
  names(out) <- st$venue_order
  out
}

h2h_list <- function(st) {
  M <- st$h2h
  nz <- which(M + t(M) > 0 & upper.tri(M), arr.ind = TRUE)
  if (!nrow(nz)) return(list())
  out <- vector("list", nrow(nz)); keys <- character(nrow(nz))
  for (k in seq_len(nrow(nz))) {
    a <- st$ids[nz[k, 1]]; b <- st$ids[nz[k, 2]]
    pr <- sort(c(a, b), method = "radix")
    ia <- match(pr, st$ids)
    out[[k]] <- list(wins = c(M[ia[1], ia[2]], M[ia[2], ia[1]]), names = pr)
    keys[k] <- paste(pr, collapse = "_")
  }
  names(out) <- keys
  out
}

named_history <- function(lst, ids) { names(lst) <- ids; lst }

snapshot_model <- function(st, ecfg, as_of = NA) {
  list(
    as_of = as_of,
    ratings = elo_ratings_table(st, ecfg),
    form_history = named_history(st$form, st$ids),
    qual_form_history = named_history(st$qform, st$ids),
    venue_env = st$venue,
    h2h = st$h2h, ids = st$ids
  )
}

# Main engine ------------------------------------------------------------------

#' @param hook optional function(date, model_snapshot) called before the first race
#'   of every date in `hook_dates` (point-in-time state for backtests).
run_elo <- function(x, ecfg = elo_config(), hook = NULL, hook_dates = NULL, progress = TRUE) {
  x <- as.data.frame(x)
  x$race_id <- as.character(x$race_id)
  x$fis_code <- as.character(x$fis_code)
  x$date <- as.Date(x$date)
  x <- x[!is.na(x$rank) & !is.na(x$date), , drop = FALSE]
  x <- x[order(x$date, x$race_id, x$rank, method = "radix"), , drop = FALSE]
  if (is.null(x$nq)) x$nq <- FALSE            # legacy input has no round data
  x$nq[is.na(x$nq)] <- FALSE
  if (is.null(x$has_final)) x$has_final <- FALSE
  nqc <- ecfg$nq %||% list(weight = 1)
  nq_active <- !identical(as.numeric(nqc$weight %||% 1), 1) || isTRUE(nqc$tie_among) || !is.null(nqc$form_rank_cap)

  first <- !duplicated(x$fis_code)
  st <- new_elo_state(x$fis_code[first], x$name[first], ecfg)
  x$idx <- match(x$fis_code, st$ids)
  x$comp_weight <- comp_weight_of(x$category, ecfg)

  race_key <- unique(x[, c("race_id", "date")])
  race_key <- race_key[order(race_key$date, race_key$race_id, method = "radix"), , drop = FALSE]
  rows_by_race <- split(seq_len(nrow(x)), x$race_id)
  hook_dates <- if (!is.null(hook_dates)) sort(unique(as.Date(hook_dates))) else NULL
  next_hook <- 1L

  history <- if (isTRUE(ecfg$record_history)) vector("list", nrow(race_key)) else NULL
  base_k <- ecfg$base_k; D <- ecfg$divisor
  sc <- ecfg$streak
  hill_col <- c(Large = "large_hill", Normal = "normal_hill", Flying = "flying_hill")
  pb_int <- max(1L, ceiling(nrow(race_key) / 10))

  for (ri in seq_len(nrow(race_key))) {
    rdate <- race_key$date[ri]
    if (!is.null(hook) && !is.null(hook_dates)) {
      while (next_hook <= length(hook_dates) && hook_dates[next_hook] <= rdate) {
        hook(hook_dates[next_hook], snapshot_model(st, ecfg, as_of = hook_dates[next_hook] - 1))
        next_hook <- next_hook + 1L
      }
    }
    rows <- rows_by_race[[race_key$race_id[ri]]]
    rr <- x[rows, , drop = FALSE]
    rr <- rr[order(rr$rank, method = "radix"), , drop = FALSE]
    n <- nrow(rr)
    if (n < 2) next
    p <- rr$idx
    is_qual <- isTRUE(rr$is_qual[1])
    cw <- rr$comp_weight[1]
    hcol <- if (!is_qual) hill_col[rr$hill_type[1]] else NA_character_
    if (length(hcol) == 0) hcol <- NA_character_
    is_wc <- grepl(ecfg$wc_pattern, rr$category[1]) && !is_qual
    venue <- rr$venue[1]

    sm <- rep(1, n)
    if (isTRUE(sc$enabled)) {
      for (a in seq_len(n)) {
        rec <- utils::tail(st$form[[p[a]]], sc$window)
        if (length(rec) >= sc$min_wins && sum(rec == 1) >= sc$min_wins) sm[a] <- sc$mult
      }
    }
    # v2 looks streak multipliers up by fis code; with duplicate codes it uses the first.
    kb <- base_k * cw / n^(ecfg$k_field_exponent %||% 0.5)
    upd_overall <- !is_qual || isTRUE(ecfg$qual_in_overall)
    sub_col <- if (is_qual) "qual_only" else "race_only"
    sub_mult <- if (is_qual) ecfg$qual_k_mult else 1
    count_h2h <- !is_qual || isTRUE(ecfg$h2h_include_qual)
    R <- st$R
    H <- st$h2h

    # Non-qualifier handling: per-athlete K weight when losing (nqw) and NQ-vs-NQ draws.
    nq <- if (nq_active && !is_qual) rr$nq else rep(FALSE, n)
    nqw <- rep(1, n)
    if (any(nq)) {
      apply_to <- nq
      if (isTRUE(nqc$only_if_regular)) {
        apply_to <- nq & vapply(p, function(f) {
          h <- utils::tail(st$final_hist[[f]], nqc$regular_window)
          length(h) >= nqc$regular_window && mean(h) >= nqc$regular_share
        }, TRUE)
      }
      nqw[apply_to] <- nqc$weight
    }
    tie_nq <- isTRUE(nqc$tie_among) && any(nq)

    if (identical(ecfg$update_mode, "simultaneous")) {
      kmat <- kb * outer(sm, sm, pmax)
      # loser of pair (i,j) is the later-ranked one: weight by that athlete's nqw
      kmat <- kmat * outer(seq_len(n), seq_len(n), function(i, j) ifelse(i < j, nqw[j], nqw[i]))
      upd_block <- function(col, mult) {
        r <- R[p, col]
        E <- 1 / (1 + 10^(outer(r, r, function(a, b) b - a) / D))   # E[i,j] = P(i beats j)
        A <- outer(seq_len(n), seq_len(n), function(i, j) as.numeric(i < j))  # i ahead of j
        if (tie_nq) A[outer(nq, nq, "&")] <- 0.5
        diag(E) <- 0; diag(A) <- 0
        delta <- rowSums(kmat * mult * (A - E))
        R[p, col] <<- r + delta
      }
      if (upd_overall) upd_block("overall", 1)
      upd_block(sub_col, sub_mult)
      if (!is.na(hcol)) upd_block(hcol, 1)
      if (count_h2h) {
        for (i in seq_len(n - 1)) {
          j <- (i + 1):n
          H[cbind(p[i], p[j])] <- H[cbind(p[i], p[j])] + 1L
        }
      }
    } else {
      for (i in 1:(n - 1)) {
        w <- p[i]
        for (j in (i + 1):n) {
          l <- p[j]
          k <- kb * max(sm[i], sm[j]) * nqw[j]
          s <- if (tie_nq && nq[i] && nq[j]) 0.5 else 1   # result for the higher-ranked athlete
          if (upd_overall) {
            wr <- R[w, 1]; lr <- R[l, 1]
            we <- 1 / (1 + 10^((lr - wr) / D))
            R[w, 1] <- wr + k * (s - we)
            R[l, 1] <- lr + k * ((1 - s) - (1 - we))
          }
          wr <- R[w, sub_col]; lr <- R[l, sub_col]
          we <- 1 / (1 + 10^((lr - wr) / D))
          R[w, sub_col] <- wr + k * sub_mult * (s - we)
          R[l, sub_col] <- lr + k * sub_mult * ((1 - s) - (1 - we))
          if (!is.na(hcol)) {
            wr <- R[w, hcol]; lr <- R[l, hcol]
            we <- 1 / (1 + 10^((lr - wr) / D))
            R[w, hcol] <- wr + k * (s - we)
            R[l, hcol] <- lr + k * ((1 - s) - (1 - we))
          }
          if (count_h2h) H[w, l] <- H[w, l] + 1L
        }
      }
    }
    st$R <- R
    st$h2h <- H

    # statistics
    race_has_final <- !is_qual && isTRUE(rr$has_final[1])
    cap <- nqc$form_rank_cap
    for (a in seq_len(n)) {
      f <- p[a]; rk <- rr$rank[a]
      if (race_has_final) st$final_hist[[f]] <- utils::tail(c(st$final_hist[[f]], !rr$nq[a]), 20)
      # form/venue stats may see a capped rank for non-qualifiers; Elo already used the true order
      if (!is.null(cap) && nq[a]) rk <- min(rk, cap)
      st$S[f, "total_events"] <- st$S[f, "total_events"] + 1
      if (is_qual) {
        st$S[f, "quals"] <- st$S[f, "quals"] + 1
        if (rk == 1) st$S[f, "qual_wins"] <- st$S[f, "qual_wins"] + 1
        st$qform[[f]] <- utils::tail(c(st$qform[[f]], rk), ecfg$form_window)
      } else {
        st$S[f, "races"] <- st$S[f, "races"] + 1
        if (rk == 1) st$S[f, "wins"] <- st$S[f, "wins"] + 1
        if (rk <= 3) st$S[f, "podiums"] <- st$S[f, "podiums"] + 1
        st$S[f, "rank_sum"] <- st$S[f, "rank_sum"] + rk
        st$S[f, "rank_sq_sum"] <- st$S[f, "rank_sq_sum"] + rk^2
        st$form[[f]] <- utils::tail(c(st$form[[f]], rk), ecfg$form_window)
        if (is_wc) {
          st$S[f, "wc_races"] <- st$S[f, "wc_races"] + 1
          if (rk == 1) st$S[f, "wc_wins"] <- st$S[f, "wc_wins"] + 1
          if (rk <= 3) st$S[f, "wc_podiums"] <- st$S[f, "wc_podiums"] + 1
        }
        ht <- rr$hill_type[1]
        if (identical(ht, "Large")) st$S[f, "lh_races"] <- st$S[f, "lh_races"] + 1
        if (identical(ht, "Normal")) st$S[f, "nh_races"] <- st$S[f, "nh_races"] + 1
        if (identical(ht, "Flying")) st$S[f, "fh_races"] <- st$S[f, "fh_races"] + 1
      }
      vk <- paste(st$ids[f], venue, sep = "_")
      v <- if (exists(vk, envir = st$venue, inherits = FALSE)) get(vk, envir = st$venue) else {
        st$venue_order <- c(st$venue_order, vk)
        c(races = 0, qual_races = 0, total_rank = 0, qual_total_rank = 0, wins = 0, qual_wins = 0)
      }
      if (is_qual) {
        v["qual_races"] <- v["qual_races"] + 1
        v["qual_total_rank"] <- v["qual_total_rank"] + rk
        if (rk == 1) v["qual_wins"] <- v["qual_wins"] + 1
      } else {
        v["races"] <- v["races"] + 1
        v["total_rank"] <- v["total_rank"] + rk
        if (rk == 1) v["wins"] <- v["wins"] + 1
      }
      assign(vk, v, envir = st$venue)
    }

    if (!is.null(history)) {
      history[[ri]] <- data.frame(race_id = race_key$race_id[ri], date = rdate, fis_code = st$ids[p],
                                  rank = rr$rank, elo_overall = st$R[p, "overall"],
                                  elo_race = st$R[p, "race_only"], elo_qual = st$R[p, "qual_only"],
                                  stringsAsFactors = FALSE)
    }
    if (progress && ri %% pb_int == 0) log_msg(sprintf("elo: %d/%d races", ri, nrow(race_key)))
  }
  if (!is.null(hook) && !is.null(hook_dates)) {
    while (next_hook <= length(hook_dates)) {
      hook(hook_dates[next_hook], snapshot_model(st, ecfg, as_of = hook_dates[next_hook] - 1))
      next_hook <- next_hook + 1L
    }
  }

  m <- snapshot_model(st, ecfg, as_of = max(x$date))
  m$venue_stats <- venue_stats_list(st)
  m$rating_history <- if (!is.null(history)) do.call(rbind, history) else NULL
  m$n_races <- nrow(race_key)
  m
}

# Lookups used by prediction --------------------------------------------------

venue_stat <- function(model, fis_code, venue) {
  k <- paste(fis_code, venue, sep = "_")
  if (!is.null(model$venue_env) && exists(k, envir = model$venue_env, inherits = FALSE)) {
    v <- get(k, envir = model$venue_env)
    return(as.list(v))
  }
  if (!is.null(model$venue_stats)) return(model$venue_stats[[k]])
  NULL
}

h2h_record <- function(model, fis1, fis2) {
  i <- match(fis1, model$ids); j <- match(fis2, model$ids)
  if (is.na(i) || is.na(j)) return(c(0L, 0L))
  c(model$h2h[i, j], model$h2h[j, i])
}

# Model persistence: environments do not serialise portably across sessions in a
# useful way here, so store venue stats as a list and rebuild the env on load.
save_elo_model <- function(model, path) {
  m <- model
  if (is.null(m$venue_stats) && !is.null(m$venue_env)) {
    keys <- ls(m$venue_env)
    m$venue_stats <- setNames(lapply(keys, function(k) as.list(get(k, envir = m$venue_env))), keys)
  }
  m$venue_env <- NULL
  atomic_save_rds(m, path)
}

load_elo_model <- function(path) {
  if (!file.exists(path)) stop("No model at ", path, ". Run `Rscript isski.R ratings`.", call. = FALSE)
  m <- readRDS(path)
  env <- new.env(hash = TRUE, parent = emptyenv())
  for (k in names(m$venue_stats)) assign(k, unlist(m$venue_stats[[k]]), envir = env)
  m$venue_env <- env
  m
}

# Adapter: legacy jp_3seasons_athlete_results.rds -> engine input (v2 semantics:
# venue = raw place string, hill type from discipline label).
legacy_to_elo_input <- function(athlete_results) {
  a <- as.data.frame(athlete_results)
  data.frame(
    race_id = as.character(a$race_id), date = as.Date(a$date), venue = a$place,
    category = a$category, is_qual = a$category == "Qualification",
    hill_type = ifelse(grepl("Flying", a$discipline), "Flying",
                  ifelse(grepl("Large", a$discipline), "Large",
                    ifelse(grepl("Normal", a$discipline), "Normal", "Other"))),
    fis_code = as.character(a$fis_code), name = a$search_name, rank = a$rank,
    stringsAsFactors = FALSE
  )
}
