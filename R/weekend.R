# Read each forecast separately; archives and adjusted forecasts retain their identity.
weekend_plan_sections <- function(p) {
  u <- p$upcoming
  if (!nrow(u)) return("No competitions in this window.")
  keys <- if ("event_id" %in% names(u)) paste(u$event_id, u$venue, u$gender, u$series) else paste(u$venue, u$gender, u$series)
  groups <- split(seq_len(nrow(u)), factor(keys, levels = unique(keys)))
  L <- character()
  for (ii in groups) {
    rows <- u[ii, , drop = FALSE]
    rows <- rows[order(rows$date, ifelse(rows$is_qual, "00:00", rows$time), rows$race_id), , drop = FALSE]
    first <- rows[1, ]
    L <- c(L, "", sprintf("### %s - %s %s | %s Hill HS%s", first$venue,
      if (first$gender == "M") "Men's" else "Women's", first$series, first$hill_type, first$hill_size), "")
    tab <- do.call(rbind, lapply(seq_len(nrow(rows)), function(i) {
      r <- rows[i, ]; card <- list(date = r$date, venue = r$venue, gender = r$gender,
        event = if (r$is_qual) "QUA" else r$series, race_id = r$race_id, hill_type = r$hill_type)
      e <- event_context(card, list(races = p$races %||% u))
      status <- if (r$page == "results") "Results cached" else if (r$page == "startlist") paste("FIS start list cached:", r$n_start) else "No start list or results cached"
      # Card state and price state come from prepare (identity by FIS race id).
      # A saved price always names its field source; never a bare "ready".
      cf <- r$card_file %||% NA_character_
      card_col <- if (!is.na(cf) && nzchar(cf)) sprintf("[card](../%s)", cf) else r$card_state %||% "-"
      data.frame(Date = english_date(r$date), `Calendar start` = if (r$time_known) r$time else "Not listed",
        Competition = sub("^.* - ", "", e$title), `FIS race` = r$race_id, `Cached state` = status,
        Card = card_col, Prices = r$prices %||% "-", check.names = FALSE)
    }))
    L <- c(L, md_table(tab), "", "Race order follows the cached schedule. Qualification-to-race links are schedule assumptions, not explicit FIS links.")
    cds <- p$cards[p$cards$race_id %in% rows$race_id, , drop = FALSE]
    for (j in seq_len(nrow(cds))) {
      cd <- cds[j, ]; dir <- path_in("outputs", "predictions", cd$id)
      dirs <- forecast_dirs(dir)
      dirs <- dirs[order(vapply(dirs, function(d) forecast_relative(d, dir) != "current-prediction", TRUE), dirs)]
      L <- c(L, "", paste0("**FIS ", cd$race_id, " - [card](../", cd$file, ")**"), "")
      for (d in dirs) {
        m <- read_rds_or_yaml(file.path(d, "meta.yml")); version <- forecast_relative(d, dir)
        scored <- version %in% strsplit(cd$settled, ",", fixed = TRUE)[[1]]
        rel <- paste0("../outputs/predictions/", cd$id, "/", version, "/summary.md")
        role <- if (version == "current-prediction") "CURRENT PRODUCTION" else if (startsWith(version, "earlier-predictions/")) "Earlier production" else "Alternative model comparison"
        L <- c(L, sprintf("- [%s](%s): %s; %s; produced %s; %s.", role, rel,
          mode_label(m$mode), source_label(m$startlist),
          m$created %||% "not recorded", if (scored) "scored against results" else "not scored yet"))
      }
    }
  }
  L
}
