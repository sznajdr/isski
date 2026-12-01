# Race-card predictions.
#
# Three modes:
#   legacy_v2 : exact replica of skijumpingelopred.R V4 — race sim uses divisor 250,
#               H2H uses divisor 1000 (the two markets are mutually inconsistent).
#   coherent  : Plackett–Luce strength w = 10^(score / D). Win/top-k come from
#               simulation; H2H is the logistic of the score gap. score
#               (pred_rating | composite | elo_race) and the divisors are set per
#               gender in config (predict.coherent) and fitted by the backtest.
#               divisor_win == divisor_h2h gives one fully consistent PL model;
#               the backtest found H2H prefers a flatter scale (MODEL_LOG 2026-11-24).
#   jump      : jump-level challenger (R/jumpmodel.R) — probabilities from a
#               format-faithful round1 -> cut -> round2 simulation.
# Card adjustments (card$adjustments) act on model components; each predict run
# writes the model-only output and, when adjustments apply, a *_adj twin that
# settle scores separately (outputs/adjustments.csv is the audit log).
# Fair odds = 1/p (no margin).

# ---------------------------------------------------------------------------
# Rating inputs (v2 formulas)
# ---------------------------------------------------------------------------

get_venue_bonus <- function(model, fis_code, venue, is_qual, pcfg) {
  v <- venue_stat(model, fis_code, venue)
  if (is.null(v)) return(0)
  mr <- pcfg$venue_min_races
  if (is_qual) {
    if (v$qual_races >= mr) return((pcfg$rank_pivot - v$qual_total_rank / v$qual_races) * pcfg$venue_scale)
  } else {
    if (v$races >= mr) return((pcfg$rank_pivot - v$total_rank / v$races) * pcfg$venue_scale)
  }
  0
}

get_recent_form <- function(model, fis_code, is_qual, pcfg) {
  h <- if (is_qual) model$qual_form_history[[fis_code]] else model$form_history[[fis_code]]
  if (is.null(h) || length(h) == 0) return(0)
  (pcfg$rank_pivot - mean(utils::tail(h, pcfg$recent_n))) * pcfg$form_scale
}

# Returns the rated subset of `fis_codes` (v2: unrated athletes are dropped) plus,
# when include_unrated = TRUE, rows for unrated athletes at initial rating.
build_prediction_ratings <- function(model, fis_codes, venue, event_type, hill_type, pcfg,
                                     include_unrated = FALSE, initial_rating = 1500) {
  is_qual <- identical(event_type, "QUA")
  r <- model$ratings
  a <- r[r$fis_code %in% fis_codes, , drop = FALSE]
  missing <- setdiff(fis_codes, a$fis_code)
  if (include_unrated && length(missing)) {
    blank <- r[0, , drop = FALSE][seq_along(missing), , drop = FALSE]
    blank[] <- lapply(blank, function(col) if (is.numeric(col)) rep(0, length(missing)) else rep(NA, length(missing)))
    blank$fis_code <- missing
    for (c in grep("^elo_", names(blank), value = TRUE)) blank[[c]] <- initial_rating
    a <- rbind(a, blank)
  }
  a$rated <- a$fis_code %in% r$fis_code
  a$hill_elo <- switch(hill_type %||% "Large",
                       Large = a$elo_large_hill, Normal = a$elo_normal_hill,
                       Flying = a$elo_flying_hill, a$elo_large_hill)
  a$venue_bonus <- vapply(a$fis_code, function(f) get_venue_bonus(model, f, venue, is_qual, pcfg), 0)
  a$recent_form_calc <- vapply(a$fis_code, function(f) get_recent_form(model, f, is_qual, pcfg), 0)
  w <- if (is_qual) pcfg$weights_qual else pcfg$weights_race
  if (is_qual) {
    a$pred_rating <- a$elo_qual * w$elo_qual + a$elo_overall * w$elo_overall +
      a$recent_form_calc * w$recent_form + a$qual_form * w$qual_form +
      a$venue_bonus * w$venue_bonus + a$consistency * w$consistency
  } else {
    clutch_mult <- switch(event_type, CHAMP = pcfg$clutch_mult$championship, WC = pcfg$clutch_mult$wc,
                          pcfg$clutch_mult$other)
    a$wc_clutch <- a$wc_win_rate * pcfg$clutch_scale * clutch_mult
    a$pred_rating <- a$hill_elo * w$hill_elo + a$elo_race * w$elo_race +
      a$recent_form_calc * w$recent_form + a$wc_clutch * w$wc_clutch +
      a$venue_bonus * w$venue_bonus + a$consistency * w$consistency
  }
  attr(a, "missing") <- missing
  a
}

# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

# Legacy: sequential sample() per sim, identical RNG stream to V4.
sim_legacy <- function(powers, n_sims, seed) {
  n <- length(powers)
  win <- top3 <- top10 <- rep(0, n)
  set.seed(seed)
  for (s in seq_len(n_sims)) {
    o <- sample(1:n, n, replace = FALSE, prob = powers)
    win[o[1]] <- win[o[1]] + 1
    top3[o[1:3]] <- top3[o[1:3]] + 1
    top10[o[1:min(10, n)]] <- top10[o[1:min(10, n)]] + 1
  }
  list(win = win / n_sims, top3 = top3 / n_sims, top10 = top10 / n_sims)
}

# Plackett–Luce via the Gumbel-max trick: sorting log(w) + Gumbel noise gives a PL
# ordering. Returns P(finish position <= k) for each requested k.
sim_pl <- function(log_w, n_sims, seed, ks = c(1, 3, 10, 30)) {
  n <- length(log_w)
  set.seed(seed)
  hits <- matrix(0, n, length(ks), dimnames = list(NULL, paste0("top", ks)))
  chunk <- 5000
  done <- 0
  while (done < n_sims) {
    m <- min(chunk, n_sims - done)
    g <- matrix(-log(-log(stats::runif(n * m))), n, m) + log_w
    pos <- apply(-g, 2, rank, ties.method = "first")
    for (j in seq_along(ks)) hits[, j] <- hits[, j] + rowSums(pos <= ks[j])
    done <- done + m
  }
  hits / n_sims
}

fair_odds <- function(p, floor = 1e-4) round(1 / pmax(p, floor), 2)

# Config values may be a number or a per-gender map {M: .., W: ..}.
per_gender <- function(x, gender) {
  v <- if (is.list(x)) x[[gender]] %||% stop("no config value for gender ", gender) else x
  if (is.character(v)) v else as.numeric(v)
}

# Score used by coherent mode: "pred_rating" (V4 blend), "composite" (v2
# composite_rating) or "elo_race". Unrated athletes get the initial rating.
coherent_score <- function(a, score_col, initial_rating = 1500) {
  s <- switch(score_col,
              pred_rating = a$pred_rating,
              composite = a$composite_rating,
              elo_race = a$elo_race,
              stop("unknown coherent score: ", score_col))
  # pred_rating for unrated athletes is already computed from initial Elo values
  # (same scale as rated athletes); composite/elo_race need the initial rating.
  if (score_col != "pred_rating") s[!a$rated | is.na(s)] <- initial_rating
  s
}

# ---------------------------------------------------------------------------
# Name resolution (strict: no last-name-only fallback, no silent skips)
# ---------------------------------------------------------------------------

load_name_aliases <- function(file = path_in("config", "name_aliases.csv")) {
  if (!file.exists(file)) return(data.frame(alias = character(), fis_code = character()))
  a <- utils::read.csv(file, stringsAsFactors = FALSE, colClasses = "character", comment.char = "#",
                       strip.white = TRUE)
  a$alias_norm <- normalize_name(a$alias)
  a
}

# `pool`: data.frame(fis_code, name[, gender]). Returns fis codes in input order or
# stops with a full list of problems.
resolve_athletes <- function(inputs, pool, aliases = load_name_aliases(), gender = NULL) {
  if (!is.null(gender) && "gender" %in% names(pool)) pool <- pool[is.na(pool$gender) | pool$gender == gender, , drop = FALSE]
  pool_tokens <- name_tokens(pool$name)
  pool_key <- vapply(pool_tokens, paste, "", collapse = " ")
  out <- character(length(inputs)); problems <- character(0)
  for (i in seq_along(inputs)) {
    s <- trimws(as.character(inputs[[i]]))
    if (grepl("^[0-9]+$", s)) {
      if (s %in% pool$fis_code) { out[i] <- s; next }
      problems <- c(problems, sprintf("'%s': FIS code not in data", s)); next
    }
    key <- paste(sort(unique(strsplit(normalize_name(s), " ")[[1]])), collapse = " ")
    hit <- which(pool_key == key)
    if (length(hit) == 1) { out[i] <- pool$fis_code[hit]; next }
    al <- aliases$fis_code[aliases$alias_norm == normalize_name(s)]
    if (length(al) == 1) { out[i] <- al; next }
    if (length(hit) > 1) {
      problems <- c(problems, sprintf("'%s': ambiguous -> %s", s,
        paste(sprintf("%s (%s)", pool$name[hit], pool$fis_code[hit]), collapse = ", ")))
      next
    }
    toks <- strsplit(normalize_name(s), " ")[[1]]
    cand <- which(vapply(pool_tokens, function(t) any(toks %in% t), TRUE))
    hint <- if (length(cand)) paste(utils::head(sprintf("%s (%s)", pool$name[cand], pool$fis_code[cand]), 6),
                                    collapse = ", ") else "no candidates"
    problems <- c(problems, sprintf("'%s': not found. Candidates: %s", s, hint))
  }
  if (length(problems)) {
    stop("Unresolved athletes (use FIS codes or add to config/name_aliases.csv):\n  - ",
         paste(problems, collapse = "\n  - "), call. = FALSE)
  }
  out
}

# ---------------------------------------------------------------------------
# Race cards
# ---------------------------------------------------------------------------

read_card <- function(path) {
  card <- yaml::read_yaml(path)
  need <- c("date", "venue", "gender", "event", "hill_type")
  miss <- setdiff(need, names(card))
  if (length(miss)) stop("Race card missing: ", paste(miss, collapse = ", "), call. = FALSE)
  card$date <- as.Date(card$date)
  card$gender <- toupper(card$gender)
  card$event <- toupper(card$event)
  if (!card$gender %in% c("M", "W")) stop("gender must be M or W", call. = FALSE)
  if (!card$event %in% c("WC", "QUA", "CHAMP", "GP", "COC")) stop("event must be WC|QUA|CHAMP|GP|COC", call. = FALSE)
  card$id <- card$id %||% tools::file_path_sans_ext(basename(path))
  card$path <- path
  card
}

# Field of the card from cached FIS pages (startlist: fis). Order of preference:
#  1. the card race's own start list (FIS serves it on the results URL before the
#     race; `fetch_startlists` / `isski.R startlists` caches it)        -> "fis"
#  2. race card + same-weekend qualification (venue, gender, day before or same
#     day) with results: its top `qual_cut` (M 50, W 40)                -> "fis_qual"
#     (measured 2026-11-28 on 210 WC races 2024+: share of race starters inside
#     that cut M 97.5 %, W 93 %)
#  3. that qualification's start list (a superset of the race field)    -> "fis_qual_entries"
#  4. otherwise NULL (the caller falls back to "previous").
fis_startlist <- function(card, processed, qual_cut = c(M = 50, W = 40)) {
  r <- processed$races; x <- processed$results
  rid <- tryCatch(find_card_race(card, processed), error = function(e) NULL)
  start_codes <- function(id) {
    s <- x[x$race_id == id & x$status %in% "START", , drop = FALSE]
    s <- s[order(s$start_order, s$bib, method = "radix"), , drop = FALSE]
    unique(s$fis_code)
  }
  if (!is.null(rid)) {
    codes <- start_codes(rid)
    if (length(codes)) return(list(codes = codes, source = "fis", race_id = rid))
  }
  if (identical(card$event, "QUA")) return(NULL)
  q <- r[r$is_qual & r$gender == card$gender & r$venue == venue_key(card$venue) & !r$cancelled &
           r$date <= card$date & r$date >= card$date - 1, , drop = FALSE]
  if (!nrow(q)) return(NULL)
  # the qualification that feeds this race = the latest one (a Sunday race is fed
  # by the Sunday qualification, not by Saturday's)
  q <- q[order(q$date, ifelse(is.na(q$time), "99:99", q$time), decreasing = TRUE, method = "radix"), , drop = FALSE][1, ]
  qq <- x[x$race_id == q$race_id & !is.na(x$rank), , drop = FALSE]
  if (nrow(qq)) {
    cut <- unname(qual_cut[card$gender])
    codes <- qq$fis_code[order(qq$rank)][seq_len(min(cut, nrow(qq)))]
    return(list(codes = codes, source = "fis_qual", race_id = q$race_id))
  }
  codes <- start_codes(q$race_id)
  if (length(codes)) return(list(codes = codes, source = "fis_qual_entries", race_id = q$race_id))
  NULL
}

# Matchups whose athletes do not start are dropped with a warning (a start list
# can lose an athlete the card author expected). Names that resolve to nobody at
# all still stop the run (no silent guessing).
filter_matchups_to_field <- function(card, processed) {
  if (!length(card$matchups)) return(card)
  field <- processed$athletes[processed$athletes$fis_code %in% card$.codes, c("fis_code", "name"), drop = FALSE]
  keep <- logical(length(card$matchups))
  for (i in seq_along(card$matchups)) {
    pr <- unlist(card$matchups[[i]])
    ok <- tryCatch({ resolve_athletes(pr, field); TRUE }, error = function(e) FALSE)
    if (!ok) {
      f <- resolve_athletes(pr, processed$athletes, gender = card$gender)   # stops on a real name problem
      out <- pr[!f %in% card$.codes]
      log_msg(sprintf("matchup %d [%s] dropped: not in the start list: %s", i, paste(pr, collapse = " vs "),
                      paste(out, collapse = ", ")), .level = "WARN")
    }
    keep[i] <- ok
  }
  card$matchups <- card$matchups[keep]
  card
}

# Startlist: explicit list of codes/names, "fis" (cached FIS start list, see
# fis_startlist; falls back to "previous" with a warning), or "previous" = ranked
# field of the latest race of the same gender (WC/QUA/CHAMP: latest World Cup
# race; others: same series). Sets attr "source" on the result.
card_startlist <- function(card, processed) {
  if (!is.null(card$.codes)) return(card$.codes)
  sl <- card$startlist %||% "previous"
  if (identical(sl, "fis")) {
    got <- fis_startlist(card, processed)
    if (!is.null(got)) {
      log_msg(sprintf("Field: %s (source FIS race %s, %d athletes)", source_label(got$source), got$race_id, length(got$codes)))
      if (got$source == "fis_qual_entries")
        log_msg("race start list not out yet: using the qualification ENTRY list (superset of the field). Re-run after the qualification.", .level = "WARN")
      return(structure(got$codes, source = got$source, source_race = got$race_id))
    }
    log_msg("no FIS start list cached for this card yet: falling back to `previous`. Run `isski.R startlists` once FIS publishes it.", .level = "WARN")
    sl <- "previous"
  }
  if (identical(sl, "previous")) {
    r <- processed$races
    want_cat <- if (card$event %in% c("WC", "QUA", "CHAMP")) "World Cup" else CATEGORY_LABELS[card$event]
    r <- r[r$gender == card$gender & !r$is_qual & r$category == want_cat & r$has_results &
             r$date < card$date, , drop = FALSE]
    if (!nrow(r)) stop("No previous race to copy the startlist from.", call. = FALSE)
    last <- r[order(r$date, decreasing = TRUE), ][1, ]
    x <- processed$results
    codes <- x$fis_code[x$race_id == last$race_id & !is.na(x$rank)]
    log_msg(sprintf("startlist = field of %s %s (%s, %d athletes)", last$date, last$venue, last$race_id, length(codes)))
    return(structure(codes, source = "previous", source_race = last$race_id))
  }
  structure(resolve_athletes(unlist(sl), processed$athletes, gender = card$gender), source = "manual")
}

startlist_source <- function(card) attr(card$.codes, "source") %||% NA_character_

# Preserve every previous forecast before a rerun, including same-source runs.
# Directory identity distinguishes saved forecasts for settlement; snapshot copies
# outside the prediction root are never discovered or scored.
prepare_out_dir <- function(out_dir, card) {
  mf <- file.path(out_dir, "meta.yml")
  if (file.exists(mf)) {
    old <- yaml::read_yaml(mf)
    nested <- basename(out_dir) %in% c("current-prediction", "latest")
    arch <- if (nested) file.path(forecast_history_root(out_dir), forecast_stamp(old)) else
      paste0(out_dir, "@", old$startlist %||% "previous", "-", gsub("[^0-9]", "", old$created %||% "unknown"))
    if (!nested && endsWith(arch, "-")) arch <- paste0(arch, "unknown")
    candidate <- arch; i <- 1L
    while (dir.exists(candidate)) { candidate <- paste0(arch, "-", i); i <- i + 1L }
    ensure_dir(dirname(candidate))
    card_root <- if (nested) {
      if (basename(out_dir) == "current-prediction") dirname(out_dir) else if (basename(dirname(out_dir)) == "manual-adjustment-comparison") dirname(dirname(out_dir)) else dirname(dirname(dirname(out_dir)))
    } else dirname(out_dir)
    old_key <- forecast_relative(out_dir, card_root)
    new_key <- forecast_relative(candidate, card_root)
    if (!file.rename(out_dir, candidate)) stop("Cannot preserve earlier forecast at ", candidate, call. = FALSE)
    sf <- path_in("outputs", "scorecard.csv")
    live_root <- normalizePath(path_in("outputs", "predictions"), winslash = "/", mustWork = FALSE)
    if (file.exists(sf) && startsWith(normalizePath(card_root, winslash = "/", mustWork = FALSE), paste0(live_root, "/"))) {
      sc <- utils::read.csv(sf, stringsAsFactors = FALSE)
      hit <- sc$card == basename(card_root) & sc$mode == old_key
      sc$mode[hit] <- new_key
      utils::write.csv(sc, sf, row.names = FALSE, fileEncoding = "UTF-8")
    }
    log_msg("Preserved earlier forecast: ", new_key)
  }
  ensure_dir(out_dir)
}

# One scored run (legacy_v2 | coherent), optionally with a per-athlete score
# shift for card adjustments. Writes <out_root>/<card$id>/<mode><suffix>.
predict_scored_run <- function(card, model, processed, pcfg, cfg, a, mode, seed,
                               out_root, elo_shift = NULL, suffix = "", n_missing = 0) {
  sh <- rep(0, nrow(a))
  if (!is.null(elo_shift)) {
    i <- match(a$fis_code, names(elo_shift))
    sh[!is.na(i)] <- unname(elo_shift[i[!is.na(i)]])
  }

  if (identical(mode, "legacy_v2")) {
    a$pred_rating <- a$pred_rating + sh
    p <- sim_legacy(10^(a$pred_rating / pcfg$legacy$race_divisor), pcfg$legacy$n_sims, seed)
    race <- data.frame(Name = a$name, fis_code = a$fis_code, Rating = a$pred_rating, Form = a$recent_form_calc,
                       `Win%` = round(p$win * 100, 1), WinOdds = fair_odds(p$win),
                       `Top3%` = round(p$top3 * 100, 1), Top3Odds = fair_odds(p$top3),
                       `Top10%` = round(p$top10 * 100, 1), Top10Odds = fair_odds(p$top10),
                       check.names = FALSE)
    h2h_div <- pcfg$legacy$h2h_divisor
  } else {
    cc <- pcfg$coherent
    score_col <- per_gender(cc$score %||% "pred_rating", card$gender)
    a$score <- coherent_score(a, score_col, cfg$elo$initial_rating %||% 1500) + sh
    a <- a[order(-a$score, method = "radix"), , drop = FALSE]
    D <- per_gender(cc$divisor_win, card$gender)
    P <- sim_pl(a$score / D * log(10), cc$n_sims, seed)
    race <- data.frame(Name = a$name, fis_code = a$fis_code, rated = a$rated, Rating = round(a$score, 1),
                       Form = round(a$recent_form_calc, 1),
                       `Win%` = round(P[, "top1"] * 100, 1), WinOdds = fair_odds(P[, "top1"]),
                       `Top3%` = round(P[, "top3"] * 100, 1), Top3Odds = fair_odds(P[, "top3"]),
                       `Top10%` = round(P[, "top10"] * 100, 1), Top10Odds = fair_odds(P[, "top10"]),
                       `Top30%` = round(P[, "top30"] * 100, 1), Top30Odds = fair_odds(P[, "top30"]),
                       check.names = FALSE)
    h2h_div <- per_gender(cc$divisor_h2h, card$gender)
    a$pred_rating <- a$score   # H2H below uses the same score
  }
  race$Name[is.na(race$Name)] <- processed$athletes$name[match(race$fis_code[is.na(race$Name)], processed$athletes$fis_code)]

  h2h <- NULL
  if (length(card$matchups)) {
    pool <- data.frame(fis_code = a$fis_code, name = race$Name[match(a$fis_code, race$fis_code)])
    rows <- lapply(seq_along(card$matchups), function(i) {
      pr <- unlist(card$matchups[[i]])
      if (length(pr) != 2) stop("matchup ", i, " must have exactly 2 athletes", call. = FALSE)
      f <- resolve_athletes(pr, pool)
      ra <- a$pred_rating[match(f, a$fis_code)]
      p1 <- 1 / (1 + 10^(-(ra[1] - ra[2]) / h2h_div))
      rec <- h2h_record(model, f[1], f[2])
      data.frame(`#` = i, Player1 = pool$name[match(f[1], pool$fis_code)],
                 Player2 = pool$name[match(f[2], pool$fis_code)],
                 `P1%` = round(p1 * 100, 1), `P1 Odds` = fair_odds(p1),
                 `P2%` = round((1 - p1) * 100, 1), `P2 Odds` = fair_odds(1 - p1),
                 H2H = sprintf("%d-%d", rec[1], rec[2]),
                 Pick = if (p1 > 0.5) pool$name[match(f[1], pool$fis_code)] else pool$name[match(f[2], pool$fis_code)],
                 fis1 = f[1], fis2 = f[2], check.names = FALSE)
    })
    h2h <- do.call(rbind, rows)
  }

  out_dir <- forecast_current_path(out_root, card$id, paste0(mode, suffix))
  prepare_out_dir(out_dir, card)
  write_prediction_csv(race, file.path(out_dir, "race.csv"), "race")
  if (!is.null(h2h)) write_prediction_csv(h2h, file.path(out_dir, "h2h.csv"), "h2h")
  meta <- list(card = card$id, mode = paste0(mode, suffix), adjusted = nzchar(suffix), startlist = startlist_source(card),
               created = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
               model_as_of = as.character(model$as_of), venue_key = venue_key(card$venue),
               n_field = nrow(race), n_unrated = n_missing,
               config_hash = config_hash(cfg[c("elo", "predict")]), seed = seed)
  meta <- enrich_prediction_meta(meta, card, processed, model)
  yaml::write_yaml(meta, file.path(out_dir, "meta.yml"))
  write_summary_md(card, race, h2h, meta, file.path(out_dir, "summary.md"))
    write_prediction_index(out_root)
  log_msg("wrote ", out_dir)
  invisible(list(race = race, h2h = h2h, meta = meta, dir = out_dir))
}

# Jump state for a card. Date-only (results before the card date) unless
# jump.intraday_cutoff is on for the gender: then the card race's same-day
# sessions that pass jump_intraday_plan (same rule as the backtest) enter too.
# Returns list(tab, info) where info is the meta record of what entered.
jump_card_state <- function(card, processed, jcfg) {
  if (!isTRUE(jcfg$intraday_cutoff)) {
    j <- jump_rows_for(processed, card$gender, jcfg, as_of = card$date)
    return(list(tab = jump_state_table(run_jump_model(j, jcfg), jcfg, as_of = card$date),
                info = list(enabled = FALSE)))
  }
  fallback <- function(reason) {
    j <- jump_rows_for(processed, card$gender, jcfg, as_of = card$date)
    list(tab = jump_state_table(run_jump_model(j, jcfg), jcfg, as_of = card$date),
         info = list(enabled = TRUE, applied = FALSE, reason = reason, included = list(), excluded = list()))
  }
  rid <- tryCatch(find_card_race(card, processed), error = function(e) NULL)
  if (is.null(rid) || !as.character(rid) %in% as.character(processed$races$race_id))
    return(fallback("card race not in processed races; date-only state"))
  plan <- jump_intraday_plan(data.frame(race_id = as.character(rid), date = as.Date(card$date)), processed, jcfg)
  j <- jump_rows_for(processed, card$gender, jcfg, as_of = card$date + 1)
  tab <- NULL
  run_jump_model(j, jcfg, intraday = plan, hook = function(d, t, r) tab <<- t)
  if (is.null(tab)) tab <- jump_state_table(new_jump_state(character(0)), jcfg)
  ses <- plan$sessions
  rep <- plan$report
  list(tab = tab, info = list(
    enabled = TRUE, applied = TRUE, target_race_id = as.character(rid),
    target_start = min_to_hhmm(rep$target_start[1]), target_time_source = rep$target_time_source[1],
    included = lapply(which(ses$reason == "included"), function(i)
      list(race_id = ses$race_id[i], type = ses$session_type[i], start = min_to_hhmm(ses$start_min[i]),
           time_source = ses$time_source[i])),
    excluded = lapply(which(ses$reason != "included"), function(i)
      list(race_id = ses$race_id[i], type = ses$session_type[i], reason = ses$reason[i]))))
}

# Flag off -> meta unchanged. Flag on -> `jump_intraday` record, and
# summary.md then lists the same-day sessions that entered the state.
add_intraday_meta <- function(meta, info) {
  if (!isTRUE(info$enabled)) return(meta)
  meta$jump_intraday <- info
  meta
}

# Jump-model prediction: state as of the day before the card date (a Sunday
# card's state includes the Friday qualification and Saturday race jumps),
# format-faithful simulation. Writes `jump` and, when the card carries
# jump adjustments, also `jump_adj` — settle scores both separately.
predict_jump_card <- function(card, model, processed, cfg, out_root, ad) {
  jcfg <- jump_config(cfg$jump, gender = card$gender)
  cs <- jump_card_state(card, processed, jcfg)
  tab <- cs$tab
  codes <- card_startlist(card, processed)
  is_qual <- identical(card$event, "QUA")
  n_rounds <- if (is_qual) 1 else 2
  seed <- as.numeric(card$date)
  miss <- setdiff(codes, tab$fis_code)
  if (length(miss)) {
    nm <- processed$athletes$name[match(miss, processed$athletes$fis_code)]
    log_msg(sprintf("%d start-list athletes have no jump history (prior mu 0, sigma 1): %s", length(miss),
                    paste(sprintf("%s (%s)", nm, miss), collapse = ", ")), .level = "WARN")
  }

  run_one <- function(tab_x, suffix) {
    par <- jump_params(tab_x, codes, card$hill_type)
    pr <- jump_sim(par$mean, par$sigma, n_rounds = n_rounds, cut_size = jcfg$cut_size,
                   round2_dispersion = jcfg$round2_dispersion, nu = jcfg$nu,
                   n_sims = jcfg$n_sims, seed = seed + (jcfg$seed %||% 1))
    ord <- order(-pr$win, method = "radix")
    race <- data.frame(Name = processed$athletes$name[match(par$fis_code[ord], processed$athletes$fis_code)],
                       fis_code = par$fis_code[ord], rated = par$rated[ord],
                       Rating = round(par$mean[ord], 2), Form = round(par$form[ord], 2),
                       Sigma = round(par$sigma[ord], 2),
                       `Win%` = round(pr$win[ord] * 100, 1), WinOdds = fair_odds(pr$win[ord]),
                       `Top3%` = round(pr$top3[ord] * 100, 1), Top3Odds = fair_odds(pr$top3[ord]),
                       `Top10%` = round(pr$top10[ord] * 100, 1), Top10Odds = fair_odds(pr$top10[ord]),
                       check.names = FALSE)
    if (!is_qual) race$`Final%` <- round(pr$makes_final[ord] * 100, 1)
    if (!nzchar(suffix) && isTRUE(profiles_config(cfg$profiles)$sheet_in_predict) &&
        identical(normalizePath(out_root, winslash = "/", mustWork = FALSE),
                  normalizePath(path_in("outputs", "predictions"), winslash = "/", mustWork = FALSE))) {
      tryCatch(write_profile_sheet(card, processed, cfg, race = race),
               error = function(e) log_msg("profiles: sheet skipped: ", conditionMessage(e), .level = "WARN"))
    }
    h2h <- NULL
    if (length(card$matchups)) {
      pool <- data.frame(fis_code = race$fis_code, name = race$Name)
      rows <- lapply(seq_along(card$matchups), function(i) {
        mp <- unlist(card$matchups[[i]])
        if (length(mp) != 2) stop("matchup ", i, " must have exactly 2 athletes", call. = FALSE)
        f <- resolve_athletes(mp, pool)
        ii <- match(f, par$fis_code)
        p1 <- pmin(pmax(pr$P[ii[1], ii[2]], 1e-6), 1 - 1e-6)
        rec <- h2h_record(model, f[1], f[2])
        data.frame(`#` = i, Player1 = pool$name[match(f[1], pool$fis_code)],
                   Player2 = pool$name[match(f[2], pool$fis_code)],
                   `P1%` = round(p1 * 100, 1), `P1 Odds` = fair_odds(p1),
                   `P2%` = round((1 - p1) * 100, 1), `P2 Odds` = fair_odds(1 - p1),
                   H2H = sprintf("%d-%d", rec[1], rec[2]),
                   Pick = if (p1 > 0.5) pool$name[match(f[1], pool$fis_code)] else pool$name[match(f[2], pool$fis_code)],
                   fis1 = f[1], fis2 = f[2], check.names = FALSE)
      })
      h2h <- do.call(rbind, rows)
    }
    out_dir <- forecast_current_path(out_root, card$id, paste0("jump", suffix))
    prepare_out_dir(out_dir, card)
    write_prediction_csv(race, file.path(out_dir, "race.csv"), "race")
    if (!is.null(h2h)) write_prediction_csv(h2h, file.path(out_dir, "h2h.csv"), "h2h")
    meta <- list(card = card$id, mode = paste0("jump", suffix), adjusted = nzchar(suffix), startlist = startlist_source(card),
                 created = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
                 model_as_of = as.character(card$date), venue_key = venue_key(card$venue),
                 n_field = nrow(race), n_unrated = length(miss),
                 config_hash = config_hash(cfg[c("jump", "predict")]), seed = seed,
                 jump = list(nu = jcfg$nu, form_gain = jcfg$form_gain,
                             form_halflife_days = jcfg$form_halflife_days,
                             run_gamma = jcfg$run_gamma %||% 1,
                             cat_offset = jcfg$cat_offset %||% list(),
                             round2_dispersion = jcfg$round2_dispersion, n_sims = jcfg$n_sims))
    meta <- enrich_prediction_meta(meta, card, processed, model)
    meta <- add_intraday_meta(meta, cs$info)
    yaml::write_yaml(meta, file.path(out_dir, "meta.yml"))
    write_summary_md(card, race, h2h, meta, file.path(out_dir, "summary.md"))
    write_prediction_index(out_root)
    log_msg("wrote ", out_dir)
    list(race = race, h2h = h2h, meta = meta, dir = out_dir)
  }

  out <- run_one(tab, "")
  jad <- if (is.null(ad)) NULL else ad[ad$key != "elo", , drop = FALSE]
  if (!is.null(jad) && nrow(jad)) out$adj <- run_one(apply_jump_adjustments(tab, jad), "_adj")
  invisible(out)
}

# Blend prediction: within-field z of the coherent score + within-field z of
# the jump-model mean (state as of the day before the card date), PL link with
# split win/H2H betas. `Final%` (races only) comes from the jump simulation on
# the same state — the physical model of the cut. Writes `blend` and, when the
# card carries adjustments, `blend_adj`.
predict_blend_card <- function(card, model, processed, cfg, out_root, ad) {
  pcfg <- cfg$predict
  bcfg <- blend_config(pcfg$blend)
  jcfg <- jump_config(cfg$jump, gender = card$gender)
  g <- card$gender
  w <- per_gender(bcfg$a, g)
  bw <- per_gender(bcfg$beta_win, g)
  bh <- per_gender(bcfg$beta_h2h, g)
  cc <- pcfg$coherent
  score_col <- per_gender(cc$score %||% "pred_rating", g)
  is_qual <- identical(card$event, "QUA")

  cs <- jump_card_state(card, processed, jcfg)
  tab <- cs$tab
  codes <- card_startlist(card, processed)
  seed <- as.numeric(card$date)
  miss <- setdiff(codes, tab$fis_code)
  if (length(miss)) {
    nm <- processed$athletes$name[match(miss, processed$athletes$fis_code)]
    log_msg(sprintf("%d start-list athletes have no jump history (jump z 0): %s", length(miss),
                    paste(sprintf("%s (%s)", nm, miss), collapse = ", ")), .level = "WARN")
  }

  run_one <- function(elo_shift, tab_x, suffix) {
    a <- build_prediction_ratings(model, codes, venue_key(card$venue), card$event, card$hill_type,
                                  pcfg, include_unrated = TRUE,
                                  initial_rating = cfg$elo$initial_rating %||% 1500)
    # align to the field (build_prediction_ratings returns ratings-table order,
    # the jump params are in start-list order — positional assignment would
    # glue values to the wrong athletes)
    a <- a[match(codes, a$fis_code), , drop = FALSE]
    a$prod_score <- coherent_score(a, score_col, cfg$elo$initial_rating %||% 1500)
    if (!is.null(elo_shift)) {
      i <- match(a$fis_code, names(elo_shift))
      a$prod_score[!is.na(i)] <- a$prod_score[!is.na(i)] + unname(elo_shift[i[!is.na(i)]])
    }
    par <- jump_params(tab_x, codes, card$hill_type)
    bf <- blend_field(a$prod_score, par$mean, w)
    a$z_prod <- bf$z_prod; a$z_jump <- bf$z_jump
    a$s_blend <- bf$s_blend
    a <- a[order(-a$s_blend, method = "radix"), , drop = FALSE]
    P <- sim_pl(bw * a$s_blend, pcfg$coherent$n_sims, seed)
    race <- data.frame(Name = a$name, fis_code = a$fis_code, rated = a$rated,
                       Rating = round(a$s_blend, 2), EloZ = round(a$z_prod, 2),
                       JumpZ = round(a$z_jump, 2),
                       `Win%` = round(P[, "top1"] * 100, 1), WinOdds = fair_odds(P[, "top1"]),
                       `Top3%` = round(P[, "top3"] * 100, 1), Top3Odds = fair_odds(P[, "top3"]),
                       `Top10%` = round(P[, "top10"] * 100, 1), Top10Odds = fair_odds(P[, "top10"]),
                       check.names = FALSE)
    race$Name[is.na(race$Name)] <- processed$athletes$name[match(race$fis_code[is.na(race$Name)], processed$athletes$fis_code)]
    if (!is_qual) {
      pr <- jump_sim(par$mean, par$sigma, n_rounds = 2, cut_size = jcfg$cut_size,
                     round2_dispersion = jcfg$round2_dispersion, nu = jcfg$nu,
                     n_sims = min(jcfg$n_sims, 10000), seed = seed + 1)
      race$`Final%` <- round(pr$makes_final[match(race$fis_code, par$fis_code)] * 100, 1)
    }
    if (!nzchar(suffix) && isTRUE(profiles_config(cfg$profiles)$sheet_in_predict) &&
        identical(normalizePath(out_root, winslash = "/", mustWork = FALSE),
                  normalizePath(path_in("outputs", "predictions"), winslash = "/", mustWork = FALSE))) {
      tryCatch(write_profile_sheet(card, processed, cfg, race = race),
               error = function(e) log_msg("profiles: sheet skipped: ", conditionMessage(e), .level = "WARN"))
    }
    h2h <- NULL
    if (length(card$matchups)) {
      pool <- data.frame(fis_code = race$fis_code, name = race$Name)
      rows <- lapply(seq_along(card$matchups), function(i) {
        mp <- unlist(card$matchups[[i]])
        if (length(mp) != 2) stop("matchup ", i, " must have exactly 2 athletes", call. = FALSE)
        f <- resolve_athletes(mp, pool)
        ra <- a$s_blend[match(f, a$fis_code)]
        p1 <- 1 / (1 + exp(-bh * (ra[1] - ra[2])))
        rec <- h2h_record(model, f[1], f[2])
        data.frame(`#` = i, Player1 = pool$name[match(f[1], pool$fis_code)],
                   Player2 = pool$name[match(f[2], pool$fis_code)],
                   `P1%` = round(p1 * 100, 1), `P1 Odds` = fair_odds(p1),
                   `P2%` = round((1 - p1) * 100, 1), `P2 Odds` = fair_odds(1 - p1),
                   H2H = sprintf("%d-%d", rec[1], rec[2]),
                   Pick = if (p1 > 0.5) pool$name[match(f[1], pool$fis_code)] else pool$name[match(f[2], pool$fis_code)],
                   fis1 = f[1], fis2 = f[2], check.names = FALSE)
      })
      h2h <- do.call(rbind, rows)
    }
    out_dir <- forecast_current_path(out_root, card$id, paste0("blend", suffix))
    prepare_out_dir(out_dir, card)
    write_prediction_csv(race, file.path(out_dir, "race.csv"), "race")
    if (!is.null(h2h)) write_prediction_csv(h2h, file.path(out_dir, "h2h.csv"), "h2h")
    meta <- list(card = card$id, mode = paste0("blend", suffix), adjusted = nzchar(suffix), startlist = startlist_source(card),
                 created = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
                 model_as_of = as.character(card$date), venue_key = venue_key(card$venue),
                 n_field = nrow(race), n_unrated = sum(!a$rated),
                 config_hash = config_hash(cfg[c("jump", "predict")]), seed = seed,
                 blend = list(a = w, beta_win = bw, beta_h2h = bh),
                 jump = list(form_gain = jcfg$form_gain, form_halflife_days = jcfg$form_halflife_days,
                             run_gamma = jcfg$run_gamma %||% 1,
                             cat_offset = jcfg$cat_offset %||% list()))
    meta <- enrich_prediction_meta(meta, card, processed, model)
    meta <- add_intraday_meta(meta, cs$info)
    yaml::write_yaml(meta, file.path(out_dir, "meta.yml"))
    write_summary_md(card, race, h2h, meta, file.path(out_dir, "summary.md"))
    write_prediction_index(out_root)
    log_msg("wrote ", out_dir)
    list(race = race, h2h = h2h, meta = meta, dir = out_dir)
  }

  out <- run_one(NULL, tab, "")
  if (!is.null(ad)) {
    jad <- ad[ad$key != "elo", , drop = FALSE]
    elo_shift <- NULL
    if (any(ad$key == "elo")) {
      e <- ad[ad$key == "elo", , drop = FALSE]
      elo_shift <- setNames(e$value, e$fis_code)
    }
    if (nrow(jad) || !is.null(elo_shift))
      out$adj <- run_one(elo_shift, apply_jump_adjustments(tab, jad), "_adj")
  }
  invisible(out)
}

# Dispatch. Adjustments are parsed once and logged; `elo` adjustments produce a
# <mode>_adj run for the scored modes, jump adjustments a jump_adj run.
predict_card <- function(card, model, processed, cfg, mode = cfg$predict$default_mode, out_root = path_in("outputs", "predictions")) {
  pcfg <- cfg$predict
  card$.codes <- card_startlist(card, processed)   # once; carries attr source
  card <- filter_matchups_to_field(card, processed)
  ad <- parse_card_adjustments(card, processed)
  if (!is.null(ad)) log_card_adjustments(ad, mode, cfg)
  if (identical(mode, "jump")) return(predict_jump_card(card, model, processed, cfg, out_root, ad))
  if (identical(mode, "blend")) return(predict_blend_card(card, model, processed, cfg, out_root, ad))

  venue <- venue_key(card$venue)
  codes <- card_startlist(card, processed)
  include_unrated <- !identical(mode, "legacy_v2")
  a <- build_prediction_ratings(model, codes, venue, card$event, card$hill_type, pcfg,
                                include_unrated = include_unrated,
                                initial_rating = cfg$elo$initial_rating %||% 1500)
  miss <- attr(a, "missing")
  if (length(miss)) {
    nm <- processed$athletes$name[match(miss, processed$athletes$fis_code)]
    log_msg(sprintf("%d start-list athletes have no rating%s: %s", length(miss),
                    if (include_unrated) " (kept at initial rating)" else " (DROPPED, legacy behaviour)",
                    paste(sprintf("%s (%s)", nm, miss), collapse = ", ")), .level = "WARN")
  }
  a <- a[order(-a$pred_rating, method = "radix"), , drop = FALSE]
  seed <- as.numeric(card$date)
  out <- predict_scored_run(card, model, processed, pcfg, cfg, a, mode, seed, out_root,
                            n_missing = length(miss))
  if (!is.null(ad) && any(ad$key == "elo")) {
    bump <- setNames(ad$value[ad$key == "elo"], ad$fis_code[ad$key == "elo"])
    out$adj <- predict_scored_run(card, model, processed, pcfg, cfg, a, mode, seed, out_root,
                                  elo_shift = bump, suffix = "_adj", n_missing = length(miss))
  }
  invisible(out)
}

md_table <- function(df) {
  df[] <- lapply(df, function(c) if (is.numeric(c)) format(c, trim = TRUE, drop0trailing = TRUE) else as.character(c))
  paste(c(paste0("| ", paste(names(df), collapse = " | "), " |"),
          paste0("|", paste(rep("---", ncol(df)), collapse = "|"), "|"),
          apply(df, 1, function(r) paste0("| ", paste(r, collapse = " | "), " |"))), collapse = "\n")
}
