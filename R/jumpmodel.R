# Jump-level challenger model ("jump").
#
# One observation = one parsed round (qualification or race round) expressed as a
# robust within-round z-score (median/MAD) of FIS points. Per-round points are
# the scoring points FIS sums into `points` (measured 2026-11-26: total ==
# pts1+pts2 in 98.9% of rows), so wind/gate compensation is already inside them.
#
# Per-athlete state, updated by every jump in date order:
#   mu     long-run skill (z units), robust Student-t EWMA gain 1/(n0 + n)
#   form   fast component (z units), exponential decay by CALENDAR DAYS
#   sigma  jump volatility multiplier (log-EWMA of Huber-clipped squared
#          residuals, shrunk; one crash moves it by a bounded ~20%, not 3x)
#   hill[c] Normal/Large/Flying offsets (z units), count-shrunk
# A single fat-tail draw (t_nu influence, kurtosis measured ~4.5) moves mu
# little; repeated weak jumps move form fast and mu steadily. The missed-final
# signal (MODEL_LOG 2026-11-26: a missed final predicts a worse next race)
# lives in `form`, so nothing is "forgiven".
#
# A race is simulated format-faithfully: round 1 -> top-30 cut -> round 2,
# ranked by the round-weighted sum (round-2 MAD/round-1 MAD measured median
# 0.77). DSQ/DNS are not modelled (v1 decision 2026-11-26); the backtest field
# is ranked finishers, same optimistic protocol as every other model.

JUMP_HILL_CLASS <- c(Normal = "normal", Large = "large", Flying = "flying")

# `gender` resolves per-gender maps (form_gain, form_halflife_days) into the
# scalars the replay uses, so cards price with exactly the combo the backtest
# judged. Scalars pass through unchanged.
jump_config <- function(cfg = NULL, gender = NULL) {
  d <- list(
    lookback_seasons = 3,
    categories = c("World Cup", "Qualification", "World Championships",
                   "FIS Ski-Flying World Championships", "Olympic Winter Games",
                   "Grand Prix", "Continental Cup"),
    nu = 4,                    # Student-t dof (within-round z kurtosis measured ~4.5)
    form_gain = 0.35,          # per-jump form step, in sigma units
    form_halflife_days = 30,   # form half-life in calendar days
    skill_n0 = 10,             # mu gain = sigma*w / (skill_n0 + n_jumps)
    # Research (docs/_20261201_mu_forgetting_run.md): lower bound on the mu
    # gain, so old jumps stop setting the level. 0 = production (no forgetting,
    # bit-identical replay). A positive floor makes mu an exponential average with
    # half-life ln2/floor jumps once 1/(skill_n0 + n) falls below it. n_mu keeps its
    # meaning (cumulative jumps feeding mu) and mu is the only channel affected.
    mu_gain_floor = 0,
    hill_n0 = 8,               # hill offset gain = sigma*w / (hill_n0 + n_class_jumps)
    # Research (2026-12-01): how much of a category-offset jump reach the long-run
    # mu step. 1 = production (the offset applies to every channel); 0 = the offset
    # applies to form only, so a weak-series block cannot drag the level forever.
    # The jump still counts in n_mu (the prior weight is unchanged).
    offset_mu_weight = 1,
    sigma_gain = 0.05,         # log-variance EWMA step
    sigma_clip = 3,            # Huber clip (unit-variance residual units): one crash
                               # cannot blow up sigma (measured: a single z=-6 jump
                               # drove a consistent athlete to the sigma_max clamp)
    sigma_n0 = 12,             # volatility shrinkage count (early jumps barely move sigma)
    sigma_min = 0.4,
    sigma_max = 3,
    round2_dispersion = 0.77,  # MAD(r2)/MAD(r1), measured median 2026-11-26
    cut_size = 30,             # finalists = top cut_size after round 1
    min_round_jumpers = 5,     # rounds with fewer jumpers give unstable z and are skipped
    n_sims = 20000,
    seed = 1,
    # Mechanisms from experiments batch 1 (docs/_20261129_experiments_batch1.md).
    # Code defaults are OFF (bit-identical replay); config/settings.yml turns
    # run_gamma + cat_offset on for men only (MODEL_LOG 2026-11-29).
    run_gamma = 1,             # E1: form step x gamma when the residual sign equals the previous two
    run_null = NULL,           # E1 null (research only): list(rate, seed) -> gamma on random rows
    cat_offset = NULL,         # E3b: named list category -> z offset subtracted before the update
    mf_delta = 0,              # E4: form += mf_delta after a flagged missed final (needs j$mf_flag)
    # Intraday cutoff (docs/NEXT_SESSION_INTRADAY_CUTOFF.md). OFF = date-only state
    # (bit-identical replay). ON: a same-day session of a type in
    # intraday_sessions, at the target's venue, with complete results and a start
    # time strictly before the target's start enters the target's state. Start
    # time = FIS calendar (races$time), else the OR PDF start_time when
    # intraday_pdf_times; unknown -> excluded.
    intraday_cutoff = FALSE,
    intraday_sessions = "qualification",
    intraday_pdf_times = TRUE
  )
  if (is.null(cfg)) cfg <- list()
  out <- utils::modifyList(d, cfg)
  if (!is.null(gender)) {
    for (k in c("form_gain", "form_halflife_days", "run_gamma", "intraday_cutoff",
                "mu_gain_floor"))
      if (is.list(out[[k]])) out[[k]] <- per_gender(out[[k]], gender)
    out$intraday_cutoff <- isTRUE(as.logical(out$intraday_cutoff))
    # cat_offset: either a flat {category: offset} map or per gender
    # {M: {category: offset}, W: ...}; a gender without an entry gets none.
    co <- out$cat_offset
    if (is.list(co) && length(co) && all(names(co) %in% c("M", "W"))) out$cat_offset <- co[[gender]]
  }
  # mu_gain_floor must reach the update as ONE finite number >= 0. A per-gender map
  # is resolved above; a map left unresolved (a jump_config() built without a
  # gender, used only for jump_rows_for) is not touched here, and mu_step_scale
  # stops if it ever reaches arithmetic.
  mg <- out$mu_gain_floor
  if (is.null(mg)) mg <- 0
  if (!is.list(mg)) {
    if (!is.numeric(mg) || length(mg) != 1L || !is.finite(mg) || mg < 0)
      stop("jump.mu_gain_floor must be one finite number >= 0", call. = FALSE)
    out$mu_gain_floor <- as.numeric(mg)
  }
  out
}

# Expand a {param: [values]} map into a list of combos (like expand.grid).
jump_fit_grid <- function(g) {
  if (is.null(g)) return(list(list()))
  pars <- names(g)
  vals <- lapply(g, function(v) if (is.list(v)) unlist(v) else v)
  grid <- expand.grid(vals, stringsAsFactors = FALSE)
  lapply(seq_len(nrow(grid)), function(i) as.list(grid[i, , drop = FALSE]))
}

jump_window_start <- function(as_of, jcfg) {
  s <- season_of(as_of)
  as.Date(sprintf("%d-07-01", s - (jcfg$lookback_seasons %||% 3)))
}

# ---------------------------------------------------------------------------
# Jump table: every parsed round as a robust within-round z-score
# ---------------------------------------------------------------------------

# All jumps for one gender as robust within-round z-scores, ordered by
# (date, race_id, round). Columns: race_id, fis_code, round, pts, date, venue,
# category, is_qual, hill_type, z. `start` overrides the lookback window start
# (callers covering several seasons pass the window of the EARLIEST target
# date, like collect_elo_scores does for the Elo side).
jump_rows_for <- function(processed, gender, jcfg, as_of = Sys.Date() + 1, start = NULL) {
  r <- processed$races
  res <- processed$results
  r <- r[r$gender == gender & !r$cancelled & r$has_results, , drop = FALSE]
  x <- res[res$race_id %in% r$race_id, , drop = FALSE]
  j <- rbind(
    data.frame(race_id = x$race_id, fis_code = x$fis_code, round = 1L, pts = x$pts1, stringsAsFactors = FALSE),
    data.frame(race_id = x$race_id, fis_code = x$fis_code, round = 2L, pts = x$pts2, stringsAsFactors = FALSE))
  j <- j[!is.na(j$pts), , drop = FALSE]
  j <- merge(j, r[, c("race_id", "date", "venue", "category", "is_qual", "hill_type")], by = "race_id", sort = FALSE)
  if (is.null(start)) start <- jump_window_start(as_of, jcfg)
  j <- j[j$date >= start & j$date < as_of &
           j$category %in% jcfg$categories, , drop = FALSE]
  if (!nrow(j)) return(j)
  key <- paste(j$race_id, j$round)
  med <- tapply(j$pts, key, stats::median)
  mad <- tapply(j$pts, key, function(v) stats::mad(v) + 1e-6)
  nk <- tapply(j$pts, key, length)
  j$z <- (j$pts - med[key]) / mad[key]
  j <- j[nk[key] >= (jcfg$min_round_jumpers %||% 5), , drop = FALSE]
  j[order(j$date, j$race_id, j$round, method = "radix"), , drop = FALSE]
}

# ---------------------------------------------------------------------------
# Intraday cutoff: which same-day sessions enter a target's state
# ---------------------------------------------------------------------------

# "HH:MM" / "H:MM" -> minutes after midnight; anything else -> NA.
hhmm_to_min <- function(x) {
  x <- trimws(as.character(x))
  ok <- !is.na(x) & grepl("^[0-9]{1,2}:[0-5][0-9]$", x)
  out <- rep(NA_real_, length(x))
  if (any(ok)) {
    p <- do.call(rbind, strsplit(x[ok], ":", fixed = TRUE))
    h <- as.numeric(p[, 1]); m <- as.numeric(p[, 2])
    out[ok] <- ifelse(h <= 23, h * 60 + m, NA_real_)
  }
  out
}

# OR PDF session times (outputs/pdf_full/documents.csv, parsed rows). Missing
# file -> empty frame (the fallback simply finds nothing).
load_session_docs <- function(path = path_in("outputs", "pdf_full", "documents.csv")) {
  empty <- data.frame(race_id = character(), start_time = character(), stringsAsFactors = FALSE)
  if (!file.exists(path)) return(empty)
  d <- utils::read.csv(path, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
  if (!all(c("race_id", "start_time", "parse_status") %in% names(d))) return(empty)
  d <- d[d$parse_status %in% "parsed", , drop = FALSE]
  data.frame(race_id = as.character(d$race_id), start_time = as.character(d$start_time),
             stringsAsFactors = FALSE)
}

# Start minute per race: FIS calendar time first, then (optionally) the PDF.
session_start_min <- function(races, docs = NULL, use_pdf = TRUE) {
  html <- hhmm_to_min(races$time)
  src <- ifelse(is.na(html), "none", "html")
  out <- html
  if (use_pdf && !is.null(docs) && nrow(docs)) {
    pdf <- hhmm_to_min(docs$start_time[match(as.character(races$race_id), docs$race_id)])
    fill <- is.na(out) & !is.na(pdf)
    out[fill] <- pdf[fill]; src[fill] <- "pdf"
  }
  data.frame(race_id = as.character(races$race_id), start_min = out, time_source = src,
             stringsAsFactors = FALSE)
}

jump_session_type <- function(is_qual) ifelse(is_qual, "qualification", "race")

# Per-target plan. targets: data.frame(race_id, date, ...). Candidate sessions =
# same date, gender, venue, type in jcfg$intraday_sessions, not cancelled, not
# the target itself. A candidate is included only when it has ranked results,
# no START rows remain, its start is known and strictly before the target's.
# Returns list(points = data.frame(date, race_id, start_min) for run_jump_model,
# include = named list target -> included session ids, report = one row per
# target, sessions = one row per (target, candidate) with the reason).
jump_intraday_plan <- function(targets, processed, jcfg, docs = NULL) {
  r <- processed$races
  res <- processed$results
  if (isTRUE(jcfg$intraday_pdf_times %||% TRUE) && is.null(docs)) docs <- load_session_docs()
  st <- session_start_min(r, docs, use_pdf = isTRUE(jcfg$intraday_pdf_times %||% TRUE))
  r$start_min <- st$start_min; r$time_source <- st$time_source
  r$session_type <- jump_session_type(r$is_qual)
  start_rows <- unique(as.character(res$race_id[res$status %in% "START"]))
  types <- unlist(jcfg$intraday_sessions %||% "qualification")
  tid <- as.character(targets$race_id)
  ti <- match(tid, as.character(r$race_id))
  if (anyNA(ti)) stop("intraday plan: target race(s) not in races: ", paste(tid[is.na(ti)], collapse = ", "), call. = FALSE)
  include <- list(); rep_rows <- list(); ses_rows <- list()
  for (k in seq_along(tid)) {
    t <- r[ti[k], , drop = FALSE]
    cand <- r[r$date == t$date & r$gender == t$gender & r$venue == t$venue & !r$cancelled &
                r$session_type %in% types & as.character(r$race_id) != tid[k], , drop = FALSE]
    cand <- cand[order(cand$start_min, cand$race_id, method = "radix"), , drop = FALSE]
    reason <- rep("not_before_target", nrow(cand))
    if (!is.na(t$start_min)) reason[!is.na(cand$start_min) & cand$start_min < t$start_min] <- "included"
    else reason[] <- "target_no_start_time"
    reason[is.na(cand$start_min)] <- "no_start_time"
    reason[!cand$has_results | as.character(cand$race_id) %in% start_rows] <- "incomplete"
    inc <- as.character(cand$race_id[reason == "included"])
    include[[tid[k]]] <- inc
    rep_rows[[k]] <- data.frame(race_id = tid[k], date = as.Date(t$date), target_start = t$start_min,
                                target_time_source = t$time_source, n_candidates = nrow(cand),
                                n_included = length(inc), included = paste(inc, collapse = ";"),
                                stringsAsFactors = FALSE)
    if (nrow(cand)) ses_rows[[length(ses_rows) + 1]] <- data.frame(
      target = tid[k], race_id = as.character(cand$race_id), session_type = cand$session_type,
      start_min = cand$start_min, time_source = cand$time_source, reason = reason,
      stringsAsFactors = FALSE)
  }
  report <- do.call(rbind, rep_rows)
  list(points = data.frame(date = as.Date(report$date), race_id = report$race_id,
                           start_min = report$target_start, stringsAsFactors = FALSE),
       include = include, report = report,
       sessions = if (length(ses_rows)) do.call(rbind, ses_rows) else
         data.frame(target = character(), race_id = character(), session_type = character(),
                    start_min = numeric(), time_source = character(), reason = character()))
}

min_to_hhmm <- function(m) ifelse(is.na(m), NA_character_, sprintf("%02d:%02d", as.integer(m %/% 60), as.integer(m %% 60)))

# ---------------------------------------------------------------------------
# State and online update
# ---------------------------------------------------------------------------

new_jump_state <- function(ids) {
  n <- length(ids)
  list(ids = ids,
       mu = rep(0, n), form = rep(0, n), lsig2 = rep(0, n),
       n_mu = rep(0, n), n_sig = rep(0, n), last_date = rep(as.Date(NA), n),
       hill = matrix(0, n, 3, dimnames = list(NULL, c("normal", "large", "flying"))),
       n_hill = matrix(0, n, 3, dimnames = list(NULL, c("normal", "large", "flying"))))
}

# Student-t location influence weight: ~1 near the centre, redescending in the
# tails. e is the unit-variance-scaled residual.
t_weight <- function(e, nu) {
  q <- e * sqrt(nu / (nu - 2))
  (nu + 1) / (nu + q^2)
}

sigma_of <- function(lsig2, jcfg) {
  pmin(pmax(sqrt(exp(lsig2)), jcfg$sigma_min %||% 0.4), jcfg$sigma_max %||% 3)
}

# Expected Huber-clipped squared residual under calibrated t_nu noise with unit
# variance (deterministic numerical integral).
sigma_clip_target <- function(nu, clip) {
  sc <- sqrt((nu - 2) / nu)
  stats::integrate(function(e) pmin(e^2, clip^2) * stats::dt(e / sc, nu) / sc,
                   -8 * clip, 8 * clip, rel.tol = 1e-8)$value
}

# Research-only: negative log density of the model's own predictive law for a
# within-round z. The state assumes e = (z - loc)/scale is a t_nu scaled to unit
# variance, so the density of z is dt(e / sc, nu) / sc / scale with
# sc = sqrt((nu-2)/nu). Used by scripts/jump_dense_score.R; never by pricing.
jump_t_nll <- function(z, loc, scale, nu) {
  sc <- sqrt((nu - 2) / nu)
  -stats::dt((z - loc) / scale / sc, nu, log = TRUE) + log(sc) + log(scale)
}

form_decay <- function(days, jcfg) {
  days <- ifelse(is.na(days), 0, days)   # no last jump yet -> no decay (pmax(NA,0) would be NA)
  exp(-log(2) * pmax(days, 0) / (jcfg$form_halflife_days %||% 30))
}

# Gain applied to the mu step. Production is `step / den` with den = skill_n0 + n.
# A positive floor (research, docs/_20261201_mu_forgetting_run.md) makes mu
# an exponential average with half-life ln2/floor jumps once 1/den falls below it;
# while the floor does not bind the production expression is used unchanged, so a
# floor of 0 is bit-identical (no `step * (1/den)` reassociation). Returns the
# scaled STEP, not a gain.
mu_step_scale <- function(step_mu, den, floor = 0) {
  f <- floor %||% 0
  if (is.list(f) || !is.numeric(f) || length(f) != 1L)
    stop("mu_gain_floor must be one number (a per-gender map is resolved by jump_config)",
         call. = FALSE)
  if (is.finite(f) && f > 0 && f > 1 / den) step_mu * f else step_mu / den
}

# Replay all jumps in order. `hook(date, tab)` is called with the state table
# (as-of-strictly-before that date) before the jumps of every date in
# `hook_dates` — same point-in-time discipline as run_elo.
#
# `intraday` (from jump_intraday_plan) switches the hook to per-target calls
# hook(date, tab, race_id): within a target's date, the included same-day
# sessions are replayed first in start order and each target's hook fires once
# exactly its included sessions are in the state. With intraday = NULL the
# replay is the date-only one, unchanged.
run_jump_model <- function(j, jcfg = jump_config(), hook = NULL, hook_dates = NULL, progress = FALSE,
                           intraday = NULL, trace = FALSE) {
  j <- as.data.frame(j)
  if (!nrow(j) && is.null(intraday)) return(invisible(new_jump_state(character(0))))
  j$date <- as.Date(j$date)
  j <- j[!is.na(j$z) & !is.na(j$date), , drop = FALSE]
  if (is.null(intraday)) {
    j <- j[order(j$date, j$race_id, j$round, method = "radix"), , drop = FALSE]
  } else {
    # included same-day sessions first within their date, in start order; rest
    # keeps the date-only order (no included sessions -> identical order)
    ses <- unique(unlist(intraday$include, use.names = FALSE))
    smin <- intraday$sessions$start_min[match(ses, intraday$sessions$race_id)]
    pri <- if (length(ses)) smin[match(as.character(j$race_id), ses)] else rep(NA_real_, nrow(j))
    pri[is.na(pri)] <- Inf
    j <- j[order(j$date, pri, j$race_id, j$round, method = "radix"), , drop = FALSE]
    fire <- jump_intraday_fire(j, intraday)
  }
  first <- !duplicated(j$fis_code)
  st <- new_jump_state(j$fis_code[first])
  idx <- match(j$fis_code, st$ids)
  nu <- jcfg$nu
  # research-only mechanisms (all off by default -> identical replay)
  co <- jcfg$cat_offset
  off <- NULL
  if (length(co) && "category" %in% names(j)) {
    off <- unlist(co)[j$category]
    j$z <- j$z - ifelse(is.na(off), 0, off)
  }
  # Research flag: how much of an OFFSET jump's step reaches the slow mu. 1 keeps
  # production (the discount is permanent memory); 0 means a weak-series jump
  # informs form and volatility only, so it can never drag or lift the level.
  muw <- jcfg$offset_mu_weight %||% 1
  use_muw <- muw != 1 && !is.null(off)
  run_gamma <- jcfg$run_gamma %||% 1
  use_run <- run_gamma != 1
  run_null <- jcfg$run_null
  null_flag <- NULL
  if (use_run && !is.null(run_null)) {
    set.seed(run_null$seed %||% 1)
    null_flag <- stats::runif(nrow(j)) < run_null$rate
  }
  sgn1 <- sgn2 <- rep(0, length(st$ids))
  run_hits <- 0L
  mf_delta <- jcfg$mf_delta %||% 0
  mf_flag <- if (mf_delta != 0 && "mf_flag" %in% names(j)) (j$mf_flag %in% TRUE) else NULL
  hcl <- unname(c(Normal = 1, Large = 2, Flying = 3))
  hook_dates <- if (!is.null(hook) && is.null(intraday) && length(hook_dates)) sort(unique(as.Date(hook_dates))) else NULL
  sig_target <- sigma_clip_target(nu, jcfg$sigma_clip %||% 3)
  rows_by_date <- split(seq_len(nrow(j)), j$date)   # levels sorted chronologically
  next_hook <- 1L
  pb_int <- max(1L, ceiling(length(rows_by_date) / 10))
  # research-only one-step-ahead trace: the prediction BEFORE each jump updates
  # the state. Allocated only when asked for, so the priced path is unchanged.
  tr_loc <- tr_scale <- tr_z <- tr_n <- if (trace) rep(NA_real_, nrow(j)) else NULL

  for (di in seq_along(rows_by_date)) {
    d <- as.Date(names(rows_by_date)[di])
    if (!is.null(hook_dates)) {
      while (next_hook <= length(hook_dates) && hook_dates[next_hook] <= d) {
        hook(hook_dates[next_hook], jump_state_table(st, jcfg, as_of = hook_dates[next_hook]))
        next_hook <- next_hook + 1L
      }
    }
    for (i in rows_by_date[[di]]) {
      if (!is.null(intraday)) fire <- jump_intraday_run_hooks(fire, i, st, jcfg, hook)
      a <- idx[i]
      # decay form by elapsed days since this athlete's last jump
      dd <- as.numeric(d - st$last_date[a])
      if (!is.na(dd) && dd > 0) st$form[a] <- st$form[a] * form_decay(dd, jcfg)
      sig <- sigma_of(st$lsig2[a], jcfg)
      hc <- hcl[j$hill_type[i]]
      hc <- if (is.na(hc)) 0L else hc
      mu_i <- st$mu[a] + st$form[a] + if (hc > 0) st$hill[a, hc] else 0
      if (trace) { tr_z[i] <- j$z[i]; tr_loc[i] <- mu_i; tr_scale[i] <- sig; tr_n[i] <- st$n_mu[a] }
      e <- (j$z[i] - mu_i) / sig
      w <- t_weight(e, nu)
      step <- w * e                     # bounded, signed: rare bad draws -> ~0
      step_mu <- step                   # production: the same step reaches mu
      if (use_muw) {
        oi <- off[i]
        if (!is.na(oi) && oi != 0) step_mu <- muw * step
      }
      fstep <- (jcfg$form_gain %||% 0.35) * step
      if (use_run) {
        s0 <- sign(e)
        hit <- if (is.null(null_flag)) (s0 != 0 && s0 == sgn1[a] && s0 == sgn2[a]) else null_flag[i]
        if (hit) { fstep <- fstep * run_gamma; run_hits <- run_hits + 1L }
        sgn2[a] <- sgn1[a]; sgn1[a] <- s0
      }
      st$form[a] <- st$form[a] + fstep
      if (!is.null(mf_flag) && mf_flag[i]) st$form[a] <- st$form[a] + mf_delta
      st$mu[a] <- st$mu[a] + mu_step_scale(step_mu, (jcfg$skill_n0 %||% 10) + st$n_mu[a],
                                           jcfg$mu_gain_floor)
      st$n_mu[a] <- st$n_mu[a] + 1
      if (hc > 0) {
        st$hill[a, hc] <- st$hill[a, hc] + step_mu / ((jcfg$hill_n0 %||% 8) + st$n_hill[a, hc])
        st$n_hill[a, hc] <- st$n_hill[a, hc] + 1
      }
      # volatility: Huber-clipped squared residual (unit-variance e has
      # E[clip(e^2)] = sigma_clip_target when calibrated); shrink the step
      # while the athlete has few jumps.
      e2 <- pmin(e^2, (jcfg$sigma_clip %||% 3)^2)
      step <- (jcfg$sigma_gain %||% 0.05) * (st$n_sig[a] / ((jcfg$sigma_n0 %||% 12) + st$n_sig[a]))
      st$lsig2[a] <- st$lsig2[a] + step * (e2 / sig_target - 1)
      st$n_sig[a] <- st$n_sig[a] + 1
      st$last_date[a] <- d
    }
    if (progress && di %% pb_int == 0) log_msg(sprintf("jump model: date %d/%d", di, length(rows_by_date)))
  }
  while (next_hook <= length(hook_dates)) {
    hook(hook_dates[next_hook], jump_state_table(st, jcfg, as_of = hook_dates[next_hook]))
    next_hook <- next_hook + 1L
  }
  if (!is.null(intraday)) fire <- jump_intraday_run_hooks(fire, Inf, st, jcfg, hook)
  if (use_run) st$run_hits <- c(hits = run_hits, rows = nrow(j))
  if (trace) attr(st, "trace") <- data.frame(
    race_id = as.character(j$race_id), fis_code = as.character(j$fis_code), round = j$round,
    date = as.Date(j$date), venue = j$venue, category = j$category, is_qual = j$is_qual,
    hill_type = j$hill_type, z = tr_z, loc = tr_loc, scale = tr_scale, n_jumps = tr_n,
    stringsAsFactors = FALSE)
  invisible(st)
}

# Fire position per target in the (sorted) jump table: before row `at`, the
# state holds every jump dated before the target date plus exactly the rows of
# its included same-day sessions. Included rows must form a contiguous block at
# the start of their date (guaranteed for one venue per gender and day; a
# violation stops instead of leaking).
jump_intraday_fire <- function(j, intraday) {
  pts <- intraday$points
  n <- nrow(j)
  rid <- as.character(j$race_id)
  at <- integer(nrow(pts))
  for (k in seq_len(nrow(pts))) {
    d <- as.Date(pts$date[k])
    inc <- intraday$include[[pts$race_id[k]]] %||% character(0)
    pos0 <- which(j$date >= d)[1]
    if (is.na(pos0)) pos0 <- n + 1L
    m <- 0L
    while (pos0 + m <= n && j$date[pos0 + m] == d && rid[pos0 + m] %in% inc) m <- m + 1L
    if (sum(rid %in% inc) != m)
      stop(sprintf("intraday: included sessions of target %s are not a leading block on %s",
                   pts$race_id[k], d), call. = FALSE)
    at[k] <- pos0 + m
  }
  o <- order(at, pts$start_min, pts$race_id, method = "radix")
  list(at = at[o], date = as.Date(pts$date[o]), race_id = pts$race_id[o], ptr = 1L)
}

jump_intraday_run_hooks <- function(fire, i, st, jcfg, hook) {
  while (fire$ptr <= length(fire$at) && fire$at[fire$ptr] <= i) {
    k <- fire$ptr
    if (!is.null(hook)) hook(fire$date[k], jump_state_table(st, jcfg, as_of = fire$date[k]), fire$race_id[k])
    fire$ptr <- k + 1L
  }
  fire
}

# Research-only (E4): flag the round-1 row of every World Cup individual race
# in which a REGULAR finalist missed the final. Regular = made the final in at
# least `min_made` of the athlete's previous `window` WC races that had a
# final (strictly earlier dates). Uses only the jump table itself, so the flag
# is point-in-time: it depends on the flagged race and earlier ones only.
jump_flag_missed_finals <- function(j, min_made = 3, window = 5) {
  j$mf_flag <- FALSE
  wc <- j$category == "World Cup" & !j$is_qual
  if (!any(wc)) return(j)
  w <- j[wc, c("race_id", "fis_code", "round", "date"), drop = FALSE]
  has_final <- tapply(w$round == 2, w$race_id, any)
  r1 <- w[w$round == 1 & has_final[as.character(w$race_id)], , drop = FALSE]
  made <- paste(w$race_id, w$fis_code)[w$round == 2]
  r1$made <- paste(r1$race_id, r1$fis_code) %in% made
  r1 <- r1[order(r1$fis_code, r1$date, r1$race_id, method = "radix"), , drop = FALSE]
  flag <- rep(FALSE, nrow(r1))
  for (rows in split(seq_len(nrow(r1)), r1$fis_code)) {
    for (k in seq_along(rows)) {
      i <- rows[k]
      if (r1$made[i]) next
      prev <- rows[seq_len(k - 1)]
      prev <- prev[r1$date[prev] < r1$date[i]]
      if (length(prev) < min_made) next
      last <- utils::tail(prev, window)
      if (sum(r1$made[last]) >= min_made) flag[i] <- TRUE
    }
  }
  key <- paste(r1$race_id, r1$fis_code)[flag]
  j$mf_flag <- wc & j$round == 1 & paste(j$race_id, j$fis_code) %in% key
  j
}

# State as a table; `form` is decayed to `as_of` (calendar-day half-life), so a
# stale form from months ago is worth almost nothing.
jump_state_table <- function(st, jcfg, as_of = NA) {
  if (!length(st$ids)) {
    return(data.frame(fis_code = character(), mu = numeric(), form = numeric(), sigma = numeric(),
                      hill_normal = numeric(), hill_large = numeric(), hill_flying = numeric(),
                      n_mu = integer(), n_sigma = integer(), last_jump = as.Date(character())))
  }
  df <- data.frame(fis_code = st$ids, mu = st$mu, form = st$form, sigma = sigma_of(st$lsig2, jcfg),
                   hill_normal = st$hill[, "normal"], hill_large = st$hill[, "large"],
                   hill_flying = st$hill[, "flying"], n_mu = st$n_mu, n_sigma = st$n_sig,
                   last_jump = st$last_date, stringsAsFactors = FALSE)
  if (!is.na(as_of)) {
    dd <- as.numeric(as_of - df$last_jump)
    df$form <- df$form * form_decay(dd, jcfg)
  }
  df
}

# Per-athlete jump parameters for one hill class. Unknown athletes get the
# population prior (mu 0 = round median, sigma 1).
jump_params <- function(tab, fis_codes, hill_type) {
  if (!nrow(tab)) {
    return(data.frame(fis_code = fis_codes, mu = 0, form = 0, hill = 0, mean = 0,
                      sigma = 1, rated = FALSE, stringsAsFactors = FALSE))
  }
  i <- match(fis_codes, tab$fis_code)
  known <- !is.na(i)
  im <- ifelse(known, i, 1L)
  mu <- ifelse(known, tab$mu[im], 0)
  form <- ifelse(known, tab$form[im], 0)
  sig <- ifelse(known, tab$sigma[im], 1)
  hc <- unname(JUMP_HILL_CLASS[hill_type %||% ""])
  off <- if (is.na(hc)) rep(0, length(fis_codes)) else ifelse(known, tab[[paste0("hill_", hc)]][im], 0)
  data.frame(fis_code = fis_codes, mu = mu, form = form, hill = off, mean = mu + form + off,
             sigma = sig, rated = known, stringsAsFactors = FALSE)
}

# ---------------------------------------------------------------------------
# Race simulation: round 1 -> cut -> round 2 -> weighted sum
# ---------------------------------------------------------------------------

# Returns list(win, top3, top10, top30, makes_final, P) where all but P are
# probabilities by athlete (P[i, j] = P(i finishes ahead of j); no ties).
# makes_final is P(in the top `cut_size` after round 1); for n_rounds = 1 it is
# P(top cut_size of the single round).
jump_sim <- function(mean, sigma, n_rounds = 2, cut_size = 30, round2_dispersion = 0.77,
                     nu = 4, n_sims = 5000, seed = 1) {
  n <- length(mean)
  stopifnot(n >= 1)
  set.seed(seed)
  k <- min(cut_size %||% 30, n)
  scale <- sqrt((nu - 2) / nu)
  win <- top3 <- top10 <- top30 <- final_p <- rep(0, n)
  P <- matrix(0, n, n)
  chunk <- 2000L
  done <- 0
  while (done < n_sims) {
    m <- min(chunk, n_sims - done)
    e1 <- matrix(stats::rt(n * m, nu) * scale, n, m)
    y1 <- mean + sigma * e1
    r1 <- apply(-y1, 2, rank, ties.method = "first")
    if (n_rounds >= 2) {
      finalist <- r1 <= k
      e2 <- matrix(stats::rt(n * m, nu) * scale, n, m)
      y2 <- mean + sigma * e2
      # points total = m1 + s1*y1 + m2 + s2*y2; the constants are common, so the
      # order is y1 + (s2/s1)*y2 with the measured dispersion ratio.
      score <- ifelse(finalist, y1 + (round2_dispersion %||% 0.77) * y2 + 100, y1)
      final_p <- final_p + rowSums(finalist)
    } else {
      score <- y1
      final_p <- final_p + rowSums(r1 <= k)
    }
    pos <- apply(-score, 2, rank, ties.method = "first")
    win <- win + rowSums(pos == 1)
    top3 <- top3 + rowSums(pos <= 3)
    top10 <- top10 + rowSums(pos <= 10)
    top30 <- top30 + rowSums(pos <= min(30, n))
    if (n > 1) for (i in seq_len(n - 1)) {
      jj <- (i + 1):n
      a <- pos[i, , drop = TRUE]
      for (j in jj) {
        b <- pos[j, , drop = TRUE]
        hit <- sum(a < b)
        P[i, j] <- P[i, j] + hit
        P[j, i] <- P[j, i] + (m - hit)
      }
    }
    done <- done + m
  }
  list(win = win / n_sims, top3 = top3 / n_sims, top10 = top10 / n_sims, top30 = top30 / n_sims,
       makes_final = final_p / n_sims, P = P / n_sims)
}

# ---------------------------------------------------------------------------
# Card adjustments (structured, logged; see docs/MODEL.md)
# ---------------------------------------------------------------------------

JUMP_ADJUST_KEYS <- c("skill", "form", "volatility", "hill")
ADJUST_KEYS <- c(JUMP_ADJUST_KEYS, "elo", "note")

# Parse card$adjustments into a data.frame(fis_code, key, value, note).
# Unknown keys or unresolvable athletes stop the run (repo rule: no silent
# guessing on names, no silent key drops).
parse_card_adjustments <- function(card, processed) {
  ad <- card$adjustments
  if (is.null(ad)) return(NULL)
  if (!is.list(ad)) stop("adjustments must be a list of per-athlete maps", call. = FALSE)
  rows <- list()
  for (a in ad) {
    if (is.null(a$athlete)) stop("every adjustment needs an athlete", call. = FALSE)
    keys <- setdiff(names(a), "athlete")
    bad <- setdiff(keys, ADJUST_KEYS)
    if (length(bad)) stop(sprintf("unknown adjustment keys for %s: %s (allowed: %s)",
                                   a$athlete, paste(bad, collapse = ", "), paste(ADJUST_KEYS, collapse = ", ")),
                          call. = FALSE)
    fc <- resolve_athletes(a$athlete, processed$athletes, gender = card$gender)
    for (k in intersect(JUMP_ADJUST_KEYS, keys)) {
      v <- a[[k]]
      if (identical(k, "hill")) {
        for (hc in names(v)) {
          cls <- unname(JUMP_HILL_CLASS[hc])
          if (is.na(cls)) stop(sprintf("unknown hill class in adjustment for %s: %s (Normal|Large|Flying)",
                                      a$athlete, hc), call. = FALSE)
          rows[[length(rows) + 1]] <- data.frame(fis_code = fc, key = paste0("hill_", cls),
                                                 value = as.numeric(v[[hc]]), note = a$note %||% "",
                                                 stringsAsFactors = FALSE)
        }
      } else {
        rows[[length(rows) + 1]] <- data.frame(fis_code = fc, key = k, value = as.numeric(v),
                                                note = a$note %||% "", stringsAsFactors = FALSE)
      }
    }
    if ("elo" %in% keys) rows[[length(rows) + 1]] <-
      data.frame(fis_code = fc, key = "elo", value = as.numeric(a$elo), note = a$note %||% "",
                 stringsAsFactors = FALSE)
  }
  if (!length(rows)) return(NULL)
  out <- do.call(rbind, rows)
  out$time <- rep(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), nrow(out))
  out$card <- rep(card$id, nrow(out))
  out[, c("time", "card", "fis_code", "key", "value", "note")]
}

# Apply jump-model adjustments to a state table (returns a modified copy).
apply_jump_adjustments <- function(tab, adf) {
  if (is.null(adf)) return(tab)
  tab <- tab
  for (r in seq_len(nrow(adf))) {
    i <- match(adf$fis_code[r], tab$fis_code)
    k <- adf$key[r]; v <- adf$value[r]
    if (is.na(i)) next
    if (k == "skill") tab$mu[i] <- tab$mu[i] + v
    else if (k == "form") tab$form[i] <- tab$form[i] + v
    else if (k == "volatility") tab$sigma[i] <- pmin(pmax(tab$sigma[i] * v, 0.05), 10)
    else if (k %in% c("hill_normal", "hill_large", "hill_flying")) tab[[k]][i] <- tab[[k]][i] + v
    else stop("not a jump adjustment: ", k, call. = FALSE)
  }
  tab
}

# Append one row per adjustment to outputs/adjustments.csv (idempotent per run:
# the caller logs once per predict run).
log_card_adjustments <- function(adf, mode, cfg) {
  if (is.null(adf)) return(invisible(NULL))
  f <- path_in("outputs", "adjustments.csv")
  ensure_dir(dirname(f))
  out <- cbind(adf, mode = mode, config_hash = config_hash(cfg[c("jump", "predict", "elo")]))
  utils::write.table(out, f, sep = ",", row.names = FALSE,
                     col.names = !file.exists(f), append = file.exists(f))
  audit <- utils::read.csv(f, stringsAsFactors = FALSE, colClasses = c(fis_code = "character"))
  names(audit) <- c("Requested at", "Card", "Athlete FIS code", "Component", "Value", "Reason", "Mode", "Config reference")
  writeLines(enc2utf8(c("# Manual adjustment audit", "", "Requested overrides, not proof of application or improved forecasts. One append per prediction invocation.",
    "Skill/form/hill values add jump z units; volatility multiplies sigma; Elo adds score units. Only compatible components affect each mode.",
    "Compare adjusted and unadjusted forecasts separately. Details: [output dictionary](../docs/OUTPUTS.md).", "", md_table(audit))), path_in("outputs", "adjustments.md"), useBytes = TRUE)
  invisible(out)
}
