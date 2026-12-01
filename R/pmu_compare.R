# Read-only PMU current-offering comparison for a saved current prediction.
# No network access and no model calculations live in this module.

pmu_db_path <- function(cfg, override = NULL) {
  env <- Sys.getenv("ISSKI_PMU_DB", "")
  configured <- override %||% (if (nzchar(env)) env) %||% cfg$pmu$db_path %||% ""
  if (!nzchar(configured)) {
    stop("PMU database path not set: configure pmu.db_path, set ISSKI_PMU_DB, or pass --db.",
         call. = FALSE)
  }
  absolute <- grepl("^([A-Za-z]:[/\\]|/|\\\\)", configured)
  path <- if (absolute) configured else file.path(isski_root(), configured)
  normalizePath(path, winslash = "/", mustWork = FALSE)
}

# Keep report paths inside the repository relative so a generated report does
# not embed a local machine path.
pmu_db_label <- function(path) {
  root <- paste0(normalizePath(isski_root(), winslash = "/"), "/")
  if (startsWith(path, root)) substring(path, nchar(root) + 1L) else path
}

pmu_connect <- function(path) {
  if (!file.exists(path)) stop("PMU database not found: ", path, call. = FALSE)
  con <- DBI::dbConnect(RSQLite::SQLite(), dbname = path, flags = RSQLite::SQLITE_RO,
                        bigint = "character")
  DBI::dbExecute(con, "PRAGMA busy_timeout = 5000")
  con
}

pmu_is_ski_jumping <- function(path_json) {
  !is.na(path_json) & grepl('"termKey"\\s*:\\s*"ski_jumping"', path_json, perl = TRUE)
}

pmu_event_gender <- function(path_json) {
  ifelse(!is.na(path_json) & grepl("fis_world_cup_women", path_json, fixed = TRUE), "W",
    ifelse(!is.na(path_json) & grepl("fis_world_cup_men", path_json, fixed = TRUE), "M", NA_character_))
}

pmu_event_names <- function(events) {
  paste(ifelse(is.na(events$name), "", events$name),
        ifelse(is.na(events$english_name), "", events$english_name))
}

pmu_normalize_event_text <- function(x) {
  x <- stringi::stri_trans_general(as.character(x), "Latin-ASCII")
  x <- tolower(x)
  x <- gsub("[^a-z0-9]+", " ", x)
  gsub("\\s+", " ", trimws(x))
}

pmu_candidate_details <- function(events) {
  if (!nrow(events)) return("none")
  paste(sprintf("%s: %s | %s | %s", events$event_id, events$name,
                events$start_time, events$fetched_at), collapse = "\n  - ")
}

pmu_read_events <- function(con, event_id = NULL) {
  sql <- paste("SELECT CAST(event_id AS TEXT) AS event_id, name, english_name,",
               "start_time, fetched_at, path_json FROM events")
  if (!is.null(event_id)) {
    events <- DBI::dbGetQuery(con, paste(sql, "WHERE event_id = ?"), params = list(as.character(event_id)))
  } else {
    events <- DBI::dbGetQuery(con, paste(sql, "WHERE sport = 'WINTERSPORTS' AND path_json LIKE '%ski_jumping%'"))
  }
  events
}

pmu_select_event <- function(con, card, meta, event_id = NULL) {
  events <- pmu_read_events(con, event_id)
  ski <- pmu_is_ski_jumping(events$path_json)
  if (!is.null(event_id)) {
    if (nrow(events) != 1L) stop("PMU event not found: ", event_id, call. = FALSE)
    if (!isTRUE(ski[1])) stop("PMU event ", event_id, " is not identified as ski jumping by path_json.", call. = FALSE)
    return(events)
  }
  events <- events[ski, , drop = FALSE]
  if (!nrow(events)) stop("No ski-jumping events found in the PMU database.", call. = FALSE)

  venue <- normalize_place(card$venue)
  event_text <- pmu_normalize_event_text(pmu_event_names(events))
  venue_hit <- grepl(paste0("(^| )", venue, "( |$)"), event_text, perl = TRUE)
  gender_hit <- !is.na(pmu_event_gender(events$path_json)) & pmu_event_gender(events$path_json) == card$gender
  date_hit <- substr(events$start_time, 1, 10) == as.character(card$date)
  race_number <- suppressWarnings(as.integer(meta$event$race_number %||% NA_integer_))
  if (length(race_number) != 1L || is.na(race_number)) {
    stop("Current forecast has no event race_number; use --event-id to select the PMU race explicitly.", call. = FALSE)
  }
  marker <- paste0("(^| )(jour|day) ", race_number, "( |$)")
  race_hit <- grepl(marker, event_text, perl = TRUE)
  matched <- events[venue_hit & gender_hit & date_hit & race_hit, , drop = FALSE]
  if (nrow(matched) != 1L) {
    stop(if (!nrow(matched)) "No" else "Multiple", " PMU events match card ", card$id,
         " using venue/date/gender/race number. Candidates:\n  - ", pmu_candidate_details(events),
         "\nUse --event-id to select explicitly.", call. = FALSE)
  }
  matched
}

pmu_read_outcomes <- function(con, event_id) {
  DBI::dbGetQuery(con, paste(
    "SELECT CAST(m.market_id AS TEXT) AS market_id,",
    "m.market_type_name, m.market_type_english_name, m.extra_json, m.suspended,",
    "CAST(o.outcome_id AS TEXT) AS outcome_id,",
    "COALESCE(NULLIF(o.participant_name, ''), o.label) AS participant_name,",
    "o.type, o.odds_decimal, o.status",
    "FROM markets m JOIN outcomes o ON o.event_id = m.event_id AND o.market_id = m.market_id",
    "WHERE m.event_id = ? ORDER BY m.market_id, o.outcome_id"),
    params = list(as.character(event_id)))
}

pmu_place_flags <- function(extra_json) {
  has_json <- !is.na(extra_json)
  list(place = has_json & grepl('"place"\\s*:\\s*true', extra_json, perl = TRUE),
       top3 = has_json & grepl('"place"\\s*:\\s*true', extra_json, perl = TRUE) &
         grepl('"placeLimit"\\s*:\\s*3([^0-9]|$)', extra_json, perl = TRUE))
}

pmu_market_rows <- function(outcomes) {
  cols <- c("market_id", "market_type_name", "market_type_english_name", "extra_json", "suspended")
  unique(outcomes[, cols, drop = FALSE])
}

pmu_one_market <- function(markets, kind) {
  flags <- pmu_place_flags(markets$extra_json)
  english_winner <- !is.na(markets$market_type_english_name) & tolower(markets$market_type_english_name) == "winner"
  hit <- if (kind == "winner") english_winner & !flags$place else flags$top3
  selected <- markets[hit, , drop = FALSE]
  if (nrow(selected) > 1L) {
    stop("Multiple PMU ", kind, " markets found: ", paste(selected$market_id, collapse = ", "), call. = FALSE)
  }
  if (!nrow(selected)) return(NULL)
  selected
}

pmu_eligible_outcomes <- function(outcomes, market_id) {
  rows <- outcomes[outcomes$market_id == market_id, , drop = FALSE]
  ok <- rows$type %in% "OT_UNTYPED" & rows$status %in% "OPEN" & rows$suspended %in% 0 &
    !is.na(rows$odds_decimal) & rows$odds_decimal > 1 & !is.na(rows$participant_name) & nzchar(rows$participant_name)
  list(rows = rows[ok, , drop = FALSE], excluded = sum(!ok))
}

pmu_resolve_markets <- function(markets, race, aliases) {
  pool <- data.frame(fis_code = as.character(race$fis_code), name = as.character(race$Name),
                     stringsAsFactors = FALSE)
  available <- Filter(Negate(is.null), markets)
  names <- unique(unlist(lapply(available, function(m) m$rows$participant_name), use.names = FALSE))
  if (!length(names)) stop("No eligible PMU winner or top-3 outcomes found.", call. = FALSE)
  codes <- resolve_athletes(names, pool, aliases = aliases)
  if (any(!codes %in% pool$fis_code)) {
    stop("Some PMU aliases resolve outside the current forecast field: ",
         paste(names[!codes %in% pool$fis_code], collapse = ", "), call. = FALSE)
  }
  code_map <- setNames(codes, names)
  for (m in names(markets)) {
    if (is.null(markets[[m]])) next
    rows <- markets[[m]]$rows
    rows$fis_code <- unname(code_map[rows$participant_name])
    duplicate <- unique(rows$participant_name[duplicated(rows$fis_code)])
    if (length(duplicate)) {
      stop("Duplicate athlete identity in PMU ", m, " market: ", paste(duplicate, collapse = ", "), call. = FALSE)
    }
    markets[[m]]$rows <- rows
  }
  markets
}

pmu_build_rows <- function(markets, race, card, meta, event, compared_at) {
  output <- list()
  for (kind in c("winner", "top3")) {
    market <- markets[[kind]]
    if (is.null(market) || !nrow(market$rows)) next
    rows <- market$rows
    model_index <- match(rows$fis_code, as.character(race$fis_code))
    if (anyNA(model_index)) stop("Internal error: matched PMU athlete missing from forecast.", call. = FALSE)
    ord <- order(model_index)
    rows <- rows[ord, , drop = FALSE]
    model_index <- model_index[ord]
    model_probability <- if (kind == "winner") race$`Win%`[model_index] else race$`Top3%`[model_index]
    model_fair <- if (kind == "winner") race$WinOdds[model_index] else race$Top3Odds[model_index]
    implied <- 1 / rows$odds_decimal
    target <- if (kind == "winner") 1 else 3
    devig <- target * implied / sum(implied)
    output[[kind]] <- data.frame(
      card = card$id, market = kind, athlete = as.character(race$Name[model_index]),
      fis_code = as.character(race$fis_code[model_index]), pmu_participant_name = rows$participant_name,
      model_probability_pct = model_probability, model_fair_odds = model_fair,
      pmu_odds_decimal = rows$odds_decimal, pmu_raw_probability_pct = 100 * implied,
      pmu_devig_probability_pct = 100 * devig, pmu_devig_fair_odds = 1 / devig,
      probability_edge_pp = model_probability - 100 * devig,
      expected_roi_pct = model_probability * rows$odds_decimal - 100,
      event_id = as.character(event$event_id), market_id = as.character(rows$market_id),
      outcome_id = as.character(rows$outcome_id), event_name = event$name,
      event_start_time = event$start_time, pmu_fetched_at = event$fetched_at,
      forecast_created = as.character(meta$created %||% NA_character_),
      forecast_timestamp_zone = as.character(meta$timestamp_zone %||% NA_character_),
      comparison_created_at = compared_at, stringsAsFactors = FALSE, check.names = FALSE)
  }
  output
}

pmu_format_market <- function(rows) {
  fixed <- function(x, digits) formatC(x, format = "f", digits = digits)
  signed <- function(x) paste0(ifelse(x >= 0, "+", ""), fixed(x, 1))
  data.frame(Athlete = rows$athlete,
    `Model %` = fixed(rows$model_probability_pct, 1),
    `Model fair` = fixed(rows$model_fair_odds, 2),
    `PMU odds` = fixed(rows$pmu_odds_decimal, 2),
    `PMU no-vig %` = fixed(rows$pmu_devig_probability_pct, 1),
    `PMU no-vig fair` = fixed(rows$pmu_devig_fair_odds, 2),
    `Diff (pp)` = signed(rows$probability_edge_pp),
    `EV at PMU` = paste0(signed(rows$expected_roi_pct), "%"),
    check.names = FALSE, stringsAsFactors = FALSE)
}

pmu_markdown <- function(rows_by_market, markets, race, card, meta, event, compared_at, db_label) {
  title <- meta$event$title %||% paste(card$venue, gender_label(card$gender), card$event)
  txt <- c(paste0("# ", title, " - PMU vs model"), "",
    "[Forecast summary](summary.md) | [Full traceable CSV](pmu-comparison.csv)", "",
    paste0("- Forecast: `", meta$mode %||% "not recorded", "`, produced ", meta$created %||% "not recorded",
           " (", meta$timestamp_zone %||% "timezone not recorded", ")."),
    paste0("- Comparison generated: ", compared_at, "."),
    paste0("- PMU event: ", event$name, " (`", event$event_id, "`)."),
    paste0("- PMU start: ", event$start_time, "; odds fetched: ", event$fetched_at, "."),
    paste0("- PMU database: `", db_label, "` (read-only)."), "",
    "Rows follow the saved model order. All PMU-priced athletes are shown; forecast athletes without a PMU price are omitted from the tables.")
  labels <- c(winner = "Winner", top3 = "Top 3")
  for (kind in c("winner", "top3")) {
    txt <- c(txt, "", paste0("## ", labels[kind]), "")
    market <- markets[[kind]]
    if (is.null(market)) {
      txt <- c(txt, "No eligible PMU market available.")
      next
    }
    raw_sum <- sum(1 / market$rows$odds_decimal)
    txt <- c(txt,
      paste0("Market `", market$market_id, "` | Raw implied book: ", formatC(100 * raw_sum, format = "f", digits = 1),
             "% | Coverage: ", nrow(market$rows), "/", nrow(race), " forecast athletes (",
             nrow(race) - nrow(market$rows), " without a PMU price)."),
      if (market$excluded > 0) paste0("Excluded non-open, suspended, non-outright, unnamed, or invalid-price rows: ", market$excluded, "."),
      "", md_table(pmu_format_market(rows_by_market[[kind]])))
  }
  c(txt, "", "## Method and limits", "",
    "- Model percentages and fair odds are copied from the saved current forecast, not recalculated.",
    "- PMU odds are already decimal. Raw implied probability is `1 / PMU odds`.",
    "- PMU no-vig probabilities use simple proportional de-vigging independently per market: the winner book totals 100%, and the top-3 book totals 300% because three places pay.",
    "- `Diff (pp)` is model probability minus PMU no-vig probability, in percentage points. `EV at PMU` is `100 * (saved model probability * PMU odds - 1)` and uses the saved rounded model probability.",
    "- PMU no-vig fair odds are derived comparison values, not offered prices. Positive EV is a model-versus-market comparison, not a profitability guarantee or bet recommendation.",
    "- Only open, non-suspended, outright rows with decimal odds greater than 1 enter a book. Event, market, outcome, and snapshot identifiers are in the CSV.",
    "", "Definitions: [output dictionary](../../../../docs/OUTPUTS.md).")
}

pmu_replace_text <- function(lines, path) {
  tmp <- paste0(path, ".tmp")
  writeLines(enc2utf8(lines), tmp, useBytes = TRUE)
  if (file.exists(path) && !file.remove(path)) stop("Could not replace ", path, call. = FALSE)
  if (!file.rename(tmp, path)) stop("Could not move temporary report into ", path, call. = FALSE)
}

pmu_replace_csv <- function(rows, path) {
  tmp <- paste0(path, ".tmp")
  utils::write.csv(rows, tmp, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  if (file.exists(path) && !file.remove(path)) stop("Could not replace ", path, call. = FALSE)
  if (!file.rename(tmp, path)) stop("Could not move temporary CSV into ", path, call. = FALSE)
}

compare_pmu_card <- function(card, cfg, db_override = NULL, event_id = NULL, aliases = NULL) {
  current <- file.path(path_in("outputs", "predictions"), card$id, "current-prediction")
  race_path <- file.path(current, "race.csv")
  meta_path <- file.path(current, "meta.yml")
  if (!file.exists(race_path) || !file.exists(meta_path)) {
    stop("No complete current prediction for card ", card$id, ". Run predict first.", call. = FALSE)
  }
  race <- read_prediction_csv(race_path, "race")
  required <- c("Name", "fis_code", "Win%", "WinOdds", "Top3%", "Top3Odds")
  missing <- setdiff(required, names(race))
  if (length(missing)) stop("Current forecast lacks PMU comparison columns: ", paste(missing, collapse = ", "), call. = FALSE)
  meta <- yaml::read_yaml(meta_path)
  if (is.null(aliases)) aliases <- load_name_aliases()
  path <- pmu_db_path(cfg, db_override)
  con <- pmu_connect(path)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  event <- pmu_select_event(con, card, meta, event_id)
  outcomes <- pmu_read_outcomes(con, event$event_id)
  if (!nrow(outcomes)) stop("PMU event ", event$event_id, " has no outcome rows.", call. = FALSE)
  market_table <- pmu_market_rows(outcomes)
  markets <- list()
  excluded <- list()
  for (kind in c("winner", "top3")) {
    selected <- pmu_one_market(market_table, kind)
    if (is.null(selected)) {
      markets[[kind]] <- NULL
      next
    }
    eligible <- pmu_eligible_outcomes(outcomes, selected$market_id[1])
    if (!nrow(eligible$rows)) {
      markets[[kind]] <- NULL
      excluded[[kind]] <- eligible$excluded
      next
    }
    markets[[kind]] <- list(market_id = selected$market_id[1], rows = eligible$rows,
                            excluded = eligible$excluded)
  }
  if (all(vapply(markets, is.null, TRUE))) {
    stop("No eligible PMU winner or top-3 markets found for event ", event$event_id, ".", call. = FALSE)
  }
  markets <- pmu_resolve_markets(markets, race, aliases)
  compared_at <- format(Sys.time(), tz = "UTC", format = "%Y-%m-%dT%H:%M:%SZ")
  rows_by_market <- pmu_build_rows(markets, race, card, meta, event, compared_at)
  rows <- do.call(rbind, rows_by_market)
  rownames(rows) <- NULL
  db_label <- pmu_db_label(path)
  report <- pmu_markdown(rows_by_market, markets, race, card, meta, event, compared_at, db_label)
  pmu_replace_csv(rows, file.path(current, "pmu-comparison.csv"))
  pmu_replace_text(report, file.path(current, "pmu-comparison.md"))
  write_race_index(dirname(current))
  list(dir = current, rows = rows, report = report, event = event, markets = markets)
}
