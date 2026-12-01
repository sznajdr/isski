pmu_test_card <- function() {
  list(id = "2026-11-28_ruka_M_WC", date = as.Date("2026-11-28"), venue = "Ruka",
       gender = "M", event = "WC", race_id = "7802")
}

pmu_test_forecast <- function() {
  current <- path_in("outputs", "predictions", "2026-11-28_ruka_M_WC", "current-prediction")
  ensure_dir(current)
  race <- data.frame(
    Name = c("HOERL Jan", "GRANERUD Halvor Egner", "PREVC Domen", "KOBAYASHI Ryoyu", "UNPRICED Athlete"),
    fis_code = c("7450", "6880", "7091", "6288", "9999"),
    `Win%` = c(40, 25, 20, 15, 0), WinOdds = c(2.5, 4, 5, 6.67, 10000),
    `Top3%` = c(80, 60, 50, 40, 0), Top3Odds = c(1.25, 1.67, 2, 2.5, 10000),
    check.names = FALSE, stringsAsFactors = FALSE)
  write_prediction_csv(race, file.path(current, "race.csv"), "race")
  meta <- list(card = "2026-11-28_ruka_M_WC", mode = "blend", startlist = "fis",
    created = "2026-11-28 01:47:08", timestamp_zone = "+0100", n_field = 5,
    event = list(title = "Ruka - Men's World Cup - Race 1 of 2", race_number = 1))
  yaml::write_yaml(meta, file.path(current, "meta.yml"))
  writeLines("test forecast summary", file.path(current, "summary.md"))
  ensure_dir(path_in("config"))
  writeLines(c("alias,fis_code", "Halvor Granerud,6880"), path_in("config", "name_aliases.csv"))
  list(current = current, race = race)
}

pmu_test_db <- function(path) {
  con <- DBI::dbConnect(RSQLite::SQLite(), path)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  DBI::dbExecute(con, paste("CREATE TABLE events (event_id INTEGER PRIMARY KEY, sport TEXT,",
    "name TEXT, english_name TEXT, start_time TEXT, fetched_at TEXT, path_json TEXT)"))
  DBI::dbExecute(con, paste("CREATE TABLE markets (market_id INTEGER PRIMARY KEY, event_id INTEGER,",
    "market_type_name TEXT, market_type_english_name TEXT, extra_json TEXT, suspended INTEGER)"))
  DBI::dbExecute(con, paste("CREATE TABLE outcomes (outcome_id INTEGER PRIMARY KEY, market_id INTEGER,",
    "event_id INTEGER, participant_name TEXT, label TEXT, type TEXT, odds_decimal REAL, status TEXT)"))
  ski_m <- '[{"termKey":"winter_sports"},{"termKey":"ski_jumping"},{"termKey":"fis_world_cup_men"}]'
  ski_w <- '[{"termKey":"winter_sports"},{"termKey":"ski_jumping"},{"termKey":"fis_world_cup_women"}]'
  alpine <- '[{"termKey":"winter_sports"},{"termKey":"alpine_skiing"},{"termKey":"fis_world_cup_men"}]'
  events <- data.frame(
    event_id = c("1029887526", "1029887527", "1029887528", "1029887529"),
    sport = "WINTERSPORTS",
    name = c("Grand tremplin Ruka Jour 1", "Grand tremplin Ruka Jour 2",
             "Grand tremplin Ruka Jour 1", "Grand tremplin Ruka Jour 1"),
    english_name = c("Large Hill Ruka Day 1", "Large Hill Ruka Day 2",
                     "Large Hill Ruka Day 1", "Large Hill Ruka Day 1"),
    start_time = c("2026-11-28T15:30:00Z", "2026-11-29T15:30:00Z",
                   "2026-11-28T15:30:00Z", "2026-11-28T15:30:00Z"),
    fetched_at = "2026-11-28T12:57:48.804025+00:00",
    path_json = c(ski_m, ski_m, ski_w, alpine), stringsAsFactors = FALSE)
  DBI::dbAppendTable(con, "events", events)
  markets <- data.frame(
    market_id = c("2723190991", "2723203264", "2723203265"),
    event_id = c("1029887526", "1029887526", "1029887526"),
    market_type_name = c("Competition", "(1-3)", "(1-10)"),
    market_type_english_name = "Winner",
    extra_json = c(NA, '{"placeLimit":3,"place":true}', '{"placeLimit":10,"place":true}'),
    suspended = 0, stringsAsFactors = FALSE)
  DBI::dbAppendTable(con, "markets", markets)
  names <- c("Jan Hoerl", "Halvor Granerud", "Domen Prevc", "Ryoyu Kobayashi")
  outcomes <- rbind(
    data.frame(outcome_id = as.character(4435443528:4435443531), market_id = "2723190991",
      event_id = "1029887526", participant_name = names, label = names, type = "OT_UNTYPED",
      odds_decimal = c(11, 17, 26, 15), status = "OPEN", stringsAsFactors = FALSE),
    data.frame(outcome_id = as.character(4435483774:4435483777), market_id = "2723203264",
      event_id = "1029887526", participant_name = names, label = names, type = "OT_UNTYPED",
      odds_decimal = c(3.5, 6, 9, 5.25), status = "OPEN", stringsAsFactors = FALSE),
    data.frame(outcome_id = "4435483778", market_id = "2723203265", event_id = "1029887526",
      participant_name = "Jan Hoerl", label = "Jan Hoerl", type = "OT_UNTYPED",
      odds_decimal = 1.2, status = "OPEN", stringsAsFactors = FALSE))
  DBI::dbAppendTable(con, "outcomes", outcomes)
  invisible(path)
}

pmu_test_setup <- function() {
  forecast <- pmu_test_forecast()
  db <- path_in("pmu-test.db")
  pmu_test_db(db)
  list(card = pmu_test_card(), cfg = list(pmu = list(db_path = db)), db = db,
       current = forecast$current, race = forecast$race)
}

test_that("PMU comparison is offline, traceable, model-ordered, and preserves the forecast", {
  with_tmp_root({
    x <- pmu_test_setup()
    race_before <- readLines(file.path(x$current, "race.csv"), warn = FALSE)
    meta_before <- readLines(file.path(x$current, "meta.yml"), warn = FALSE)
    summary_before <- readLines(file.path(x$current, "summary.md"), warn = FALSE)
    result <- with_fake_http(function(...) stop("unexpected network"),
      compare_pmu_card(x$card, x$cfg))
    expect_equal(nrow(result$rows), 8L)
    expect_equal(as.integer(table(result$rows$market)), c(4L, 4L))
    expect_equal(names(table(result$rows$market)), c("top3", "winner"))
    expect_true(all(result$rows$event_id == "1029887526"))
    expect_setequal(unique(result$rows$market_id), c("2723190991", "2723203264"))
    expect_true(is.character(result$rows$event_id) && is.character(result$rows$outcome_id))
    expect_equal(result$rows$athlete[result$rows$market == "winner"],
                 c("HOERL Jan", "GRANERUD Halvor Egner", "PREVC Domen", "KOBAYASHI Ryoyu"))
    for (kind in c("winner", "top3")) {
      rows <- result$rows[result$rows$market == kind, ]
      expected_sum <- if (kind == "winner") 1 else 3
      expect_equal(sum(rows$pmu_devig_probability_pct) / 100, expected_sum, tolerance = 1e-12)
      expect_equal(rows$pmu_raw_probability_pct, 100 / rows$pmu_odds_decimal)
      expect_equal(rows$pmu_devig_fair_odds, 100 / rows$pmu_devig_probability_pct)
    }
    jan <- result$rows[result$rows$market == "winner" & result$rows$athlete == "HOERL Jan", ]
    q <- 1 / c(11, 17, 26, 15)
    expect_equal(jan$pmu_devig_probability_pct, 100 * q[1] / sum(q))
    expect_equal(jan$expected_roi_pct, 340)
    expect_equal(jan$probability_edge_pp, 40 - 100 * q[1] / sum(q))
    expect_equal(jan$pmu_fetched_at, "2026-11-28T12:57:48.804025+00:00")
    expect_true(file.exists(file.path(x$current, "pmu-comparison.md")))
    expect_true(file.exists(file.path(x$current, "pmu-comparison.csv")))
    report <- readLines(file.path(x$current, "pmu-comparison.md"), warn = FALSE)
    expect_true(any(grepl("Coverage: 4/5", report, fixed = TRUE)))
    expect_true(any(grepl("300%", report, fixed = TRUE)))
    index <- readLines(path_in("outputs", "predictions", "2026-11-28_ruka_M_WC", "README.md"), warn = FALSE)
    expect_true(any(grepl("pmu-comparison.md", index, fixed = TRUE)))
    expect_identical(readLines(file.path(x$current, "race.csv"), warn = FALSE), race_before)
    expect_identical(readLines(file.path(x$current, "meta.yml"), warn = FALSE), meta_before)
    expect_identical(readLines(file.path(x$current, "summary.md"), warn = FALSE), summary_before)
    compare_pmu_card(x$card, x$cfg)
    expect_length(list.files(x$current, pattern = "^pmu-comparison[.]"), 2L)
    expect_identical(readLines(file.path(x$current, "race.csv"), warn = FALSE), race_before)
  })
})

test_that("PMU event matching rejects ambiguity and permits an explicit ski event", {
  with_tmp_root({
    x <- pmu_test_setup()
    con <- DBI::dbConnect(RSQLite::SQLite(), x$db)
    DBI::dbExecute(con, paste("INSERT INTO events SELECT 1029887530, sport, name, english_name,",
      "start_time, fetched_at, path_json FROM events WHERE event_id = 1029887526"))
    DBI::dbDisconnect(con)
    expect_error(compare_pmu_card(x$card, x$cfg), "1029887530")
    explicit <- compare_pmu_card(x$card, x$cfg, event_id = "1029887526")
    expect_equal(unique(explicit$rows$event_id), "1029887526")
    expect_error(compare_pmu_card(x$card, x$cfg, event_id = "1029887529"), "not identified as ski jumping")
    missing_venue <- x$card; missing_venue$venue <- "Nowhere"
    expect_error(compare_pmu_card(missing_venue, x$cfg), "No PMU events match")
  })
})

test_that("PMU athlete matching requires aliases and rejects ambiguous or duplicate identities", {
  with_tmp_root({
    x <- pmu_test_setup()
    empty_aliases <- data.frame(alias = character(), fis_code = character(), alias_norm = character())
    expect_error(compare_pmu_card(x$card, x$cfg, aliases = empty_aliases),
                 "Halvor Granerud")
    expect_false(file.exists(file.path(x$current, "pmu-comparison.md")))

    ambiguous <- x$race
    ambiguous$fis_code[ambiguous$Name == "GRANERUD Halvor Egner"] <- "6880"
    ambiguous <- rbind(ambiguous, ambiguous[ambiguous$Name == "HOERL Jan", ])
    ambiguous$fis_code[nrow(ambiguous)] <- "7451"
    write_prediction_csv(ambiguous, file.path(x$current, "race.csv"), "race")
    expect_error(compare_pmu_card(x$card, x$cfg), "ambiguous.*HOERL Jan")

    pmu_test_forecast()
    con <- DBI::dbConnect(RSQLite::SQLite(), x$db)
    DBI::dbExecute(con, paste("INSERT INTO outcomes SELECT 4435443999, market_id, event_id,",
      "participant_name, label, type, odds_decimal, status FROM outcomes WHERE outcome_id = 4435443528"))
    DBI::dbDisconnect(con)
    expect_error(compare_pmu_card(x$card, x$cfg), "Duplicate athlete identity.*Jan Hoerl")
  })
})

test_that("PMU excludes invalid rows and reports an unavailable market", {
  with_tmp_root({
    x <- pmu_test_setup()
    con <- DBI::dbConnect(RSQLite::SQLite(), x$db)
    DBI::dbExecute(con, "UPDATE outcomes SET status = 'CLOSED' WHERE outcome_id = 4435483774")
    DBI::dbDisconnect(con)
    result <- compare_pmu_card(x$card, x$cfg)
    expect_equal(nrow(result$rows[result$rows$market == "top3", ]), 3L)
    expect_true(any(grepl("Excluded non-open", result$report, fixed = TRUE)))
    expect_equal(sum(result$rows$pmu_devig_probability_pct[result$rows$market == "top3"]), 300)

    con <- DBI::dbConnect(RSQLite::SQLite(), x$db)
    DBI::dbExecute(con, "UPDATE markets SET suspended = 1 WHERE market_id = 2723203264")
    DBI::dbDisconnect(con)
    result <- compare_pmu_card(x$card, x$cfg)
    expect_setequal(unique(result$rows$market), "winner")
    expect_true(any(grepl("## Top 3", result$report, fixed = TRUE)))
    expect_true(any(grepl("No eligible PMU market available", result$report, fixed = TRUE)))

    con <- DBI::dbConnect(RSQLite::SQLite(), x$db)
    DBI::dbExecute(con, "UPDATE markets SET suspended = 1 WHERE market_id = 2723190991")
    DBI::dbDisconnect(con)
    expect_error(compare_pmu_card(x$card, x$cfg), "No eligible PMU winner or top-3")
  })
})

test_that("PMU comparison validates the saved forecast and database", {
  with_tmp_root({
    card <- pmu_test_card()
    expect_error(compare_pmu_card(card, list()), "No complete current prediction")
    x <- pmu_test_setup()
    expect_error(compare_pmu_card(x$card, list(pmu = list(db_path = path_in("missing.db")))),
                 "PMU database not found")
    yaml::write_yaml(list(mode = "blend"), file.path(x$current, "meta.yml"))
    expect_error(compare_pmu_card(x$card, x$cfg), "no event race_number")
  })
})
