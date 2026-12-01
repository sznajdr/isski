# Card preparation (offline).
#
# `isski.R prepare` turns cached-calendar competitions into race cards. It is a
# preview by default; `--write` creates only missing cards. Identity is the FIS
# race id: an existing card for that race is never edited, renamed, replaced or
# duplicated, so matchups, the startlist target, adjustments and comments stay
# the card author's. Times and hill details are never invented: FIS lists no
# start time for most future competitions, and cards do not store start times.

PREPARE_EVENT_TOKENS <- c(WC = "WC", GP = "GP", COC = "COC", WSC = "CHAMP", SFWC = "CHAMP", OWG = "CHAMP")
PREPARE_SERIES_LABELS <- c(WC = "World Cup", GP = "Grand Prix", COC = "Continental Cup",
                           WSC = "World Championships", SFWC = "Ski Flying World Championships",
                           OWG = "Olympic Winter Games")
PREPARE_DEFAULT_DAYS <- 14L

prepare_series_label <- function(series) {
  lab <- unname(PREPARE_SERIES_LABELS[as.character(series)])
  ifelse(is.na(lab), as.character(series), lab)
}

# Card event token for a calendar competition (read_card accepts WC|QUA|CHAMP|GP|COC).
prepare_event_token <- function(series, is_qual = FALSE) {
  if (isTRUE(is_qual)) return("QUA")
  unname(PREPARE_EVENT_TOKENS[as.character(series)])
}

# Minimal YAML scalar writer: bare when unambiguously safe, else single-quoted.
yaml_scalar <- function(x) {
  s <- as.character(x)
  if (length(s) != 1 || is.na(s)) return("''")
  if (grepl("^[A-Za-z0-9][A-Za-z0-9 ._/-]*$", s) && !grepl(": | #", s)) return(s)
  paste0("'", gsub("'", "''", s), "'")
}

# ---------------------------------------------------------------------------
# Card fields and text
# ---------------------------------------------------------------------------

# Generated facts only. NULL fields mean "cannot prepare this one", with the
# reason in `issues`. hill_size is informational: omitted when config/hills.csv
# does not know the venue/hill pair rather than guessed.
prepare_card_fields <- function(race, hills = load_hills()) {
  ev <- prepare_event_token(race$series, race$is_qual)
  if (is.na(ev))
    return(list(fields = NULL, issues = sprintf("series '%s' has no card event token (WC|QUA|CHAMP|GP|COC); not prepared",
                                                race$series)))
  ht <- as.character(race$hill_type)
  if (is.na(ht) || !nzchar(ht))
    return(list(fields = NULL, issues = sprintf("hill type missing in the calendar competition text ('%s'); add a card by hand",
                                                race$competition)))
  hs <- lookup_hill_size(race$venue, ht, hills)
  issues <- character(0)
  if (is.na(hs))
    issues <- c(issues, sprintf("hill size for %s %s Hill is not in config/hills.csv; card left without hill_size (ratings use hill type)",
                                race$venue, ht))
  f <- list(date = as.character(race$date), venue = as.character(race$venue), gender = as.character(race$gender),
            event = ev, hill_type = ht, race_id = as.character(race$race_id))
  if (!is.na(hs)) f$hill_size <- as.integer(hs)
  f$startlist <- "fis"
  f$matchups <- list()
  list(fields = f, issues = issues)
}

# Readable weekend context: the same venue/gender/series block, cached order.
prepare_weekend_label <- function(race, races) {
  same <- races[races$venue == race$venue & races$gender == race$gender & races$series == race$series, , drop = FALSE]
  if ("event_id" %in% names(races) && "event_id" %in% names(race) && !is.na(race$event_id %||% NA))
    same <- same[!is.na(same$event_id) & same$event_id == race$event_id, , drop = FALSE]
  if (!nrow(same)) same <- race
  same <- same[order(same$date, ifelse(is.na(same$time), "99:99", same$time), same$race_id), , drop = FALSE]
  sprintf("%s %s %s, %s..%s, FIS %s (cached order)", race$venue, race$gender, prepare_series_label(race$series),
          min(same$date), max(same$date), paste(same$race_id, collapse = ", "))
}

prepare_card_text <- function(race, fields, prepared, races) {
  hill <- if (is.null(fields$hill_size)) sprintf("%s Hill (size not in config/hills.csv)", fields$hill_type) else
    sprintf("%s Hill HS%s", fields$hill_type, fields$hill_size)
  time_txt <- if (is.na(race$time) || !nzchar(race$time)) "FIS lists no start time; none is assumed." else
    sprintf("Cached FIS start %s, venue local (assumed); cards do not store start times.", race$time)
  lines <- c(
    sprintf("# %s - %s %s%s, FIS race %s. %s.", fields$venue,
            if (identical(fields$gender, "M")) "Men's" else "Women's",
            prepare_series_label(race$series), if (isTRUE(race$is_qual)) " qualification" else "",
            fields$race_id, hill),
    sprintf("# Prepared from the cached FIS calendar (offline). %s", time_txt),
    sprintf("# Weekend (derived from the cached schedule): %s.", prepare_weekend_label(race, races)),
    "# Race order and qualification links are schedule assumptions, not FIS links.",
    "# Manual from here on: startlist target, matchups, adjustments, comments.",
    sprintf("date: %s", fields$date),
    sprintf("venue: %s", yaml_scalar(fields$venue)),
    sprintf("gender: %s", fields$gender),
    sprintf("event: %s", fields$event),
    sprintf("hill_type: %s", fields$hill_type),
    if (!is.null(fields$hill_size)) sprintf("hill_size: %d", as.integer(fields$hill_size)),
    sprintf("race_id: %s", yaml_scalar(fields$race_id)),
    "startlist: fis",
    "matchups: []"
  )
  if (length(prepared) && !is.null(prepared$at) && !is.na(prepared$at)) {
    lines <- c(lines, "prepared:",
      sprintf("  at: %s", yaml_scalar(prepared$at)),
      sprintf("  source: %s", yaml_scalar(prepared$source %||% "fis-calendar")),
      if (!is.null(prepared$calendar_fetched_at) && !is.na(prepared$calendar_fetched_at))
        sprintf("  calendar_fetched_at: %s", yaml_scalar(format(as.POSIXct(prepared$calendar_fetched_at), "%Y-%m-%d %H:%M"))),
      sprintf("  race_id: %s", yaml_scalar(prepared$race_id %||% fields$race_id)))
  }
  lines
}

# ---------------------------------------------------------------------------
# Existing cards: identity, drift, duplicates
# ---------------------------------------------------------------------------

prepare_card_files <- function() {
  f <- list.files(path_in("races"), pattern = "[.]ya?ml$", recursive = TRUE, full.names = TRUE)
  f[basename(f) != "TEMPLATE.yml"]
}

# Card fields that the calendar owns. hill_size is informational and may record
# the hill actually jumped, so it is deliberately not compared.
prepare_card_drift <- function(card, cr) {
  out <- character(0)
  if (!identical(as.character(card$date), as.character(cr$date)))
    out <- c(out, sprintf("calendar date is %s, card says %s", cr$date, card$date))
  if (!identical(as.character(venue_key(card$venue)), as.character(cr$venue)))
    out <- c(out, sprintf("calendar venue is %s, card says %s", cr$venue, venue_key(card$venue)))
  if (!identical(toupper(as.character(card$gender)), as.character(cr$gender)))
    out <- c(out, sprintf("calendar gender is %s, card says %s", cr$gender, toupper(card$gender)))
  tok <- prepare_event_token(cr$series, cr$is_qual)
  if (!is.na(tok) && !identical(as.character(card$event), tok))
    out <- c(out, sprintf("calendar competition maps to event %s, card says %s", tok, card$event))
  if (!identical(toupper(as.character(card$hill_type)), toupper(as.character(cr$hill_type))))
    out <- c(out, sprintf("calendar hill type is %s, card says %s", cr$hill_type, card$hill_type))
  out
}

prepare_card_index_empty <- function() {
  data.frame(file = character(), id = character(), declared_race_id = character(),
             resolved_race_id = character(), match = character(), n_candidates = integer(),
             race_known = logical(), duplicate = logical(), drift = character(),
             issues = character(), stringsAsFactors = FALSE)
}

# One row per card file. Identity: declared race_id first, then a unique
# (date, gender, venue, qualification) match. Nothing is resolved silently:
# ambiguous or missing matches are reported.
prepare_card_index <- function(races, files = prepare_card_files()) {
  if (!length(files)) return(prepare_card_index_empty())
  root <- isski_root()
  add_issue <- function(x, msg) ifelse(is.na(x) | !nzchar(x), msg, paste(x, msg, sep = "; "))
  rows <- lapply(files, function(f) {
    rel <- sub(paste0("^", root, "/"), "", normalizePath(f, winslash = "/"))
    card <- tryCatch(read_card(f), error = function(e) e)
    if (inherits(card, "error"))
      return(data.frame(file = rel, id = tools::file_path_sans_ext(basename(f)), declared_race_id = NA_character_,
                        resolved_race_id = NA_character_, match = "none", n_candidates = 0L, race_known = FALSE,
                        duplicate = FALSE, drift = NA_character_,
                        issues = paste("card does not parse:", conditionMessage(card)), stringsAsFactors = FALSE))
    declared <- if (!is.null(card$race_id)) as.character(card$race_id) else NA_character_
    resolved <- NA_character_; match <- "none"; n <- 0L
    if (!is.na(declared)) {
      resolved <- declared; match <- "race_id"
    } else {
      want_qual <- identical(toupper(as.character(card$event)), "QUA")
      cand <- races[races$date == card$date & races$gender == toupper(as.character(card$gender)) &
                      races$is_qual == want_qual & races$venue == venue_key(card$venue), , drop = FALSE]
      n <- nrow(cand)
      if (n == 1L) { resolved <- as.character(cand$race_id[1]); match <- "fields" } else if (n > 1L) match <- "ambiguous"
    }
    known <- !is.na(resolved) && resolved %in% races$race_id
    issues <- character(0)
    drift <- character(0)
    if (is.na(declared) && identical(match, "none"))
      issues <- c(issues, "no race_id and no matching calendar race; add race_id")
    if (identical(match, "ambiguous"))
      issues <- c(issues, sprintf("%d calendar races match the card fields; add race_id", n))
    if (!is.na(declared) && !known)
      issues <- c(issues, sprintf("FIS race %s is not in the cached calendar (moved, renumbered or cancelled); confirm and edit the card",
                                  declared))
    if (known) {
      cr <- races[races$race_id == resolved, , drop = FALSE][1, ]
      drift <- prepare_card_drift(card, cr)
      for (d in drift) issues <- c(issues, d)
    }
    data.frame(file = rel, id = card$id %||% tools::file_path_sans_ext(basename(f)),
               declared_race_id = declared, resolved_race_id = resolved, match = match, n_candidates = n,
               race_known = known, duplicate = FALSE, drift = paste(drift, collapse = "; "),
               issues = paste(issues, collapse = "; "), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  key <- ifelse(is.na(out$resolved_race_id), paste0("file:", out$file), out$resolved_race_id)
  out$duplicate <- ave(rep(1L, nrow(out)), key, FUN = sum) > 1
  out$issues[out$duplicate] <- add_issue(out$issues[out$duplicate], "duplicate card for the same FIS race")
  out
}

prepare_issues <- function(index) {
  if (is.null(index) || !nrow(index)) return(character(0))
  txt <- ifelse(is.na(index$issues), "", index$issues)
  if (!any(nzchar(txt))) return(character(0))
  sprintf("%s: %s", index$file[nzchar(txt)], txt[nzchar(txt)])
}

# ---------------------------------------------------------------------------
# Field source and saved prices
# ---------------------------------------------------------------------------

# FIS-sourced field state for a competition, using the same resolver as predict
# (fis > fis_qual > fis_qual_entries). NULL source means no FIS field is cached;
# pricing would then fall back to `previous`.
prepare_field_status <- function(race, processed) {
  if (is.null(processed))
    return(list(source = NA_character_, n = NA_integer_, source_race = NA_character_,
                note = "data/processed not loaded; run build"))
  card <- list(date = as.Date(race$date), venue = as.character(race$venue), gender = as.character(race$gender),
               event = prepare_event_token(race$series, race$is_qual), race_id = as.character(race$race_id),
               hill_type = as.character(race$hill_type))
  got <- tryCatch(fis_startlist(card, processed), error = function(e) e)
  if (inherits(got, "error"))
    return(list(source = NA_character_, n = NA_integer_, source_race = NA_character_,
                note = paste("field check failed:", conditionMessage(got))))
  if (is.null(got))
    return(list(source = NA_character_, n = 0L, source_race = NA_character_, note = NA_character_))
  list(source = got$source, n = length(got$codes), source_race = as.character(got$race_id), note = NA_character_)
}

prepare_prices <- function(card_id) {
  mf <- file.path(path_in("outputs", "predictions"), card_id, "current-prediction", "meta.yml")
  if (!file.exists(mf)) return(list(source = NA_character_, created = NA_character_))
  m <- tryCatch(yaml::read_yaml(mf), error = function(e) list())
  list(source = m$startlist %||% NA_character_, created = m$created %||% NA_character_)
}

# A saved forecast is always reported as saved; the label names the field it was
# priced on. A bare "ready" never appears without its source.
prepare_price_label <- function(price_source, best_source) {
  if (is.null(price_source) || is.na(price_source) || !nzchar(price_source)) return("none")
  if (!is.na(best_source) && (STARTLIST_RANK[best_source] %||% 0) > (STARTLIST_RANK[price_source] %||% 0))
    return(sprintf("re-price (%s available)", best_source))
  sprintf("priced (%s)", price_source)
}

# ---------------------------------------------------------------------------
# Window
# ---------------------------------------------------------------------------

# Contiguous calendar race-date blocks: consecutive dates (gap <= 1 day) form one
# weekend, so Thursday-to-Sunday schedules stay together.
prepare_blocks <- function(dates) {
  d <- sort(unique(as.Date(dates)))
  if (!length(d)) return(list())
  grp <- cumsum(c(TRUE, diff(as.numeric(d)) > 1))
  unname(lapply(split(d, grp), function(x) list(from = min(x), to = max(x), dates = x)))
}

prepare_window <- function(dates, today = Sys.Date(), days = PREPARE_DEFAULT_DAYS,
                           from = NULL, to = NULL, weekend = NULL) {
  if (!is.null(weekend)) {
    d <- as.Date(weekend)
    if (is.na(d)) stop("--weekend needs a date (YYYY-MM-DD)", call. = FALSE)
    blocks <- prepare_blocks(dates)
    hit <- Filter(function(b) d >= b$from && d <= b$to, blocks)
    if (!length(hit)) {
      froms <- as.Date(vapply(blocks, function(b) as.character(b$from), ""))
      avail <- paste(vapply(utils::head(blocks[order(abs(as.numeric(d - froms)))], 3),
                            function(b) sprintf("%s..%s", b$from, b$to), ""), collapse = "; ")
      stop(sprintf("no race weekend contains %s; nearest blocks: %s", d, avail), call. = FALSE)
    }
    from <- hit[[1]]$from; to <- hit[[1]]$to
  } else if (!is.null(from) || !is.null(to)) {
    from <- if (!is.null(from)) as.Date(from) else as.Date(today)
    to <- if (!is.null(to)) as.Date(to) else from + days
  } else {
    from <- as.Date(today); to <- as.Date(today) + days
  }
  if (any(is.na(c(from, to)))) stop("invalid --from/--to date", call. = FALSE)
  if (to < from) stop("--to is before --from", call. = FALSE)
  if (from < today) from <- as.Date(today)
  if (to < from) stop("that window is already past", call. = FALSE)
  list(from = from, to = to)
}

# ---------------------------------------------------------------------------
# Preview rows
# ---------------------------------------------------------------------------

prepare_rows_empty <- function() {
  data.frame(date = as.Date(character()), time = character(), venue = character(), gender = character(),
             is_qual = logical(), series = character(), race_id = character(), competition = character(),
             hill_type = character(), hill_size = integer(), event = character(), card_state = character(),
             card_id = character(), card_file = character(), planned_path = character(),
             field_source = character(), field_n = integer(), field_race = character(), field_note = character(),
             prices = character(), price_source = character(), price_created = character(),
             issues = character(), text = character(), writable = logical(), stringsAsFactors = FALSE)
}

# One calendar competition. card_state is one of:
#   existing     a card resolves to this FIS race
#   missing      no card; --write creates planned_path
#   duplicate    several cards claim this race (never written)
#   path-taken   the planned path holds another card (never overwritten)
#   not cardable no fields can be generated (see issues)
#   cancelled    the cached calendar marks it cancelled
prepare_row <- function(race, races, index, processed, now, calendar_fetched_at) {
  rid <- as.character(race$race_id)
  fm <- prepare_card_fields(race)
  issues <- fm$issues
  hit <- index[!is.na(index$resolved_race_id) & index$resolved_race_id == rid, , drop = FALSE]
  state <- "missing"; card_file <- NA_character_; planned <- card_name_for(race)
  if (isTRUE(race$cancelled)) {
    state <- "cancelled"
    if (nrow(hit)) {
      card_file <- paste(hit$file, collapse = ", ")
      issues <- c(issues, "a card exists for a cancelled competition; confirm it and delete it yourself")
    } else issues <- c(issues, "the cached calendar marks this competition cancelled; no card is prepared")
  } else if (nrow(hit) > 1L) {
    state <- "duplicate"; card_file <- paste(hit$file, collapse = ", ")
    issues <- c(issues, sprintf("%d cards claim FIS race %s; keep one", nrow(hit), rid))
  } else if (nrow(hit) == 1L) {
    state <- "existing"; card_file <- hit$file[1]
    if (nzchar(hit$issues[1])) issues <- c(issues, hit$issues[1])
    if (identical(hit$match[1], "fields")) issues <- c(issues, sprintf("card has no race_id; add `race_id: %s`", rid))
  } else if (is.null(fm$fields)) {
    state <- "not cardable"
  } else if (file.exists(path_in(planned))) {
    state <- "path-taken"
    issues <- c(issues, sprintf("%s exists but does not resolve to FIS race %s; free the path or edit that card", planned, rid))
  }
  fs <- prepare_field_status(race, processed)
  if (is.na(fs$source) && identical(race$page %||% NA_character_, "startlist"))
    issues <- c(issues, "FIS start list is cached but not in data/processed; run build")
  prices <- if (nrow(hit) == 1L) prepare_prices(hit$id[1]) else list(source = NA_character_, created = NA_character_)
  txt <- NA_character_
  if (identical(state, "missing") && !is.null(fm$fields)) {
    prepared <- list(at = format(now, "%Y-%m-%d %H:%M"), source = "fis-calendar",
                     calendar_fetched_at = calendar_fetched_at, race_id = rid)
    txt <- paste(prepare_card_text(race, fm$fields, prepared, races), collapse = "\n")
  }
  data.frame(date = as.Date(race$date), time = as.character(race$time %||% NA_character_),
             venue = as.character(race$venue), gender = as.character(race$gender), is_qual = isTRUE(race$is_qual),
             series = as.character(race$series), race_id = rid, competition = as.character(race$competition),
             hill_type = as.character(race$hill_type), hill_size = as.integer(race$hill_size),
             event = prepare_event_token(race$series, race$is_qual), card_state = state,
             card_id = if (nrow(hit) == 1L) hit$id[1] else NA_character_, card_file = card_file,
             planned_path = planned, field_source = as.character(fs$source %||% NA_character_),
             field_n = as.integer(fs$n %||% NA_integer_), field_race = as.character(fs$source_race %||% NA_character_),
             field_note = as.character(fs$note %||% NA_character_),
             prices = prepare_price_label(prices$source, fs$source),
             price_source = as.character(prices$source %||% NA_character_),
             price_created = as.character(prices$created %||% NA_character_),
             issues = paste(issues, collapse = "; "), text = txt, writable = FALSE, stringsAsFactors = FALSE)
}

# `write_from` marks which rows `--write` may act on: the planbook displays a few
# past days for context but only prepares from today.
prepare_rows <- function(races, index, from, to, include_quals = FALSE, all_series = FALSE,
                         processed = NULL, now = Sys.time(), calendar_fetched_at = NA,
                         write_from = from) {
  r <- races[!is.na(races$date) & races$date >= from & races$date <= to, , drop = FALSE]
  if (!all_series) r <- r[r$series %in% PLAN_MAIN_SERIES, , drop = FALSE]
  if (!include_quals) r <- r[!r$is_qual, , drop = FALSE]
  r <- r[order(r$date, ifelse(is.na(r$time), "99:99", r$time), r$venue, r$gender, r$race_id), , drop = FALSE]
  if (!nrow(r)) return(prepare_rows_empty())
  out <- lapply(seq_len(nrow(r)), function(i)
    prepare_row(r[i, , drop = FALSE], races, index, processed, now, calendar_fetched_at))
  out <- do.call(rbind, out)
  out$writable <- out$card_state == "missing" & out$date >= as.Date(write_from)
  out
}

# Everything the preview and the planbook need, as data.
prepare_collect <- function(cfg, days = PREPARE_DEFAULT_DAYS, from = NULL, to = NULL, weekend = NULL,
                            include_quals = FALSE, all_series = FALSE, now = Sys.time(),
                            processed = NULL, races = NULL, index = NULL, fresh = NULL, display_from = NULL) {
  if (is.null(races)) races <- plan_races(cfg, now)
  if (is.null(index)) index <- prepare_card_index(races)
  if (is.null(fresh)) fresh <- plan_freshness(cfg, now)
  today <- as.Date(format(now, "%Y-%m-%d"))
  win <- prepare_window(races$date, today = today, days = days, from = from, to = to, weekend = weekend)
  if (is.null(processed)) processed <- tryCatch(load_processed(), error = function(e) NULL)
  rows_from <- if (!is.null(display_from)) min(as.Date(display_from), win$from) else win$from
  rows <- prepare_rows(races, index, rows_from, win$to, include_quals, all_series, processed, now,
                       fresh$cal_oldest, write_from = win$from)
  list(now = now, from = win$from, to = win$to, races = races, index = index, rows = rows,
       calendar_age_h = if (is.na(fresh$cal_oldest)) NA_real_ else
         as.numeric(difftime(now, fresh$cal_oldest, units = "hours")),
       refresh_h = cfg$fetch$refresh_hours %||% 12, processed_loaded = !is.null(processed),
       all_series = all_series, include_quals = include_quals)
}

prepare_row_issues <- function(prep) {
  rows <- prep$rows
  if (is.null(rows) || !nrow(rows)) return(character(0))
  keep <- rows$card_state != "existing" & !is.na(rows$issues) & nzchar(rows$issues)
  if (!any(keep)) return(character(0))
  sprintf("%s FIS %s: %s", rows$date[keep], rows$race_id[keep], rows$issues[keep])
}

# ---------------------------------------------------------------------------
# Write
# ---------------------------------------------------------------------------

# Create only `missing` rows. Anything already on disk is never overwritten and
# never deleted; the caller reports skipped paths.
prepare_write <- function(rows) {
  if (is.null(rows) || !nrow(rows)) return(list(created = character(0), skipped = character(0)))
  w <- if ("writable" %in% names(rows)) rows$writable %in% TRUE else rep(TRUE, nrow(rows))
  todo <- rows[w & rows$card_state == "missing" & !is.na(rows$text), , drop = FALSE]
  created <- character(0); skipped <- character(0)
  if (is.null(todo) || !nrow(todo)) return(list(created = created, skipped = skipped))
  for (i in seq_len(nrow(todo))) {
    rel <- todo$planned_path[i]
    if (!grepl("^races/[0-9]{4}/[A-Za-z0-9_.-]+[.]yml$", rel))
      stop("refusing to write unexpected path: ", rel, call. = FALSE)
    p <- path_in(rel)
    if (file.exists(p)) { skipped <- c(skipped, rel); next }
    ensure_dir(dirname(p))
    tmp <- paste0(p, ".tmp")
    # Binary write: LF endings like the existing cards, UTF-8 without BOM.
    con <- file(tmp, open = "wb")
    writeBin(charToRaw(enc2utf8(paste0(todo$text[i], "\n"))), con)
    close(con)
    if (!file.rename(tmp, p)) {
      if (file.exists(tmp)) file.remove(tmp)
      stop("cannot write ", rel, call. = FALSE)
    }
    created <- c(created, rel)
  }
  list(created = created, skipped = skipped)
}

# ---------------------------------------------------------------------------
# Console output
# ---------------------------------------------------------------------------

prepare_preview_text <- function(p) {
  head <- sprintf("Preparation window: %s .. %s (%s, %s).",
                  p$from, p$to, if (p$all_series) "all series" else "WC/WSC/SFWC/OWG",
                  if (p$include_quals) "qualifications included" else "races only")
  if (!p$processed_loaded)
    head <- c(head, "Field check unavailable: data/processed is not built (run `isski.R build`). Cards can still be prepared.")
  if (!is.na(p$calendar_age_h) && p$calendar_age_h > p$refresh_h)
    head <- c(head, sprintf("Calendar cache is %.0f h old (refresh after %d h); dates may have moved. Refreshing is a separate, explicit step (`isski.R update`).",
                            p$calendar_age_h, p$refresh_h))
  rows <- p$rows
  if (is.null(rows) || !nrow(rows)) return(c(head, "", "No competition in this window."))
  cols <- c("date", "venue", "G", "kind", "FIS", "hill", "HS", "time", "card", "field", "prices")
  fmt <- "%-14s %-17s %-1s %-4s %-5s %-6s %-4s %-6s %-11s %-16s %s"
  tab <- c(sprintf(fmt, cols[1], cols[2], cols[3], cols[4], cols[5], cols[6], cols[7], cols[8], cols[9], cols[10], cols[11]),
           vapply(seq_len(nrow(rows)), function(i) {
             r <- rows[i, ]
             sprintf(fmt, english_date(r$date), r$venue, r$gender, if (r$is_qual) "qual" else "race", r$race_id,
                     r$hill_type, if (is.na(r$hill_size)) "?" else as.character(r$hill_size),
                     if (is.na(r$time)) "-" else r$time, r$card_state,
                     if (is.na(r$field_source)) "none" else r$field_source, r$prices)
           }, ""))
  make <- rows[rows$writable %in% TRUE & rows$card_state == "missing", , drop = FALSE]
  have <- rows[!is.na(rows$card_file) & rows$card_state %in% c("existing", "cancelled", "duplicate"), , drop = FALSE]
  L <- c(head, "", tab, "")
  if (nrow(make)) {
    L <- c(L, "Would create with --write:", sprintf("  %s  (FIS %s, %s %s)", make$planned_path, make$race_id, make$venue, make$gender), "")
  } else L <- c(L, "Would create with --write: nothing (every competition in this window has a card).", "")
  if (nrow(have)) {
    L <- c(L, "Cards that resolve to this window:", sprintf("  FIS %s -> %s", have$race_id, have$card_file), "")
  }
  iss <- unique(c(prepare_issues(p$index), prepare_row_issues(p)))
  if (length(iss)) L <- c(L, "Issues:", sprintf("  - %s", iss), "")
  else L <- c(L, "Issues: none.", "")
  if (nrow(make)) L <- c(L, sprintf("Next: & $R isski.R prepare --weekend %s --write", min(make$date)))
  else L <- c(L, "Next: price a card when its field is out (`isski.R plan` shows which).")
  L
}

prepare_cli <- function(args, cfg, now = Sys.time()) {
  value <- function(flag, default) {
    i <- match(flag, args)
    if (is.na(i)) return(default)
    if (i == length(args) || startsWith(args[i + 1], "--")) stop("Value required: ", flag, call. = FALSE)
    args[i + 1]
  }
  allowed <- c("--days", "--from", "--to", "--weekend", "--all", "--include-quals", "--write")
  if (any(startsWith(args, "--") & !args %in% allowed))
    stop("unknown prepare option (allowed: ", paste(allowed, collapse = ", "), ")", call. = FALSE)
  days <- as.integer(value("--days", as.character(PREPARE_DEFAULT_DAYS)))
  if (is.na(days) || days < 0) stop("--days must be a non-negative integer", call. = FALSE)
  from <- value("--from", NULL)
  to <- value("--to", NULL)
  weekend <- value("--weekend", NULL)
  p <- prepare_collect(cfg, days = days, from = from, to = to, weekend = weekend,
                       include_quals = "--include-quals" %in% args,
                       all_series = "--all" %in% args, now = now)
  cat(paste(prepare_preview_text(p), collapse = "\n"), "\n", sep = "")
  if ("--write" %in% args) {
    w <- prepare_write(p$rows)
    cat("\n")
    if (!length(w$created)) {
      cat("No card created: nothing missing in this window", if (length(w$skipped)) sprintf(" (%d path(s) already on disk)", length(w$skipped)) else "", ".\n", sep = "")
    } else {
      cat(sprintf("Created %d card(s):\n", length(w$created)))
      for (f in w$created) cat("  ", f, "\n", sep = "")
      cat("Existing cards were not touched. Next: & $R isski.R plan\n")
    }
  }
  invisible(p)
}