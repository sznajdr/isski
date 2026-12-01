# FIS data access.
#
# Calendar (events -> competitions) uses fisdata::query_events / query_competitions,
# which work as of 2026-11-24. Race result pages are parsed by our own rvest parser
# (parse_race_html) because fisdata::query_race is broken since the 2026-27 FIS page
# change (duplicate `rank`/`round` columns; upstream main 0.2.0.9004 also fails).
#
# Everything is cache-first: a finished race is fetched once and stored as a parsed
# RDS under data/raw/races/<race_id>.rds. Tests never hit the network.

FIS_RESULTS_URL <- "https://www.fis-ski.com/DB/general/results.html?sectorcode=JP&raceid=%s"
FIS_UA <- "Mozilla/5.0 (Windows NT 10.0; Win64; x64) isski/0.1 (personal research; polite 1 req per 1.5 s)"

.fetch_state <- new.env(parent = emptyenv())
.fetch_state$last_call <- 0
.fetch_state$n_calls <- 0

polite_wait <- function(delay) {
  elapsed <- as.numeric(Sys.time()) - .fetch_state$last_call
  if (elapsed < delay) Sys.sleep(delay - elapsed)
  .fetch_state$last_call <- as.numeric(Sys.time())
  .fetch_state$n_calls <- .fetch_state$n_calls + 1
  invisible(NULL)
}

# Run a network call with polite delay and simple retry/backoff.
with_network <- function(expr_fn, cfg, what = "", abort_if = NULL) {
  delay <- cfg$fetch$delay_seconds %||% 1.5
  tries <- cfg$fetch$max_retries %||% 3
  last_err <- NULL
  for (i in seq_len(tries)) {
    polite_wait(delay)
    res <- tryCatch(expr_fn(), error = function(e) e)
    if (!inherits(res, "error")) return(res)
    last_err <- res
    if (!is.null(abort_if) && isTRUE(abort_if(res))) stop(res)
    log_msg("network error (", what, ") try ", i, "/", tries, ": ", conditionMessage(res), .level = "WARN")
    Sys.sleep(delay * 2^i)
  }
  stop(last_err)
}

http_get_text <- function(url, cfg) {
  with_network(function() {
    r <- httr::GET(url, httr::user_agent(FIS_UA), httr::timeout(cfg$fetch$timeout_seconds %||% 60))
    httr::stop_for_status(r)
    httr::content(r, as = "text", encoding = "UTF-8")
  }, cfg, what = url)
}

append_fetch_log <- function(kind, id, status, n = NA_integer_, note = "") {
  f <- path_in("data", "raw", "fetch_log.csv")
  ensure_dir(dirname(f))
  row <- data.frame(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), kind = kind, id = as.character(id),
                    status = status, n = n, note = substr(gsub("[\r\n,]", " ", note), 1, 200))
  utils::write.table(row, f, sep = ",", row.names = FALSE, col.names = !file.exists(f), append = file.exists(f))
}

# ---------------------------------------------------------------------------
# Race page parser
# ---------------------------------------------------------------------------

.num <- function(x) suppressWarnings(as.numeric(gsub(",", ".", trimws(x))))
.int <- function(x) suppressWarnings(as.integer(trimws(x)))

status_from_heading <- function(h) {
  h <- tolower(trimws(h %||% ""))
  if (grepl("disqualif", h)) return("DSQ")
  if (grepl("did not start|not started", h)) return("DNS")
  if (grepl("did not finish", h)) return("DNF")
  if (grepl("not qualified|did not qualify", h)) return("DNQ")
  if (!nzchar(h)) return("UNK")
  toupper(gsub("[^a-z]+", "_", h))
}

# Column layout of the results table, read from its header labels so that pages
# without e.g. a Bib column still parse. Returns a named integer vector of positions.
DEFAULT_COLMAP <- c(rank = 1L, bib = 2L, fis_code = 3L, name = 4L, birth_year = 5L, nation = 6L,
                    rounds = 7L, points = 8L, diff = 9L)

header_colmap <- function(doc) {
  labs <- gsub("\\s+", " ", trimws(rvest::html_text(rvest::html_elements(doc, ".thead .g-row > div"))))
  start <- match("Rank", labs)
  if (is.na(start)) return(DEFAULT_COLMAP)
  labs <- tolower(labs[start:length(labs)])
  end <- which(grepl("diff", labs))[1]
  if (!is.na(end)) labs <- labs[seq_len(end)]
  key <- vapply(labs, function(l) {
    if (l == "rank") "rank"
    else if (l == "bib") "bib"
    else if (grepl("fis code", l)) "fis_code"
    else if (l %in% c("athlete", "name")) "name"
    else if (l %in% c("year", "born")) "birth_year"
    else if (l %in% c("nation", "nat.")) "nation"
    else if (grepl("^round", l) || grepl("distance", l)) "rounds"
    else if (grepl("tot", l) || l == "points") "points"
    else if (grepl("diff", l)) "diff"
    else paste0("x_", l)
  }, character(1))
  pos <- seq_along(key)
  names(pos) <- key
  pos <- pos[!duplicated(names(pos))]
  if (!all(c("rank", "fis_code", "name") %in% names(pos))) return(DEFAULT_COLMAP)
  pos
}

parse_result_row <- function(row, colmap = DEFAULT_COLMAP) {
  cells <- rvest::html_elements(row, xpath = "./div/div[contains(@class,'justify-sb')]/div")
  txt <- gsub("\\s+", " ", trimws(rvest::html_text(cells)))
  cell <- function(k) {
    i <- colmap[k]
    if (is.na(i) || i > length(txt)) NA_character_ else txt[i]
  }
  href <- rvest::html_attr(row, "href") %||% ""
  comp_id <- sub(".*competitorid=([0-9]+).*", "\\1", href)
  if (identical(comp_id, href)) comp_id <- NA_character_
  rounds <- rvest::html_elements(row, ".split-row__item")
  rr <- lapply(rounds, function(s) {
    v <- trimws(rvest::html_text(rvest::html_elements(s, xpath = "./div/div")))
    c(round = .int(v[1]), dist = .num(v[2]), pts = .num(v[3]), round_rank = .int(v[4]))
  })
  get_r <- function(k, field) if (length(rr) >= k) unname(rr[[k]][field]) else NA_real_
  data.frame(
    rank = .int(cell("rank")),
    bib = .int(cell("bib")),
    fis_code = trimws(cell("fis_code")),
    name = cell("name"),
    birth_year = .int(cell("birth_year")),
    nation = cell("nation"),
    dist1 = get_r(1, "dist"), pts1 = get_r(1, "pts"), round_rank1 = as.integer(get_r(1, "round_rank")),
    dist2 = get_r(2, "dist"), pts2 = get_r(2, "pts"), round_rank2 = as.integer(get_r(2, "round_rank")),
    points = .num(cell("points")),
    competitor_id = comp_id,
    stringsAsFactors = FALSE
  )
}

# What the page shows. Before a race FIS serves the START LIST on the same results
# URL (measured 2026-11-28 on race 7802: <title> "... Start List - Ruka ...",
# <h3 class="heading_l3">start list</h3>, columns "Order Bib FIS code Athlete Year
# Nation"); finished races say "official results". Returns startlist|results|unknown.
page_type_of <- function(doc) {
  h3 <- tolower(trimws(rvest::html_text(rvest::html_elements(doc, "h3.heading_l3"))))
  if (any(h3 == "start list")) return("startlist")
  if (any(grepl("results", h3))) return("results")
  title <- tolower(rvest::html_text(rvest::html_element(doc, "title")) %||% "")
  if (grepl("start list", title)) return("startlist")
  if (grepl("results", title)) return("results")
  "unknown"
}

# Start-list rows must never look like results. The "Order" column lands in `rank`
# (no "Rank" header -> default column map), so a start list would be ingested as a
# finished race ranked by start order. Rule: page_type startlist, OR ranked rows
# with no points, no round points and no distances at all (older cached pages carry
# no page_type; all 24 such pages in the 2026-11-28 cache have rank == bib order).
# Start rows keep their order in `start_order`, rank NA, status "START".
classify_startlist <- function(results, page_type = NA_character_) {
  if (is.null(results) || !nrow(results)) return(results)
  if (!"start_order" %in% names(results)) results$start_order <- rep(NA_integer_, nrow(results))
  no_scores <- all(is.na(results$points)) && all(is.na(results$pts1)) && all(is.na(results$dist1))
  is_start <- identical(page_type, "startlist") || (any(!is.na(results$rank)) && no_scores)
  if (!is_start) return(results)
  results$start_order <- results$rank
  results$rank <- NA_integer_
  results$status <- "START"
  results
}

# Missing attachment_schema means a legacy cache was never inspected for links.
# Preserve labels verbatim apart from surrounding whitespace; classify only later.
parse_attachment_links <- function(doc) {
  els <- rvest::html_elements(doc, "[data-ga-download]")
  label <- trimws(rvest::html_attr(els, "data-ga-download"))
  url <- trimws(rvest::html_attr(els, "data-link"))
  valid <- !is.na(label) & nzchar(label) & !is.na(url) &
    grepl("^https://[^[:space:]]+$", url)
  links <- unique(data.frame(label = label[valid], url = url[valid], stringsAsFactors = FALSE))
  rownames(links) <- NULL
  list(links = links, rejected = sum(!valid), duplicates = sum(valid) - nrow(links))
}

parse_race_html <- function(html, race_id = NA_character_) {
  doc <- if (inherits(html, "xml_document")) html else xml2::read_html(html)
  page_type <- page_type_of(doc)
  kind <- trimws(rvest::html_text(rvest::html_element(doc, ".event-header__kind")))
  h1 <- trimws(rvest::html_text(rvest::html_element(doc, "h1")))
  date_txt <- trimws(rvest::html_text(rvest::html_element(doc, ".event-header__date")))
  date_txt <- sub("\\s{2,}.*$", "", date_txt)
  date <- suppressWarnings(as.Date(date_txt, format = "%B %d, %Y"))
  if (is.na(date)) {
    # Locale-independent fallback ("November 22, 2026")
    m <- match(tolower(sub(" .*", "", date_txt)), tolower(month.name))
    d <- regmatches(date_txt, regexpr("[0-9]{1,2}(?=,)", date_txt, perl = TRUE))
    y <- regmatches(date_txt, regexpr("[0-9]{4}", date_txt))
    if (!is.na(m) && length(d) && length(y)) date <- as.Date(sprintf("%s-%02d-%02d", y, m, as.integer(d)))
  }

  all_rows <- rvest::html_elements(doc, "a.table-row")
  main_rows <- rvest::html_elements(doc, "#events-info-results a.table-row")
  main_href <- rvest::html_attr(main_rows, "href")

  colmap <- header_colmap(doc)
  main <- if (length(main_rows)) do.call(rbind, lapply(main_rows, parse_result_row, colmap = colmap)) else NULL
  if (!is.null(main)) main$status <- ifelse(is.na(main$rank), "UNK", "OK")

  extra_idx <- which(!(rvest::html_attr(all_rows, "href") %in% main_href))
  extra <- NULL
  if (length(extra_idx)) {
    extra <- do.call(rbind, lapply(extra_idx, function(k) {
      r <- parse_result_row(all_rows[[k]], colmap = colmap)
      heading <- rvest::html_text(rvest::html_element(all_rows[[k]],
        xpath = "preceding::div[contains(concat(' ', normalize-space(@class), ' '), ' g-xs-24 bold ')][1]"))
      r$rank <- NA_integer_
      r$status <- status_from_heading(heading)
      r
    }))
  }
  results <- rbind(main, extra)
  if (is.null(results)) {
    results <- data.frame(rank = integer(), bib = integer(), fis_code = character(), name = character(),
                          birth_year = integer(), nation = character(), dist1 = numeric(), pts1 = numeric(),
                          round_rank1 = integer(), dist2 = numeric(), pts2 = numeric(), round_rank2 = integer(),
                          points = numeric(), competitor_id = character(), status = character(),
                          stringsAsFactors = FALSE)
  }
  results$start_order <- rep(NA_integer_, nrow(results))
  results <- classify_startlist(results, page_type)
  results$race_id <- rep(as.character(race_id), nrow(results))
  attachments <- parse_attachment_links(doc)
  list(
    attachment_schema = 1L,
    attachments = attachments$links,
    attachment_diagnostics = attachments[c("rejected", "duplicates")],
    meta = list(race_id = as.character(race_id), kind = kind, place_header = h1, date = date,
                page_type = page_type),
    results = results
  )
}

# Page type of a cached object, also for caches written before page_type existed.
cached_page_type <- function(obj) {
  if (is.null(obj)) return("none")
  r <- classify_startlist(obj$results, obj$meta$page_type %||% NA_character_)
  if (!nrow(r)) return("empty")
  if (any(!is.na(r$rank))) return("results")
  if (any(r$status == "START")) return("startlist")
  "empty"
}

# ---------------------------------------------------------------------------
# Race results (cache-first)
# ---------------------------------------------------------------------------

race_cache_path <- function(race_id) path_in("data", "raw", "races", paste0(race_id, ".rds"))

# A cached race is final when it has ranked rows and the race is >= 2 days old
# (start-list rows are not ranked, see classify_startlist). A page that was already
# `dead_after_days` old when fetched and still had no results is final too: FIS will
# not post them any more (39 empty + 24 start-list-only old qualification pages in
# the 2026-11-28 cache were otherwise re-fetched on every `fetch`).
race_cache_is_final <- function(obj, race_date = NA, dead_after_days = 30) {
  if (is.null(obj)) return(FALSE)
  r <- classify_startlist(obj$results, obj$meta$page_type %||% NA_character_)
  has_rows <- nrow(r) > 0 && any(!is.na(r$rank))
  d <- obj$meta$date %||% race_date
  if (is.na(d) || !nzchar(as.character(d))) d <- race_date
  if (is.null(d) || is.na(d)) return(FALSE)
  d <- as.Date(d)
  if (has_rows) return((Sys.Date() - d) >= 2)
  fa <- obj$fetched_at %||% NA
  !is.na(fa) && (as.Date(fa) - d) >= dead_after_days
}

# `ahead_days`: allow fetching pages of races up to that many days ahead (start
# lists; FIS publishes them on the results URL before the race). Default 0 = never
# fetch a future race.
fetch_race <- function(race_id, cfg, race_date = NA, force = FALSE, offline = FALSE, ahead_days = 0) {
  race_id <- as.character(race_id)
  p <- race_cache_path(race_id)
  cached <- read_rds_or(p)
  if (!force && race_cache_is_final(cached, race_date)) return(cached)
  if (offline) return(cached)
  if (!is.na(race_date) && as.Date(race_date) > Sys.Date() + ahead_days) return(cached)
  html <- tryCatch(http_get_text(sprintf(FIS_RESULTS_URL, race_id), cfg), error = function(e) e)
  if (inherits(html, "error")) {
    append_fetch_log("race", race_id, "error", note = conditionMessage(html))
    return(cached)
  }
  parsed <- tryCatch(parse_race_html(html, race_id), error = function(e) e)
  if (inherits(parsed, "error")) {
    bad <- path_in("data", "raw", "parse_failures", paste0(race_id, ".html"))
    ensure_dir(dirname(bad))
    writeLines(html, bad, useBytes = TRUE)
    append_fetch_log("race", race_id, "parse_error", note = conditionMessage(parsed))
    return(cached)
  }
  parsed$fetched_at <- Sys.time()
  atomic_save_rds(parsed, p)
  append_fetch_log("race", race_id, "ok", n = nrow(parsed$results), note = cached_page_type(parsed))
  parsed
}

# Start lists for races in [today, today + days]: one polite call per race whose
# page is not final yet and was not fetched in the last `min_age_minutes` (so
# re-running the command never hammers FIS). Returns the number of network calls.
fetch_startlists <- function(calendar, cfg, days = 1, min_age_minutes = 30) {
  d <- as.Date(calendar$date)
  todo <- calendar[is_individual_competition(calendar$competition) & calendar$gender %in% c("M", "W") &
                     !(calendar$cancelled %in% TRUE) & !is.na(d) & d >= Sys.Date() & d <= Sys.Date() + days, ,
                   drop = FALSE]
  todo <- todo[order(as.Date(todo$date), todo$time), , drop = FALSE]
  n_net <- 0
  for (i in seq_len(nrow(todo))) {
    rid <- todo$race_id[i]
    cached <- read_rds_or(race_cache_path(rid))
    if (race_cache_is_final(cached, todo$date[i])) next
    if (!is.null(cached$fetched_at) &&
        as.numeric(difftime(Sys.time(), cached$fetched_at, units = "mins")) < min_age_minutes) next
    n_net <- n_net + 1
    got <- fetch_race(rid, cfg, race_date = todo$date[i], ahead_days = days)
    log_msg(sprintf("start list %s %s %s %s: %s", todo$date[i], todo$place[i], todo$gender[i],
                    todo$competition[i], cached_page_type(got)))
  }
  log_msg(sprintf("start-list pass done: %d network fetches, %d races in [today, +%d d]", n_net, nrow(todo), days))
  invisible(n_net)
}

# ---------------------------------------------------------------------------
# Calendar: events and competitions (fisdata), cached
# ---------------------------------------------------------------------------

current_season <- function() season_of(Sys.Date())

events_cache_path <- function(season, category) {
  path_in("data", "raw", "events", sprintf("season=%s_cat=%s.rds", season, category))
}
competitions_cache_path <- function(event_id) path_in("data", "raw", "competitions", paste0(event_id, ".rds"))

cache_fresh <- function(obj, season, cfg) {
  if (is.null(obj)) return(FALSE)
  if (season < current_season()) return(TRUE)
  age_h <- as.numeric(difftime(Sys.time(), obj$fetched_at, units = "hours"))
  age_h < (cfg$fetch$refresh_hours %||% 12)
}

fetch_events <- function(season, category, cfg, offline = FALSE) {
  p <- events_cache_path(season, category)
  cached <- read_rds_or(p)
  if (offline || cache_fresh(cached, season, cfg)) return(cached$data)
  ev <- tryCatch(with_network(function() suppressMessages(suppressWarnings(
          fisdata::query_events(sector = "JP", season = season, category = category))), cfg,
          what = paste("events", season, category)), error = function(e) e)
  if (inherits(ev, "error")) {
    append_fetch_log("events", paste(season, category), "error", note = conditionMessage(ev))
    return(cached$data)
  }
  ev <- as.data.frame(ev)
  ev$season <- rep(season, nrow(ev))
  ev$query_category <- rep(category, nrow(ev))
  atomic_save_rds(list(data = ev, fetched_at = Sys.time()), p)
  append_fetch_log("events", paste(season, category), "ok", n = nrow(ev))
  ev
}

fetch_competitions <- function(event_row, season, cfg, offline = FALSE) {
  eid <- as.character(event_row$event_id)
  p <- competitions_cache_path(eid)
  cached <- read_rds_or(p)
  if (offline || cache_fresh(cached, season, cfg)) return(cached$data)
  co <- tryCatch(with_network(function() suppressMessages(suppressWarnings(
          fisdata::query_competitions(tibble::as_tibble(event_row)))), cfg, what = paste("competitions", eid)),
        error = function(e) e)
  if (inherits(co, "error")) {
    append_fetch_log("competitions", eid, "error", note = conditionMessage(co))
    return(cached$data)
  }
  co <- as.data.frame(co)
  n <- nrow(co)
  co$event_id <- rep(eid, n)
  co$event_place <- rep(event_row$place, n)
  co$event_nation <- rep(event_row$nation %||% NA_character_, n)
  co$season <- rep(season, n)
  atomic_save_rds(list(data = co, fetched_at = Sys.time()), p)
  append_fetch_log("competitions", eid, "ok", n = nrow(co))
  co
}

# Build the competitions calendar for the given seasons/categories.
fetch_calendar <- function(cfg, seasons = cfg$data$seasons, categories = cfg$data$event_categories,
                           offline = FALSE) {
  out <- list()
  for (s in seasons) for (cat in categories) {
    ev <- fetch_events(s, cat, cfg, offline = offline)
    if (is.null(ev) || !nrow(ev)) next
    log_msg(sprintf("calendar: season %d %s: %d events", s, cat, nrow(ev)))
    # Tournament wrapper events (Four Hills, Raw Air...) last, so real venues win the dedupe.
    ev <- ev[order(grepl("tournament|raw air|titled|planica7", tolower(ev$place))), , drop = FALSE]
    for (i in seq_len(nrow(ev))) {
      if (isTRUE(ev$cancelled[i])) next
      if (i %% 10 == 1) log_msg(sprintf("calendar: season %d %s, event %d/%d (%s)",
                                        s, cat, i, nrow(ev), ev$place[i]))
      co <- fetch_competitions(ev[i, , drop = FALSE], s, cfg, offline = offline)
      if (!is.null(co) && nrow(co)) {
        co$event_category <- rep(cat, nrow(co))
        out[[length(out) + 1]] <- co
      }
    }
  }
  if (!length(out)) return(NULL)
  cal <- do.call(rbind, lapply(out, function(d) d[, intersect(names(d), c(
    "race_id", "place", "date", "time", "competition", "sector", "category", "gender", "cancelled",
    "event_id", "event_place", "event_nation", "season", "event_category")), drop = FALSE]))
  cal$race_id <- as.character(cal$race_id)
  cal <- cal[!is.na(cal$race_id) & nzchar(cal$race_id), , drop = FALSE]
  cal[!duplicated(cal$race_id), , drop = FALSE]
}

# Individual jumping competitions only: no team events and no tournament
# "Overall Standings" pseudo-races (Four Hills, Raw Air, Two Nights Tour...), which
# FIS lists like races but which only aggregate other results.
is_individual_competition <- function(competition) {
  c <- tolower(competition)
  !grepl("team", c) & !grepl("standings|overall", c)
}

# Fetch results for all individual, non-cancelled, past races in the calendar.
fetch_all_results <- function(calendar, cfg, force = FALSE, offline = FALSE, max_races = Inf) {
  todo <- calendar[is_individual_competition(calendar$competition) & calendar$gender %in% c("M", "W") &
                     !(calendar$cancelled %in% TRUE) & as.Date(calendar$date) <= Sys.Date(), , drop = FALSE]
  todo <- todo[order(as.Date(todo$date)), , drop = FALSE]
  n_net <- 0
  for (i in seq_len(nrow(todo))) {
    rid <- todo$race_id[i]
    cached <- read_rds_or(race_cache_path(rid))
    need <- force || !race_cache_is_final(cached, todo$date[i])
    if (need && !offline) {
      if (n_net >= max_races) break
      n_net <- n_net + 1
      if (n_net %% 25 == 1) log_msg(sprintf("race %d/%d (net fetch #%d): %s %s %s", i, nrow(todo), n_net,
                                            todo$date[i], todo$place[i], todo$competition[i]))
      fetch_race(rid, cfg, race_date = todo$date[i], force = force)
    }
  }
  log_msg(sprintf("results pass done: %d network fetches, %d races in scope", n_net, nrow(todo)))
  invisible(n_net)
}

# ---------------------------------------------------------------------------
# Fallback: per-athlete results (old path; works as of 2026-11-24). Gives rank only.
# ---------------------------------------------------------------------------

fetch_athlete_results <- function(last_name, first_name, fis_code, cfg, season = "") {
  a <- with_network(function() suppressMessages(fisdata::query_athletes(tolower(last_name), tolower(first_name))),
                    cfg, what = paste("athlete", last_name))
  a <- a[a$sector == "JP" & a$fis_code == as.character(fis_code), , drop = FALSE]
  if (!nrow(a)) return(NULL)
  r <- with_network(function() suppressMessages(fisdata::query_results(a[1, ], season = season)),
                    cfg, what = paste("results", fis_code))
  r <- as.data.frame(r)
  r$fis_code <- as.character(fis_code)
  r
}
