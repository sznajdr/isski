# Reports use the internal legacy column names; CSV readers translate both schemas.
write_summary_md <- function(card, race, h2h, meta, path) {
  prof_path <- file.path(path_in("outputs", "predictions", card$id), "profiles", "profiles.md")
  prof_rel <- NULL
  if (file.exists(prof_path)) {
    depth <- length(strsplit(forecast_relative(dirname(path), path_in("outputs", "predictions", card$id)),
                             "/", fixed = TRUE)[[1]])
    prof_rel <- paste0(paste(rep("../", depth), collapse = ""), "profiles/profiles.md")
  }
  e <- meta$event %||% list(title = paste(card$venue, gender_label(card$gender), card$event),
    date = as.character(card$date), hill = paste(card$hill_type, "Hill"), start = "Not recorded", race_id = card$race_id %||% "Not recorded")
  top <- utils::head(race[, intersect(c("Name", "Win%", "WinOdds", "Top3%", "Top3Odds", "Top10%", "Top10Odds", "Final%"), names(race)), drop = FALSE], 15)
  labels <- c(Name = "Athlete", `Win%` = "Win (%)", WinOdds = "Win fair odds", `Top3%` = "Top 3 (%)",
    Top3Odds = "Top 3 fair odds", `Top10%` = "Top 10 (%)", Top10Odds = "Top 10 fair odds", `Final%` = "Reach final round (%)")
  names(top) <- unname(labels[names(top)])
  txt <- c(paste0("# ", e$title), "", sprintf("%s %s | %s | FIS race %s", english_date(card$date), format(card$date, "%Y"), e$hill, e$race_id),
    paste0("Scheduled start: ", e$start, " (cached FIS calendar). Venue-local interpretation: assumed."),
    "", "## Weekend schedule", "", paste0("- ", e$weekend %||% "Not recorded"),
    "Race order is derived from the cached event schedule, not an official FIS race title.",
    "", "## Prediction basis", "", paste0("- Model: ", mode_label(meta$mode), " (`", meta$mode, "`)."),
    sprintf("- Field: %d athletes. %s. Source race: %s.", meta$n_field, source_label(meta$startlist), meta$source_race_id %||% "not recorded"),
    paste0("- Card requests: ", if (length(card$startlist) == 1) card$startlist else "manual field", ". Actual source: ", meta$startlist, "."),
    paste0("- Elo results through: ", meta$elo_results_through %||% "not recorded in original forecast", "."),
    if (!is.null(meta$jump_results_before) && !is.na(meta$jump_results_before) && !isTRUE(meta$jump_intraday$applied)) paste0("- Jump component uses results dated before ", meta$jump_results_before, "; same-day results are excluded."),
    if (isTRUE(meta$jump_intraday$applied)) paste0("- Jump component uses results dated before ", meta$jump_results_before,
      " plus same-day sessions that started before this one (", meta$jump_intraday$target_start %||% "start unknown", "): ",
      if (length(meta$jump_intraday$included)) paste(vapply(meta$jump_intraday$included, function(s)
        sprintf("FIS %s %s %s (%s)", s$race_id, s$type, s$start, s$time_source), ""), collapse = ", ") else "none",
      if (length(meta$jump_intraday$excluded)) paste0("; excluded: ", paste(vapply(meta$jump_intraday$excluded, function(s)
        sprintf("FIS %s (%s)", s$race_id, s$reason), ""), collapse = ", ")) else "", "."),
    if (isTRUE(meta$jump_intraday$enabled) && !isTRUE(meta$jump_intraday$applied)) paste0("- Intraday cutoff not applied: ", meta$jump_intraday$reason, "."),
    sprintf("- %s: %d%s.", if (grepl("^jump", meta$mode)) "Athletes without jump history" else "Athletes without Elo history", meta$n_unrated,
      if (grepl("^legacy_v2", meta$mode)) " (excluded from this forecast)" else " (retained with model priors)"),
    paste0("- Manual adjustments: ", if (isTRUE(meta$adjusted)) "yes; compare with the unadjusted forecast" else "none", "."),
    paste0("- Forecast produced: ", meta$created, ". Timestamp zone: ", meta$timestamp_zone %||% "not recorded", "."),
    if (isTRUE(meta$historical_conversion)) paste0("- Format conversion only; original prices unchanged. ", meta$context_basis, "."),
    "", "## Model evidence and limits", "", prediction_evidence(meta, card),
    "", "## Winner and place markets - first 15 athletes in model order", "", md_table(top), "",
    "Percentages are model probabilities. Top 3 / Top 10 mean final positions inside those places. Fair odds are decimal, without margin.",
    "Prices use unrounded probabilities with the existing probability floor, so reciprocals of displayed percentages can differ. Full field: [race.csv](race.csv).",
    if ("Final%" %in% names(race)) "Reach final round means the simulated first-round cut, not a Top 30 market. Blend takes this probability from its jump component.",
    if (!is.null(prof_rel)) paste0("Descriptive PDF profiles for this field (WC-only, not a price input): [profiles.md](", prof_rel, ")."))
  if (!is.null(h2h)) {
    h <- h2h[, c("Player1", "Player2", "P1%", "P1 Odds", "P2%", "P2 Odds", "H2H"), drop = FALSE]
    names(h) <- c("Athlete 1", "Athlete 2", "Athlete 1 wins (%)", "Fair odds: 1", "Athlete 2 wins (%)", "Fair odds: 2", "Past meetings: 1-2")
    txt <- c(txt, "", "## Head-to-head - finish ahead in this competition", "", md_table(h), "",
      "Past meetings list historical wins in athlete-1 / athlete-2 order; current settings include qualifications. These counts are not the forecast.",
      "The model favourite is not a value-bet recommendation without an offered price. Full pairs: [h2h.csv](h2h.csv).")
  }
  relative <- forecast_relative(dirname(path), isski_root())
  depth <- length(strsplit(relative, "/", fixed = TRUE)[[1]])
  dictionary <- paste0(paste(rep("../", depth), collapse = ""), "docs/OUTPUTS.md")
  txt <- c(txt, "", "DSQ/DNS and bookmaker-specific void, tie, or settlement rules are not modelled. Forecast scoring is not bet settlement or profit accounting.",
    "", "## Run reference", "", paste0("Card: `", card$id, "` | Mode: `", meta$mode, "` | Config reference: `", meta$config_hash, "` | Seed: ", meta$seed),
    paste0("Schema: 2. Column definitions and mode-specific units: [output dictionary](", dictionary, ")."))
  writeLines(enc2utf8(txt), path, useBytes = TRUE)
}
