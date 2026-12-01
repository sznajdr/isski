# Human-facing output contract. Model calculations stay in predict/backtest.
OUTPUT_SCHEMA <- 2L
RACE_COLUMNS <- c(Name = "athlete", fis_code = "fis_code", rated = "has_model_history",
  Rating = "model_score", Form = "form_component", Sigma = "jump_volatility",
  EloZ = "elo_component_z", JumpZ = "jump_component_z", `Win%` = "win_probability_pct",
  WinOdds = "win_fair_odds", `Top3%` = "top3_probability_pct", Top3Odds = "top3_fair_odds",
  `Top10%` = "top10_probability_pct", Top10Odds = "top10_fair_odds",
  `Top30%` = "top30_probability_pct", Top30Odds = "top30_fair_odds", `Final%` = "final_round_probability_pct")
H2H_COLUMNS <- c(`#` = "matchup_number", Player1 = "athlete_1", Player2 = "athlete_2",
  `P1%` = "athlete_1_win_probability_pct", `P1 Odds` = "athlete_1_fair_odds",
  `P2%` = "athlete_2_win_probability_pct", `P2 Odds` = "athlete_2_fair_odds",
  H2H = "past_meetings_1_2", Pick = "model_favourite", fis1 = "athlete_1_fis_code", fis2 = "athlete_2_fis_code")

output_columns <- function(x, kind = c("race", "h2h"), legacy = FALSE) {
  kind <- match.arg(kind)
  if (legacy && kind == "race") names(x)[names(x) == "has_elo_rating"] <- "has_model_history"
  map <- if (kind == "race") RACE_COLUMNS else H2H_COLUMNS
  from <- if (legacy) unname(map) else names(map)
  to <- if (legacy) names(map) else unname(map)
  i <- match(names(x), from); hit <- !is.na(i)
  names(x)[hit] <- to[i[hit]]
  x
}

write_prediction_csv <- function(x, file, kind) {
  utils::write.csv(output_columns(x, kind), file, row.names = FALSE, fileEncoding = "UTF-8")
}

read_prediction_csv <- function(file, kind) {
  x <- utils::read.csv(file, check.names = FALSE, stringsAsFactors = FALSE,
                       colClasses = "character", fileEncoding = "UTF-8")
  x <- output_columns(x, kind, legacy = TRUE)
  chars <- c("Name", "fis_code", "Player1", "Player2", "H2H", "Pick", "fis1", "fis2")
  for (n in setdiff(names(x), chars)) x[[n]] <- type.convert(x[[n]], as.is = TRUE)
  x
}

source_label <- function(x) {
  labels <- c(fis = "FIS start list for this race", fis_qual = "Estimated field from qualification results",
    fis_qual_entries = "Qualification entry list (not the confirmed race field)",
    previous = "Previous-race ranked finishers (not a confirmed entry list)", manual = "Manual field from the card")
  unname(labels[x]) %||% "Field source not recorded"
}

mode_label <- function(x) {
  base <- sub("_adj$", "", sub("@.*$", "", x))
  label <- c(blend = "Production model: Elo + jump performance", coherent = "Alternative: Elo score only",
             jump = "Alternative: jump performance only", legacy_v2 = "Reference: legacy V4")[base]
  paste0(unname(label) %||% x, if (grepl("_adj", x)) " with manual adjustments" else "")
}

english_date <- function(x) {
  d <- as.Date(x)
  paste(c("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")[as.POSIXlt(d)$wday + 1],
        format(d, "%d"), c("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")[as.integer(format(d, "%m"))])
}

event_context <- function(card, processed) {
  r <- processed$races
  rid <- tryCatch(find_card_race(card, processed), error = function(e) NA_character_)
  hit <- r[which(r$race_id == rid), , drop = FALSE]
  if (nrow(hit) != 1) return(list(race_id = rid, title = paste(card$venue, gender_label(card$gender), card$event),
    hill = paste(card$hill_type, "Hill", if (!is.null(card$hill_size)) paste0("HS", card$hill_size)),
    date = as.character(card$date), start = "Not listed", weekend = character()))
  h <- hit[1, ]
  same <- r$venue == h$venue & r$gender == h$gender
  if ("event_id" %in% names(r) && !is.na(h$event_id)) same <- same & r$event_id == h$event_id else
    same <- same & abs(as.numeric(r$date - h$date)) <= 2
  if ("series" %in% names(r)) same <- same & r$series == h$series
  peers <- r[which(same), , drop = FALSE]
  peers <- peers[order(peers$date, ifelse(peers$is_qual & is.na(peers$time), "00:00", ifelse(is.na(peers$time), "99:99", peers$time)), peers$race_id), , drop = FALSE]
  races <- peers[!peers$is_qual, , drop = FALSE]
  number <- match(rid, races$race_id)
  contest <- if (h$is_qual) "Qualification" else sprintf("Race %d of %d", number, nrow(races))
  series <- if ("series" %in% names(h)) h$series else card$event
  series <- c(WC = "World Cup", WSC = "World Championships", SFWC = "Ski Flying World Championships",
              OWG = "Olympic Winter Games", GP = "Grand Prix", COC = "Continental Cup")[series] %||% series
  list(race_id = as.character(rid), event_id = if ("event_id" %in% names(h)) as.character(h$event_id) else NA_character_,
       title = paste(card$venue, paste0(if (card$gender == "M") "Men's" else "Women's", " ", series), contest, sep = " - "),
       hill = paste(h$hill_type, "Hill", paste0("HS", h$hill_size)), date = as.character(card$date),
       start = h$time %||% "Not listed", race_number = number, race_count = nrow(races),
       weekend = vapply(seq_len(nrow(peers)), function(i) sprintf("%s %s: %s (FIS %s)",
         english_date(peers$date[i]), peers$time[i] %||% "time not listed",
         if (peers$is_qual[i]) "Qualification" else paste("Race", match(peers$race_id[i], races$race_id)), peers$race_id[i]), ""))
}

enrich_prediction_meta <- function(meta, card, processed, model = NULL, historical = FALSE) {
  meta$schema_version <- OUTPUT_SCHEMA
  meta$event <- event_context(card, processed)
  meta$context_basis <- if (historical) "Later enrichment from cached schedule; not original forecast metadata" else "Cached schedule at prediction time"
  meta$field_source_label <- source_label(meta$startlist)
  meta$source_race_id <- if (historical) NA_character_ else as.character(attr(card$.codes, "source_race") %||% NA_character_)
  meta$elo_results_through <- if (historical || is.null(model)) NA_character_ else as.character(model$as_of)
  meta$jump_results_before <- if (!historical && grepl("^(jump|blend)", meta$mode)) as.character(card$date) else NA_character_
  meta$timestamp_zone <- if (historical) "Not recorded" else format(Sys.time(), "%z")
  meta$historical_conversion <- historical
  meta
}

write_backtest_report <- function(summary, cfg, path) {
  x <- summary
  x$model[x$model == "production"] <- "Elo-based comparator (configured coherent)"
  x$model[x$model == "coherent"] <- "Prediction-score single-scale experiment"
  names(x)[names(x) == "win_ll"] <- "Winner log-loss"
  names(x)[names(x) == "h2h_ll"] <- "H2H log-loss"
  names(x)[names(x) == "held_out"] <- "Held-out season"
  txt <- c("# Backtest - forecast accuracy", "", sprintf("Fit season: %s. Held-out rows exclude that season. Lower log-loss/Brier is better; higher H2H accuracy is better.", cfg$backtest$fit_season),
    "Historical CSV model identifiers remain unchanged. The production row is the Elo-based comparator, not today's Blend default.",
    "WC individual races; field = ranked finishers, excluding DSQ/DNS. These results do not measure betting profit.",
    "All metrics are averages of per-race scores. Fit tables select parameters on the fit season only.", "", md_table(x), "",
    "Metric units, denominators and mode definitions: [output dictionary](../../../docs/OUTPUTS.md).")
  writeLines(enc2utf8(txt), path, useBytes = TRUE)
}

prediction_evidence <- function(meta, card) {
  base <- sub("_adj$", "", sub("@.*$", "", meta$mode))
  if (base != "blend") return("Evidence: alternative model. See docs/MODEL_LOG.md for measured comparisons; no profitability claim.")
  c("Measured reference: Blend became the production default on 27 Nov 2026. Fit season 2025; 189 held-out WC races in seasons 2020-2022 and 2026.",
    "Men: improvement over the Elo-based comparator is within sampling uncertainty. Women: clear improvement over that comparator. No profitability claim.",
    if (identical(card$gender, "M") && !identical(meta$jump$run_gamma %||% 1, 1))
      "Men since 29 Nov 2026: jump component adds run-conditioned form and a Continental Cup offset. Dev seasons: winner log-loss -0.110 +/- 0.036, H2H -0.020 +/- 0.003 vs the 27 Nov Blend; no untouched confirmation yet (MODEL_LOG 29 Nov 2026).",
    if (isTRUE(meta$adjusted) || card$event != "WC") "Scope: that WC race backtest does not validate this qualification, other-series card, or manual adjustment." else
      "Scope: WC individual race markets. This reference is not certification of an exact historical parameter set. See docs/MODEL_LOG.md, 27 Nov 2026.")
}
