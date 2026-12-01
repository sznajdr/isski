# Folder roles are separate from model algorithms and field sources.
comparison_name <- function(mode) {
  switch(sub("_adj$", "", mode), coherent = "elo-score-only", jump = "jump-performance-only",
         legacy_v2 = "legacy-v4", blend = "elo-and-jump", stop("Unknown prediction mode: ", mode))
}

forecast_current_path <- function(root, card_id, mode) {
  base <- file.path(root, card_id)
  if (mode == "blend") return(file.path(base, "current-prediction"))
  if (mode == "blend_adj") return(file.path(base, "manual-adjustment-comparison", "latest"))
  family <- comparison_name(mode)
  if (grepl("_adj$", mode)) family <- paste0(family, "-with-adjustments")
  file.path(base, "model-comparisons", family, "latest")
}

forecast_history_root <- function(current) {
  if (basename(current) == "current-prediction") file.path(dirname(current), "earlier-predictions") else
    file.path(dirname(current), "earlier")
}

forecast_stamp <- function(meta) {
  stamp <- gsub("[^0-9]", "", meta$created %||% "")
  if (nchar(stamp) >= 14) paste0(substr(stamp, 1, 4), "-", substr(stamp, 5, 6), "-", substr(stamp, 7, 8),
    "_", substr(stamp, 9, 10), "-", substr(stamp, 11, 12), "-", substr(stamp, 13, 14)) else "time-not-recorded"
}

forecast_dirs <- function(card_root) {
  if (!dir.exists(card_root)) return(character())
  files <- list.files(card_root, pattern = "^meta[.]yml$", recursive = TRUE, full.names = TRUE)
  dirs <- dirname(files)
  dirs[file.exists(file.path(dirs, "race.csv"))]
}

forecast_relative <- function(dir, card_root) {
  dir <- normalizePath(dir, winslash = "/", mustWork = FALSE)
  root <- normalizePath(card_root, winslash = "/", mustWork = FALSE)
  substring(dir, nchar(root) + 2L)
}

forecast_is_current <- function(relative) {
  relative == "current-prediction" | grepl("/latest$", relative) | (!grepl("/|@", relative) & relative != "earlier-predictions")
}

resolve_forecast_dir <- function(root, card_id, selector) {
  base <- file.path(root, card_id)
  # Existing directory selectors (including legacy @source names) remain valid.
  direct <- file.path(base, selector)
  if (file.exists(file.path(direct, "race.csv"))) return(direct)
  if (selector %in% c("blend", "blend_adj", "coherent", "coherent_adj", "jump", "jump_adj", "legacy_v2", "legacy_v2_adj")) {
    current <- forecast_current_path(root, card_id, selector)
    if (file.exists(file.path(current, "race.csv"))) return(current)
  }
  migration <- path_in("outputs", "prediction-history", "readable-layout-migration.csv")
  if (file.exists(migration)) {
    map <- utils::read.csv(migration, stringsAsFactors = FALSE)
    hit <- which(map$card == card_id & map$old_path == selector)
    if (length(hit) == 1L) {
      migrated <- file.path(base, map$new_path[hit])
      if (file.exists(file.path(migrated, "race.csv"))) return(migrated)
    }
  }
  stop("No saved forecast for selector '", selector, "'. Open the race README.md for available versions.", call. = FALSE)
}

write_race_index <- function(card_root) {
  dirs <- forecast_dirs(card_root)
  if (!length(dirs)) return(invisible(NULL))
  ms <- lapply(dirs, function(d) yaml::read_yaml(file.path(d, "meta.yml")))
  current <- which(vapply(dirs, function(d) forecast_relative(d, card_root) == "current-prediction", TRUE))
  e <- ms[[if (length(current)) current[1] else 1]]$event
  L <- c(paste0("# ", e$title %||% basename(card_root)), "", "## Current production prediction", "",
    "The production model combines Elo-based scores and jump performance. Alternative models below are comparisons, not additional production picks.")
  if (length(current)) {
    m <- ms[[current[1]]]
    L <- c(L, "", "[Open current prices and event details](current-prediction/summary.md)",
      if (file.exists(file.path(card_root, "current-prediction", "pmu-comparison.md")))
        "[Open PMU market comparison](current-prediction/pmu-comparison.md)", "",
      paste0("**Field used: ", source_label(m$startlist), ".**"),
      if (m$startlist %in% c("previous", "fis_qual_entries", "fis_qual")) "**The race field is not confirmed by its own FIS start list. These are early prices.**",
      paste0("Forecast produced: ", m$created, ". See the summary for data cutoffs."))
  } else L <- c(L, "", "No current production prediction saved.")
  if (file.exists(file.path(card_root, "profiles", "profiles.md")))
    L <- c(L, "", "[Open PDF profiles (descriptive, WC-only, not a price input)](profiles/profiles.md)")
  L <- c(L, "", "## Earlier production predictions", "", "Saved forecasts retain their original prices and production times. They are not current prices.")
  for (i in seq_along(dirs)) {
    rel <- forecast_relative(dirs[i], card_root)
    if (startsWith(rel, "earlier-predictions/")) L <- c(L, sprintf("- [%s](%s/summary.md) - %s", ms[[i]]$created, rel, source_label(ms[[i]]$startlist)))
  }
  L <- c(L, "", "## Alternative model comparisons", "",
    "- **Elo score only:** the previous Elo-based prediction approach (CLI token `coherent`).",
    "- **Jump performance only:** per-jump skill, form and volatility with a two-round simulation (CLI token `jump`).",
    "- **Legacy V4:** the old prediction formula, retained for regression/reference (CLI token `legacy_v2`).",
    "- **Manual adjustment comparison:** analyst overrides, separate from the fitted production forecast.", "")
  for (i in seq_along(dirs)) {
    rel <- forecast_relative(dirs[i], card_root)
    if (startsWith(rel, "model-comparisons/") || startsWith(rel, "manual-adjustment-comparison/"))
      L <- c(L, sprintf("- [%s - %s](%s/summary.md): %s; %s", mode_label(ms[[i]]$mode),
        if (forecast_is_current(rel)) "latest comparison" else "earlier comparison", rel, ms[[i]]$created, source_label(ms[[i]]$startlist)))
  }
  while (length(L) && !nzchar(tail(L, 1))) L <- head(L, -1)
  writeLines(enc2utf8(L), file.path(card_root, "README.md"), useBytes = TRUE)
}

write_prediction_index <- function(root = path_in("outputs", "predictions")) {
  cards <- list.dirs(root, recursive = FALSE, full.names = TRUE)
  L <- c("# Race predictions", "", "Open a race below, then **Current production prediction**. Field source and model history are separate concepts.", "",
    "Production combines Elo-based scores and jump performance. Alternative models live under model-comparisons; they are not competing current picks.", "")
  for (card in cards) {
    write_race_index(card)
    dirs <- forecast_dirs(card); if (!length(dirs)) next
    cur <- file.path(card, "current-prediction", "meta.yml")
    m <- yaml::read_yaml(if (file.exists(cur)) cur else file.path(dirs[1], "meta.yml"))
    L <- c(L, sprintf("- [%s](%s/README.md) - %s", m$event$title %||% basename(card), basename(card), source_label(m$startlist)))
  }
  writeLines(enc2utf8(L), file.path(root, "README.md"), useBytes = TRUE)
}
