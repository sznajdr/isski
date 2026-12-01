#!/usr/bin/env Rscript
# isski — ski jumping ratings and race predictions. Single CLI entry point.
#
#   Rscript isski.R fetch     [--seasons 2027] [--offline] [--force] [--max N]
#   Rscript isski.R build                         # cached pages -> data/processed
#   Rscript isski.R ratings   [--as-of YYYY-MM-DD]
#   Rscript isski.R predict   <card.yml> [--mode legacy_v2|coherent|jump|blend]
#   Rscript isski.R settle    <card.yml> [--mode ...]   # default: all predicted modes
#   Rscript isski.R compare-pmu <card.yml> [--db path] [--event-id id]
#   Rscript isski.R backtest  [--no-challenger] [--no-jump] [--no-blend] [--sims N]
#   Rscript isski.R calendar  [--season 2027]     # upcoming individual races (from cache)
#   Rscript isski.R update                        # fetch current season + build + ratings
#   Rscript isski.R update --pdf                  # + bounded Official-Results PDF step
#   Rscript isski.R startlists [--days 1]         # cache FIS start lists of races today..+days
#   Rscript isski.R prepare [--days 14 | --from D --to D | --weekend D] [--all] [--include-quals] [--write]
#   Rscript isski.R plan      [--days 14] [--all] # planbook: what's fresh/missing/next; writes docs/PLANBOOK.md
#   Rscript isski.R profiles  [--build] [--card FILE] [--weekend D] [--report] [--gender M|W] [--as-of D]
#
# Run from the repo root (or set ISSKI_ROOT). See README.md and docs/RUNBOOK.md.

suppressPackageStartupMessages({
  library(stats)
})

main <- function(argv = commandArgs(trailingOnly = TRUE)) {
  root <- Sys.getenv("ISSKI_ROOT", "")
  if (!nzchar(root)) {
    f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
    root <- if (length(f)) dirname(normalizePath(f[1])) else getwd()
    Sys.setenv(ISSKI_ROOT = root)
  }
  for (f in list.files(file.path(root, "R"), pattern = "\\.R$", full.names = TRUE)) source(f)

  if (!length(argv) || argv[1] %in% c("-h", "--help", "help")) {
    cat(paste(readLines(file.path(root, "isski.R"))[2:15], collapse = "\n"), "\n")
    return(invisible(0))
  }
  cmd <- argv[1]
  args <- argv[-1]
  opt <- function(name, default = NULL) {
    i <- match(name, args)
    if (is.na(i)) return(default)
    if (i == length(args) || startsWith(args[i + 1], "--")) return(TRUE)
    args[i + 1]
  }
  flags_with_value <- c("--seasons", "--max", "--as-of", "--mode", "--sims", "--season", "--days", "--db", "--event-id",
                        "--from", "--to", "--weekend", "--card", "--gender")
  is_val <- c(FALSE, utils::head(args, -1) %in% flags_with_value)
  positional <- args[!startsWith(args, "--") & !is_val]
  cfg <- load_config()

  switch(cmd,
    attachments = attachments_cli(args, cfg),
    fetch = {
      seasons <- if (!is.null(opt("--seasons"))) as.integer(strsplit(opt("--seasons"), ",")[[1]]) else unlist(cfg$data$seasons)
      offline <- isTRUE(opt("--offline", FALSE))
      log_msg(sprintf("fetch: calendar seasons %s (%s, polite %.1f s delay)",
                      paste(seasons, collapse = ","), if (offline) "offline" else "live",
                      cfg$fetch$delay_seconds %||% 1.5))
      cal <- fetch_calendar(cfg, seasons = seasons, offline = offline)
      if (is.null(cal)) stop("calendar empty", call. = FALSE)
      log_msg(sprintf("calendar: %d competitions (%d individual M/W)", nrow(cal),
                      sum(is_individual_competition(cal$competition) & cal$gender %in% c("M", "W"))))
      mx <- as.numeric(opt("--max", Inf))
      fetch_all_results(cal, cfg, force = isTRUE(opt("--force", FALSE)), offline = offline, max_races = mx)
    },
    build = build_processed(cfg, offline = TRUE),
    ratings = {
      as_of <- if (!is.null(opt("--as-of"))) as.Date(opt("--as-of")) + 1 else Sys.Date() + 1
      ms <- build_ratings(cfg, as_of = as_of)
      for (g in names(ms)) {
        cat(sprintf("\nTop 15 %s (race Elo, as of %s):\n", gender_label(g), ms[[g]]$as_of))
        r <- ms[[g]]$ratings
        r <- r[r$races >= 5, ]
        r <- r[order(-r$elo_race), c("name", "elo_race", "elo_large_hill", "races", "wins", "recent_form")]
        shown <- utils::head(transform(r, elo_race = round(elo_race), elo_large_hill = round(elo_large_hill)), 15)
        names(shown) <- c("Athlete", "Race Elo", "Large-hill Elo", "Races", "Wins", "Recent-form score")
        print(shown, row.names = FALSE)
        cat("Display requires at least 5 races. Recent form is a rank-derived score, not a probability. See docs/MODEL.md.\n")
      }
    },
    predict = {
      if (!length(positional)) stop("usage: predict <card.yml>", call. = FALSE)
      card <- read_card(positional[1])
      mode <- opt("--mode", per_gender(cfg$predict$default_mode, card$gender))
      model <- load_elo_model(model_path(card$gender))
      res <- predict_card(card, model, load_processed(), cfg, mode = mode)
      cat(readLines(file.path(res$dir, "summary.md")), sep = "\n")
      if (!is.null(res$adj)) {
        cat("\n\n--- model + adjustments ---\n\n")
        cat(readLines(file.path(res$adj$dir, "summary.md")), sep = "\n")
      }
    },
    settle = {
      if (!length(positional)) stop("usage: settle <card.yml>", call. = FALSE)
      card <- read_card(positional[1])
      processed <- load_processed()
      m <- opt("--mode", NULL)
      if (!is.null(m)) modes <- m else {
        d <- file.path(path_in("outputs", "predictions"), card$id)
        modes <- vapply(forecast_dirs(d), forecast_relative, "", card_root = d)
      }
      if (!length(modes)) stop("no predictions for card ", card$id, ". Run predict first.", call. = FALSE)
      for (mo in modes) settle_card(card, processed, mode = mo)
    },
    `compare-pmu` = {
      if (!length(positional)) stop("usage: compare-pmu <card.yml> [--db path] [--event-id id]", call. = FALSE)
      card <- read_card(positional[1])
      result <- compare_pmu_card(card, cfg, db_override = opt("--db", NULL), event_id = opt("--event-id", NULL))
      cat(sprintf("PMU comparison: %d winner / %d top-3 prices; event %s fetched %s\n",
                  nrow(result$rows[result$rows$market == "winner", ]),
                  nrow(result$rows[result$rows$market == "top3", ]),
                  result$event$event_id, result$event$fetched_at))
      cat("Report:", file.path(result$dir, "pmu-comparison.md"), "\n")
      cat("Traceable CSV:", file.path(result$dir, "pmu-comparison.csv"), "\n")
    },
    backtest = {
      bt <- run_backtest(cfg, with_challenger = !isTRUE(opt("--no-challenger", FALSE)),
                         with_jump = !isTRUE(opt("--no-jump", FALSE)),
                         with_blend = !isTRUE(opt("--no-blend", FALSE)),
                         n_sims = as.integer(opt("--sims", 5000)))
      print(bt$summary[order(bt$summary$gender, bt$summary$season, bt$summary$win_ll), ], row.names = FALSE)
      cat("Log-loss/Brier: lower is better. H2H accuracy: higher is better. held_out=FALSE is fit-season evidence only.\n")
      cat("Historical 'production' row = configured coherent comparator, not today's Blend default. Metric definitions: docs/OUTPUTS.md.\n")
    },
    calendar = {
      s <- as.integer(opt("--season", current_season()))
      cal <- fetch_calendar(cfg, seasons = s, offline = TRUE)
      if (is.null(cal)) stop("no cached calendar; run fetch", call. = FALSE)
      r <- build_races_table(cal)
      upcoming <- r[r$date >= Sys.Date() & !r$cancelled, , drop = FALSE]
      upcoming <- upcoming[order(upcoming$date, upcoming$time), , drop = FALSE]
      cat("Cached schedule. FIS calendar times; venue-local interpretation assumed. Race order is derived.\n")
      for (i in seq_len(nrow(upcoming))) {
        rr <- upcoming[i, ]; ec <- event_context(list(date = rr$date, venue = rr$venue, gender = rr$gender,
          event = if (rr$is_qual) "QUA" else rr$series, race_id = rr$race_id), list(races = r))
        cat(sprintf("%s %s | %s | %s | FIS %s\n", english_date(rr$date), ec$start, ec$title, ec$hill, ec$race_id))
      }
    },
    update = {
      cal <- fetch_calendar(cfg, seasons = current_season())
      fetch_all_results(cal, cfg)
      fetch_startlists(cal, cfg, days = 1)
      build_processed(cfg, offline = TRUE)
      build_ratings(cfg)
      # Opt-in and bounded; never fails the update (pricing does not need PDFs).
      if (isTRUE(opt("--pdf", FALSE))) pdf_weekend_step(cfg)
    },
    startlists = {
      cal <- fetch_calendar(cfg, seasons = current_season())
      fetch_startlists(cal, cfg, days = as.integer(opt("--days", 1)))
      build_processed(cfg, offline = TRUE)
    },
    prepare = prepare_cli(args, cfg),
    profiles = profiles_cli(args, cfg),
    plan = {
      p <- plan_collect(cfg, days = as.integer(opt("--days", 14)), all_series = isTRUE(opt("--all", FALSE)))
      txt <- write_plan(p)
      cat(txt, "\n")
      log_msg("wrote docs/PLANBOOK.md")
    },
    stop("unknown command: ", cmd, call. = FALSE)
  )
  invisible(0)
}

if (sys.nframe() == 0L) {
  res <- tryCatch(main(), error = function(e) { message("ERROR: ", conditionMessage(e)); quit(status = 1) })
}
