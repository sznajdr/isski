# Planbook: "what is fresh, what is missing, what is next, what should I run now?"
#
# Offline only. Reads the calendar cache, data/raw/fetch_log.csv, the race page
# caches, data/processed, models/, the race cards, outputs/predictions and
# outputs/scorecard.csv. `isski.R plan` prints it and regenerates docs/PLANBOOK.md.
#
# Times are the calendar times as FIS lists them (venue local; assumed, not
# verified per venue). "Expected" start-list / results times are rules of thumb,
# labelled assumed in the output; see docs/RUNBOOK.md "When start lists drop".

PLAN_MAIN_SERIES <- c("WC", "WSC", "SFWC", "OWG")
STARTLIST_RANK <- c(previous = 1, fis_qual_entries = 2, fis_qual = 3, fis = 4, manual = 5)
PLAN_RESULTS_LAG_H <- 2      # results expected on FIS ~2 h after the start (assumed)
PLAN_QUAL_LIST_LAG_H <- 1    # race start list ~1 h after the qualification start (assumed)
PLAN_EVE_HOUR <- 20          # start lists of first events: evening before (assumed)

.posix <- function(x) as.POSIXct(x, origin = "1970-01-01")

plan_start_time <- function(date, time) {
  t <- ifelse(is.na(time) | !nzchar(time), "12:00", time)
  as.POSIXct(paste(as.character(date), t), format = "%Y-%m-%d %H:%M")
}

fmt_age <- function(t, now = Sys.time()) {
  if (length(t) != 1 || is.na(t)) return("never")
  h <- as.numeric(difftime(now, t, units = "hours"))
  if (h < 1) sprintf("%d min ago", round(h * 60)) else if (h < 48) sprintf("%.1f h ago", h) else sprintf("%.0f d ago", h / 24)
}

fmt_when <- function(t) ifelse(is.na(t), "Not listed", paste(english_date(as.Date(t)), format(t, "%H:%M")))

# Races of the current season with cache state, feeding qualification and the
# expected start-list time.
plan_races <- function(cfg, now = Sys.time()) {
  cal <- NULL
  utils::capture.output(cal <- fetch_calendar(cfg, seasons = current_season(), offline = TRUE))
  if (is.null(cal)) stop("no cached calendar; run `isski.R update`", call. = FALSE)
  r <- build_races_table(cal)
  r <- r[order(r$date, ifelse(is.na(r$time), "99:99", r$time), method = "radix"), , drop = FALSE]
  r$start <- plan_start_time(r$date, r$time)
  r$time_known <- !is.na(r$time) & nzchar(r$time)
  st <- lapply(r$race_id, function(id) {
    o <- read_rds_or(race_cache_path(id))
    rr <- if (is.null(o)) NULL else classify_startlist(o$results, o$meta$page_type %||% NA_character_)
    list(type = cached_page_type(o),
         fetched = if (is.null(o) || is.null(o$fetched_at)) NA_real_ else as.numeric(o$fetched_at),
         n_start = if (is.null(rr)) 0L else sum(rr$status %in% "START"),
         n_ranked = if (is.null(rr)) 0L else sum(!is.na(rr$rank)))
  })
  r$page <- vapply(st, `[[`, "", "type")
  r$fetched_at <- .posix(vapply(st, function(s) s$fetched, 0))
  r$n_start <- vapply(st, `[[`, 0L, "n_start")
  r$n_ranked_cache <- vapply(st, `[[`, 0L, "n_ranked")

  # feeding qualification: same venue/gender/series, latest qual starting before the race
  # A same-day qualification with no time yet (FIS lists Sunday quals as TBA) is
  # assumed to feed that day's race; otherwise the latest qual starting before it.
  r$qual_id <- NA_character_
  for (i in which(!r$is_qual)) {
    base <- r$is_qual & r$venue == r$venue[i] & r$gender == r$gender[i] & r$series == r$series[i] & !r$cancelled
    same_day <- which(base & r$date == r$date[i] & (!r$time_known | r$start < r$start[i]))
    q <- if (length(same_day)) same_day else which(base & r$date == r$date[i] - 1)
    if (length(q)) r$qual_id[i] <- r$race_id[q[length(q)]]
  }
  qi <- match(r$qual_id, r$race_id)
  qstart <- ifelse(r$time_known[qi] %in% TRUE, r$start[qi], NA)
  eve <- as.POSIXct(paste(as.character(r$date - 1), sprintf("%02d:00", PLAN_EVE_HOUR)), format = "%Y-%m-%d %H:%M")
  r$sl_expected <- ifelse(!is.na(qstart), qstart + PLAN_QUAL_LIST_LAG_H * 3600, eve)
  r$sl_expected <- .posix(r$sl_expected)
  r$results_expected <- r$start + PLAN_RESULTS_LAG_H * 3600
  r$status <- ifelse(r$cancelled, "cancelled",
              ifelse(r$page == "results",
                     ifelse(as.numeric(difftime(now, r$start, units = "hours")) < 48, "results cached (within 48-hour refresh window)", "results"),
              ifelse(r$start <= now & r$results_expected > now, "running",
              ifelse(r$start <= now, "results missing",
              ifelse(r$page == "startlist", "start list out", "planned")))))
  r
}

# Cards as data. Identity comes from prepare_card_index(), the single place that
# decides which FIS race a card belongs to; a card whose race is no longer in the
# calendar is reported (race_known FALSE) instead of silently dropped.
plan_cards <- function(races, index = prepare_card_index(races)) {
  sc_file <- path_in("outputs", "scorecard.csv")
  sc <- if (file.exists(sc_file)) utils::read.csv(sc_file, stringsAsFactors = FALSE) else NULL
  plan_cards_empty <- function() data.frame(file = character(), id = character(), race_id = character(),
    race_known = logical(), startlist_cfg = character(), modes = character(), pred_source = character(),
    pred_created = character(), pred_created_latest = character(), settled = character(),
    n_modes = integer(), n_settled = integer(), issues = character(), stringsAsFactors = FALSE)
  if (!nrow(index)) return(plan_cards_empty())
  out <- lapply(seq_len(nrow(index)), function(i) {
    ix <- index[i, ]
    card <- tryCatch(read_card(path_in(ix$file)), error = function(e) NULL)
    id <- if (!is.null(card)) card$id else ix$id
    pd <- file.path(path_in("outputs", "predictions"), id)
    dirs <- forecast_dirs(pd)
    metas <- lapply(dirs, function(d) {
      m <- read_rds_or_yaml(file.path(d, "meta.yml"))
      list(mode = forecast_relative(d, pd), src = m$startlist %||% "previous", created = m$created %||% NA_character_)
    })
    live <- Filter(function(m) forecast_is_current(m$mode), metas)
    production <- Filter(function(m) m$mode %in% c("current-prediction", "blend"), live)
    if (length(production)) live <- production
    done <- if (is.null(sc)) character(0) else sc$mode[sc$card == id]
    data.frame(file = ix$file, id = id, race_id = ix$resolved_race_id, race_known = isTRUE(ix$race_known),
               startlist_cfg = if (!is.null(card) && is.character(card$startlist) && length(card$startlist) == 1)
                 card$startlist else "manual",
               modes = paste(vapply(metas, `[[`, "", "mode"), collapse = ","),
               pred_source = if (length(live)) live[[1]]$src else NA_character_,
               pred_created = if (length(live)) min(vapply(live, `[[`, "", "created")) else NA_character_,
               pred_created_latest = if (length(live)) max(vapply(live, `[[`, "", "created")) else NA_character_,
               settled = paste(intersect(vapply(metas, `[[`, "", "mode"), done), collapse = ","),
               n_modes = length(metas), n_settled = length(intersect(vapply(metas, `[[`, "", "mode"), done)),
               issues = ix$issues, stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

read_rds_or_yaml <- function(path) if (file.exists(path)) yaml::read_yaml(path) else list()

plan_freshness <- function(cfg, now = Sys.time()) {
  fl_file <- path_in("data", "raw", "fetch_log.csv")
  fl <- if (file.exists(fl_file)) utils::read.csv(fl_file, stringsAsFactors = FALSE) else NULL
  kinds <- NULL
  if (!is.null(fl) && nrow(fl)) {
    fl$t <- as.POSIXct(fl$time, format = "%Y-%m-%d %H:%M:%S")
    kinds <- do.call(rbind, lapply(split(fl, fl$kind), function(d) {
      d24 <- d[d$t > now - 86400, , drop = FALSE]
      data.frame(kind = d$kind[1], last = max(d$t), n_total = nrow(d), n_24h = nrow(d24),
                 errors_24h = sum(d24$status != "ok"), stringsAsFactors = FALSE)
    }))
  }
  ev_t <- vapply(unlist(cfg$data$event_categories), function(cat) {
    o <- read_rds_or(events_cache_path(current_season(), cat))
    if (is.null(o)) NA_real_ else as.numeric(o$fetched_at)
  }, 0)
  cal_oldest <- if (all(is.na(ev_t))) NA else .posix(min(ev_t, na.rm = TRUE))
  proc_file <- path_in("data", "processed", "results.rds")
  processed_at <- if (file.exists(proc_file)) file.mtime(proc_file) else NA
  models <- do.call(rbind, lapply(unlist(cfg$data$genders), function(g) {
    p <- model_path(g)
    if (!file.exists(p)) return(data.frame(gender = g, as_of = as.Date(NA), built = .posix(NA_real_)))
    m <- readRDS(p)
    data.frame(gender = g, as_of = as.Date(m$as_of), built = file.mtime(p))
  }))
  bt <- list.dirs(path_in("outputs", "backtest"), recursive = FALSE)
  bt_stamp <- if (length(bt)) max(basename(bt)) else NA_character_
  list(kinds = kinds, cal_oldest = cal_oldest, refresh_h = cfg$fetch$refresh_hours %||% 12,
       processed_at = processed_at, models = models, backtest = bt_stamp)
}

# Best start-list source available now for a card (from processed), as a label.
plan_best_source <- function(card_file, processed) {
  card <- tryCatch(read_card(path_in(card_file)), error = function(e) NULL)
  if (is.null(card)) return(NA_character_)
  if (!(is.character(card$startlist) && length(card$startlist) == 1)) return("manual")
  got <- tryCatch(fis_startlist(card, processed), error = function(e) NULL)
  if (is.null(got)) "previous" else got$source
}

card_name_for <- function(race) {
  ev <- if (race$series %in% c("WSC", "SFWC", "OWG")) "CHAMP" else if (race$is_qual) "QUA" else race$series
  sprintf("races/%d/%s_%s_%s_%s_%s_fis-%s.yml", race$season, race$date, tolower(gsub("[^A-Za-z]", "", race$venue)), race$gender, ev,
          if (race$is_qual) "qualification" else "race", race$race_id)
}

# Everything the planbook shows, as data. `days` = horizon of the upcoming list.
plan_collect <- function(cfg, days = 14, all_series = FALSE, now = Sys.time()) {
  races <- plan_races(cfg, now)
  fr <- plan_freshness(cfg, now)
  index <- prepare_card_index(races)
  cards <- plan_cards(races, index)
  processed <- tryCatch(load_processed(), error = function(e) NULL)
  prep <- prepare_collect(cfg, days = days, all_series = all_series, now = now, processed = processed,
                          races = races, index = index, fresh = fr,
                          display_from = as.Date(format(now, "%Y-%m-%d")) - 2)
  shown <- races[(all_series | races$series %in% PLAN_MAIN_SERIES), , drop = FALSE]
  today <- as.Date(format(now, "%Y-%m-%d"))
  upcoming <- shown[shown$date >= today - 2 & shown$date <= today + days, , drop = FALSE]
  upcoming$card <- cards$file[match(upcoming$race_id, cards$race_id)]
  # Card / field / price state per competition. Qualifications and non-main
  # series are not carded by prepare, so they say so instead of looking missing.
  mi <- match(upcoming$race_id, prep$rows$race_id)
  upcoming$card_state <- ifelse(is.na(mi), ifelse(upcoming$is_qual, "no card (qualification)", "not prepared"),
                                prep$rows$card_state[mi])
  upcoming$card_file <- prep$rows$card_file[mi]
  upcoming$prices <- prep$rows$prices[mi]
  upcoming$field_source <- prep$rows$field_source[mi]

  actions <- list()
  add <- function(why, cmd, prio) actions[[length(actions) + 1]] <<- list(why = why, cmd = cmd, prio = prio)
  rcmd <- function(...) paste0("& $R isski.R ", ...)

  # 1. calendar cache age
  cal_h <- if (is.na(fr$cal_oldest)) Inf else as.numeric(difftime(now, fr$cal_oldest, units = "hours"))
  soon <- shown[!shown$cancelled & shown$start > now & shown$start < now + 3 * 86400, , drop = FALSE]
  if (cal_h > fr$refresh_h && nrow(soon))
    add(sprintf("calendar cache is %.0f h old (refresh after %d h) and %d events are in the next 3 days: times/cancellations may have moved",
                cal_h, fr$refresh_h, nrow(soon)), rcmd("update"), 3)

  # 2. results expected but not cached (current season, past the expected time,
  #    not looked at since then)
  due <- shown[!shown$cancelled & shown$page != "results" & shown$results_expected <= now &
                 (is.na(shown$fetched_at) | shown$fetched_at < shown$results_expected), , drop = FALSE]
  if (nrow(due))
    add(sprintf("results should be out but are not cached: %s",
                paste(sprintf("%s %s %s (%s)", due$date, due$venue, ifelse(due$is_qual, "Q", "race"), due$race_id), collapse = "; ")),
        rcmd("update"), 1)

  # 3. caches newer than processed / models older than results
  if (!is.na(fr$processed_at)) {
    newer <- races[races$page == "results" & !is.na(races$fetched_at) & races$fetched_at > fr$processed_at, , drop = FALSE]
    if (nrow(newer))
      add(sprintf("%d cached result pages are newer than data/processed (%s)", nrow(newer),
                  paste(utils::head(paste(newer$date, newer$venue, newer$race_id), 4), collapse = "; ")),
          paste(rcmd("build"), ";", rcmd("ratings")), 2)
  }
  if (!is.null(processed)) {
    elo_cats <- unlist(cfg$elo$categories)
    for (g in fr$models$gender) {
      pr <- processed$races[processed$races$gender == g & processed$races$has_results &
                              processed$races$category %in% elo_cats, , drop = FALSE]
      newest <- if (nrow(pr)) max(pr$date) else as.Date(NA)
      mo <- fr$models$as_of[fr$models$gender == g]
      if (!is.na(newest) && (is.na(mo) || newest > mo))
        add(sprintf("%s model is as of %s but processed has results up to %s", gender_label(g), mo, newest),
            rcmd("ratings"), 2)
    }
  }

  # 4. start lists due (next 2 days, expected time passed, not cached yet)
  sl_due <- shown[!shown$cancelled & shown$start > now & shown$start < now + 2 * 86400 &
                    !shown$page %in% c("startlist", "results") & shown$sl_expected <= now &
                    (is.na(shown$fetched_at) | shown$fetched_at < shown$sl_expected), , drop = FALSE]
  if (nrow(sl_due))
    add(sprintf("start lists should be out: %s", paste(sprintf("%s %s %s %s (%s)", sl_due$date, sl_due$venue, sl_due$gender,
                                                               ifelse(sl_due$is_qual, "Q", "race"), sl_due$race_id), collapse = "; ")),
        rcmd("startlists"), 2)

  # 5. cards needed: main-series races in the preparation horizon without a card,
  #    one `prepare` action per weekend block (create-only; never edits a card)
  miss <- prep$rows[prep$rows$writable %in% TRUE & prep$rows$card_state == "missing", , drop = FALSE]
  for (b in prepare_blocks(miss$date)) {
    rb <- miss[miss$date >= b$from & miss$date <= b$to, , drop = FALSE]
    add(sprintf("%d main-series race%s in %s..%s without a card: %s", nrow(rb), if (nrow(rb) == 1L) "" else "s",
                b$from, b$to, paste(sprintf("%s %s %s (FIS %s)", rb$date, rb$venue, rb$gender, rb$race_id), collapse = "; ")),
        rcmd("prepare --weekend ", as.character(b$from), " --write"), 4)
  }

  # 6./7. cards: predict, re-predict, settle
  for (i in seq_len(nrow(cards))) {
    cd <- cards[i, ]
    if (!isTRUE(cd$race_known) || is.na(cd$race_id)) {
      add(sprintf("card %s: %s", cd$file,
                  if (!is.na(cd$issues) && nzchar(cd$issues)) cd$issues else "does not match one calendar race"),
          "edit or delete the card by hand", 4)
      next
    }
    rc <- races[races$race_id == cd$race_id, , drop = FALSE]
    if (!nrow(rc)) next
    rc <- rc[1, ]
    started <- rc$start <= now
    if (!started) {
      if (is.na(cd$pred_source)) {
        best <- if (!is.null(processed)) plan_best_source(cd$file, processed) else NA_character_
        add(sprintf("card %s has no prediction; %s", cd$file,
                    if (is.na(best)) "field check unavailable (run build)"
                    else if (identical(best, "previous")) "no FIS field cached, pricing would use the previous-race field (early prices)"
                    else sprintf("field available: %s", best)),
            rcmd("predict ", cd$file), 3)
        next
      }
      if (!is.null(processed)) {
        best <- plan_best_source(cd$file, processed)
        if (!is.na(best) && STARTLIST_RANK[best] > STARTLIST_RANK[cd$pred_source] %||% 0) {
          fix <- if (!identical(cd$startlist_cfg, "fis")) " (set `startlist: fis` in the card first)" else ""
          add(sprintf("%s priced on start list '%s'; '%s' is available now%s", cd$id, cd$pred_source, best, fix),
              rcmd("predict ", cd$file), 2)
        }
      }
      # results that arrived after the pricing and happened before the race
      # (e.g. the Friday qualification for a Saturday card)
      if (!is.na(cd$pred_created)) {
        pc <- as.POSIXct(cd$pred_created_latest)
        nw <- races[races$page == "results" & races$gender == rc$gender & !is.na(races$fetched_at) &
                      races$fetched_at > pc & races$start < rc$start, , drop = FALSE]
        if (nrow(nw))
          add(sprintf("%s was priced %s; results since then: %s (run `ratings`/`update` first if the model is older)", cd$id,
                      format(pc, "%Y-%m-%d %H:%M"), paste(sprintf("%s %s %s", nw$venue, ifelse(nw$is_qual, "Q", "race"), nw$race_id), collapse = "; ")),
              rcmd("predict ", cd$file), 2)
      }
    } else if (!is.null(processed) && cd$n_modes > cd$n_settled) {
      pr <- processed$races[processed$races$race_id == cd$race_id, , drop = FALSE]
      if (nrow(pr) && isTRUE(pr$has_results[1]))
        add(sprintf("%s has results; settled %d of %d predicted modes", cd$id, cd$n_settled, cd$n_modes),
            rcmd("settle ", cd$file), 1)
    }
  }

  # 8. backtest due
  n_new <- NA_integer_
  if (!is.null(processed) && !is.na(fr$backtest)) {
    bt_date <- as.Date(substr(fr$backtest, 1, 8), format = "%Y%m%d")
    pr <- processed$races
    n_new <- sum(pr$category == "World Cup" & !pr$is_qual & pr$has_results & pr$date >= bt_date, na.rm = TRUE)
    if (n_new >= 10) add(sprintf("%d new WC races since the last backtest (%s)", n_new, fr$backtest),
                         paste(rcmd("backtest"), "  # background job, ~1 h"), 5)
  }

  # timeline: next checkpoints (start lists, results) for main-series events
  nx <- shown[!shown$cancelled & shown$results_expected > now & shown$date <= today + days, , drop = FALSE]
  tl <- rbind(
    data.frame(at = nx$sl_expected, what = sprintf("start list %s %s %s (%s)", nx$venue, nx$gender, ifelse(nx$is_qual, "Q", "race"), nx$race_id),
               run = "Check start lists, then predict the relevant race card", done = nx$page %in% c("startlist", "results"), stringsAsFactors = FALSE),
    data.frame(at = nx$results_expected, what = sprintf("results %s %s %s (%s)", nx$venue, nx$gender, ifelse(nx$is_qual, "Q", "race"), nx$race_id),
               run = ifelse(nx$is_qual, "Update data, then re-predict the race card: the qualification sets the field and (intraday cutoff, when it has a start time before the race) moves jump ratings", "update, then settle the card"),
               done = nx$page == "results", stringsAsFactors = FALSE))
  tl <- tl[!tl$done & tl$at > now - 3600, , drop = FALSE]
  tl <- tl[order(tl$at), , drop = FALSE]

  gaps <- races[!races$cancelled & races$results_expected <= now & races$page != "results", , drop = FALSE]
  old_dead <- if (is.null(processed)) NA_integer_ else
    sum(!processed$races$has_results & !processed$races$cancelled & processed$races$season < current_season() &
          is_individual_competition(processed$races$competition))

  acts <- if (length(actions)) actions[order(vapply(actions, `[[`, 0, "prio"))] else list()
  list(now = now, days = days, all_series = all_series, races = races, upcoming = upcoming, cards = cards, fresh = fr,
       actions = acts, timeline = tl, gaps = gaps, old_dead = old_dead, n_new_wc = n_new,
       prep = prep, prep_issues = unique(c(prepare_issues(index), prepare_row_issues(prep))))
}

render_plan_md <- function(p) {
  now <- p$now
  L <- c("# Planbook",
         "",
         sprintf("Generated %s by `isski.R plan` (offline). **Do not edit** — regenerate. Rules and commands: docs/RUNBOOK.md.",
                 format(now, "%Y-%m-%d %H:%M")),
         "Calendar times are recorded FIS values; venue-local interpretation is assumed. Publication checkpoints are assumed rules of thumb, not confirmed FIS release times. Missing event times use noon internally for existing action rules; noon is not a scheduled start. Card state, field source and saved prices are read from the calendar cache and the predictions folder; preparation never edits, renames or deletes a card.",
         "", "## Run now", "")
  if (!length(p$actions)) L <- c(L, "Nothing due. Next checkpoint below.") else
    for (a in p$actions) L <- c(L, sprintf("- %s  \n  `%s`", a$why, a$cmd))

  L <- c(L, "", "## Next checkpoints", "")
  tl <- utils::head(p$timeline, 10)
  if (nrow(tl)) {
    what <- gsub(" W ", " Women ", gsub(" M ", " Men ", tl$what, fixed = TRUE), fixed = TRUE)
    what <- gsub(" Q (", " qualification (FIS ", what, fixed = TRUE)
    what <- gsub(" race (", " race (FIS ", what, fixed = TRUE)
    L <- c(L, md_table(data.frame(`Assumed check time` = fmt_when(tl$at), `Check for` = what,
      `Next step if available` = tl$run, check.names = FALSE)))
  }
  else L <- c(L, "None in the horizon.")

  L <- c(L, "", sprintf("## Upcoming (%s, last 2 days + next %d days)",
                        if (p$all_series) "all series" else "WC/WSC/SFWC/OWG incl. qualifications", p$days), "")
  L <- c(L, weekend_plan_sections(p))

  if (length(p$prep_issues)) {
    L <- c(L, "", "## Preparation issues", "",
           "Reported only: `prepare` and `plan` never edit, rename or delete a card. Stale, duplicate or drifted cards are yours to confirm.", "",
           sprintf("- %s", p$prep_issues))
  }

  fr <- p$fresh
  L <- c(L, "", "## Freshness", "")
  if (!is.null(fr$kinds)) L <- c(L, md_table(data.frame(fetch = fr$kinds$kind, last = format(fr$kinds$last, "%Y-%m-%d %H:%M"),
                                                       age = vapply(seq_len(nrow(fr$kinds)), function(i) fmt_age(fr$kinds$last[i], now), ""),
                                                       `requests 24h` = fr$kinds$n_24h, `errors 24h` = fr$kinds$errors_24h,
                                                       check.names = FALSE)), "")
  L <- c(L,
         sprintf("- Calendar cache (oldest current-season event list): %s (refresh after %d h)", fmt_age(fr$cal_oldest, now), fr$refresh_h),
         sprintf("- data/processed built: %s", if (is.na(fr$processed_at)) "never" else paste(format(fr$processed_at, "%Y-%m-%d %H:%M"), "—", fmt_age(fr$processed_at, now))),
         paste0("- Models: ", paste(sprintf("%s as of %s (built %s)", fr$models$gender, fr$models$as_of,
                                            format(fr$models$built, "%Y-%m-%d %H:%M")), collapse = "; ")),
         sprintf("- Last backtest: %s; WC races with results since: %s (re-run at ~10)", fr$backtest %||% "none", p$n_new_wc))

  g <- p$gaps
  L <- c(L, "", "## Gaps (this season, results expected but not cached)", "")
  if (nrow(g)) L <- c(L, md_table(data.frame(date = g$date, venue = g$venue, G = g$gender, series = g$series,
                                            event = ifelse(g$is_qual, "Q", "race"), race_id = g$race_id, page = g$page,
                                            `last fetch` = ifelse(is.na(g$fetched_at), "never", format(g$fetched_at, "%Y-%m-%d %H:%M")),
                                            check.names = FALSE)))
  else L <- c(L, "None.")
  L <- c(L, "", sprintf("Older seasons: %s individual races without results (mostly qualifications FIS never posted; no longer re-fetched after 30 days).",
                        p$old_dead))
  paste(L, collapse = "\n")
}

write_plan <- function(p, path = path_in("docs", "PLANBOOK.md")) {
  txt <- render_plan_md(p)
  writeLines(txt, path, useBytes = TRUE)
  invisible(txt)
}
