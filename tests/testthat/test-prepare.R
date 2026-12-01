# Card preparation: offline preview, create-only cards, identity by FIS race id.

prep_races <- function(date = as.Date(c("2026-12-04", "2026-12-04", "2026-12-05", "2026-12-05")),
                       race_ids = c("9001", "9002", "9003", "9004")) {
  is_qual <- c(FALSE, TRUE, FALSE, TRUE)[seq_along(date)]
  data.frame(race_id = race_ids, season = season_of(date), date = date,
             time = c(NA_character_, NA_character_, "15:20", NA_character_)[seq_along(date)],
             place = rep("Wisla", length(date)), venue = rep("Wisla", length(date)),
             gender = c("W", "M", "W", "M")[seq_along(date)], series = rep("WC", length(date)),
             is_qual = is_qual, category = ifelse(is_qual, "Qualification", "World Cup"),
             competition = rep("Individual Large Hill", length(date)), hill_type = rep("Large", length(date)),
             hill_size = rep(134L, length(date)), cancelled = rep(FALSE, length(date)),
             event_id = rep("e1", length(date)), stringsAsFactors = FALSE)
}

prep_write_card <- function(path, lines) {
  ensure_dir(dirname(path))
  writeLines(lines, path, useBytes = TRUE)
  invisible(path)
}

prep_card_text_for <- function(race, races, at = "2026-11-29 00:50") {
  fm <- prepare_card_fields(race)
  paste(prepare_card_text(race, fm$fields,
                          list(at = at, source = "fis-calendar",
                               calendar_fetched_at = as.POSIXct("2026-11-28 00:26"), race_id = race$race_id),
                          races), collapse = "\n")
}

test_that("a prepared card parses with read_card and keeps manual fields empty", {
  races <- prep_races()
  txt <- prep_card_text_for(races[1, ], races)
  f <- file.path(tempdir(), "prepared_card_check.yml")
  con <- file(f, open = "wb"); writeBin(charToRaw(paste0(txt, "\n")), con); close(con)
  on.exit(unlink(f), add = TRUE)
  card <- read_card(f)
  expect_equal(as.character(card$date), "2026-12-04")
  expect_equal(card$venue, "Wisla")
  expect_equal(card$gender, "W")
  expect_equal(card$event, "WC")
  expect_equal(card$hill_type, "Large")
  expect_equal(card$hill_size, 134L)
  expect_equal(as.character(card$race_id), "9001")
  expect_equal(card$startlist, "fis")
  expect_length(card$matchups, 0L)
  expect_equal(card$prepared$source, "fis-calendar")
  expect_equal(card$prepared$calendar_fetched_at, "2026-11-28 00:26")
  expect_identical(txt, prep_card_text_for(races[1, ], races))       # deterministic
})

test_that("missing hill details are reported, never invented", {
  hills <- data.frame(venue = "Ruka", hill_type = "Large", hill_size = 142L, stringsAsFactors = FALSE)
  race <- prep_races()[1, ]
  fm <- prepare_card_fields(race, hills)
  expect_null(fm$fields$hill_size)
  expect_match(fm$issues, "not in [.]?/?config/hills[.]csv")
  txt <- paste(prepare_card_text(race, fm$fields, list(), prep_races()), collapse = "\n")
  expect_false(grepl("^hill_size:", txt))
  race$hill_type <- NA_character_
  fm2 <- prepare_card_fields(race, hills)
  expect_null(fm2$fields)
  expect_match(fm2$issues, "hill type missing")
})

test_that("a series a card cannot express is reported, not guessed", {
  race <- prep_races()[1, ]
  race$series <- "FC"
  fm <- prepare_card_fields(race)
  expect_null(fm$fields)
  expect_match(fm$issues, "no card event token")
})

test_that("suggested card names follow the documented convention", {
  race <- prep_races(date = as.Date(c("2026-12-04", "2026-12-04", "2026-12-05", "2026-12-05")))[1, ]
  expect_equal(card_name_for(race), "races/2027/2026-12-04_wisla_W_WC_race_fis-9001.yml")
  race$is_qual <- TRUE; race$series <- "WC"
  expect_equal(card_name_for(race), "races/2027/2026-12-04_wisla_W_QUA_qualification_fis-9001.yml")
})

test_that("cards are identified by declared race id first, then by fields", {
  with_tmp_root({
    races <- prep_races()
    prep_write_card(path_in("races", "2027", "by-id.yml"),
                    c("date: 2026-12-04", "venue: Wisla", "gender: W", "event: WC",
                      "hill_type: Large", "race_id: 9001"))
    idx <- prepare_card_index(races)
    expect_equal(idx$match, "race_id")
    expect_equal(idx$resolved_race_id, "9001")
    expect_true(idx$race_known)
    prep_write_card(path_in("races", "2027", "by-fields.yml"),
                    c("date: 2026-12-04", "venue: Wisla", "gender: M", "event: QUA", "hill_type: Large"))
    idx <- prepare_card_index(races)
    hit <- idx[idx$file == "races/2027/by-fields.yml", ]
    expect_equal(hit$match, "fields")
    expect_equal(hit$resolved_race_id, "9002")
    rows <- prepare_rows(races, idx, as.Date("2026-12-04"), as.Date("2026-12-04"), include_quals = TRUE)
    expect_match(rows$issues[rows$race_id == "9002"], "add `race_id: 9002`")
  })
})

test_that("drift, duplicate cards and stale race ids are reported, never resolved", {
  with_tmp_root({
    races <- prep_races()
    prep_write_card(path_in("races", "2027", "drift.yml"),
                    c("date: 2026-12-05", "venue: Wisla", "gender: W", "event: WC",
                      "hill_type: Large", "race_id: 9001"))
    prep_write_card(path_in("races", "2027", "same-race.yml"),
                    c("date: 2026-12-04", "venue: Wisla", "gender: W", "event: WC",
                      "hill_type: Large", "race_id: 9001"))
    prep_write_card(path_in("races", "2027", "stale.yml"),
                    c("date: 2026-12-09", "venue: Wisla", "gender: W", "event: WC",
                      "hill_type: Large", "race_id: 9999"))
    idx <- prepare_card_index(races)
    drift <- idx[idx$file == "races/2027/drift.yml", ]
    expect_match(drift$issues, "calendar date is 2026-12-04")
    expect_match(drift$issues, "duplicate card for the same FIS race")
    expect_true(drift$race_known)
    stale <- idx[idx$file == "races/2027/stale.yml", ]
    expect_false(stale$race_known)
    expect_match(stale$issues, "not in the cached calendar")
    expect_match(paste(prepare_issues(idx), collapse = "\n"), "FIS race 9999")
  })
})

test_that("the preparation window groups contiguous race dates and never starts in the past", {
  d <- as.Date(c("2026-11-27", "2026-11-28", "2026-11-29", "2026-12-04", "2026-12-05", "2026-12-06"))
  w <- prepare_window(d, today = as.Date("2026-11-29"), days = 7, weekend = "2026-12-05")
  expect_equal(w$from, as.Date("2026-12-04")); expect_equal(w$to, as.Date("2026-12-06"))
  w2 <- prepare_window(d, today = as.Date("2026-11-29"), days = 3, weekend = "2026-11-28")
  expect_equal(w2$from, as.Date("2026-11-29")); expect_equal(w2$to, as.Date("2026-11-29"))
  expect_error(prepare_window(d, today = as.Date("2026-11-29"), weekend = "2026-12-10"), "no race weekend")
  expect_error(prepare_window(as.Date("2026-11-01"), today = as.Date("2026-11-29"), weekend = "2026-11-01"),
               "already past")
  w3 <- prepare_window(d, today = as.Date("2026-11-29"), days = 5)
  expect_equal(w3$from, as.Date("2026-11-29")); expect_equal(w3$to, as.Date("2026-12-04"))
})

test_that("prepare writes only missing cards, is idempotent and preserves existing ones", {
  today <- Sys.Date()
  races <- prep_races(today + c(1, 1, 2, 2))
  with_tmp_root({
    idx <- prepare_card_index(races)
    p0 <- prepare_rows(races, idx, today, today + 5, include_quals = FALSE)
    expect_equal(nrow(p0), 2L)
    expect_true(all(p0$card_state == "missing"))
    expect_true(all(nzchar(p0$text)))
    w <- prepare_write(p0)
    expect_equal(length(w$created), 2L)
    expect_true(all(file.exists(path_in(p0$planned_path))))
    # LF endings, no BOM, trailing newline
    b <- readBin(path_in(p0$planned_path[1]), "raw", file.size(path_in(p0$planned_path[1])))
    expect_false(any(b == as.raw(13)))
    expect_equal(as.integer(b[1]), 35L)
    expect_equal(as.integer(b[length(b)]), 10L)
    # a second run finds the cards and writes nothing
    idx2 <- prepare_card_index(races)
    p1 <- prepare_rows(races, idx2, today, today + 5, include_quals = FALSE)
    expect_true(all(p1$card_state == "existing"))
    expect_equal(length(prepare_write(p1)$created), 0L)
    # a hand edit is never overwritten
    f <- path_in(p1$planned_path[1])
    prep_write_card(f, c(readLines(f), "matchups:", "  - [Athlete One, Athlete Two]"))
    prepare_write(p1)
    expect_match(paste(readLines(f), collapse = "\n"), "Athlete One")
  })
})

test_that("qualifications are prepared only when asked", {
  today <- Sys.Date()
  races <- prep_races(today + c(1, 1, 2, 2))
  with_tmp_root({
    idx <- prepare_card_index(races)
    expect_equal(nrow(prepare_rows(races, idx, today, today + 5, include_quals = FALSE)), 2L)
    expect_equal(nrow(prepare_rows(races, idx, today, today + 5, include_quals = TRUE)), 4L)
  })
})

prep_processed <- function() {
  d <- as.Date("2026-12-04")
  races <- data.frame(race_id = c("q1", "9001", "old"), date = c(d - 1, d, d - 6), time = c("18:00", NA, "16:00"),
                      venue = "Wisla", gender = "W", is_qual = c(TRUE, FALSE, FALSE),
                      category = c("Qualification", "World Cup", "World Cup"), cancelled = FALSE,
                      has_results = c(TRUE, FALSE, TRUE), stringsAsFactors = FALSE)
  q <- data.frame(race_id = "q1", fis_code = sprintf("%03d", 1:45), rank = 1:45, status = "OK",
                  start_order = NA_integer_, bib = 45:1)
  o <- data.frame(race_id = "old", fis_code = sprintf("%03d", 100:149), rank = 1:50, status = "OK",
                  start_order = NA_integer_, bib = 1:50)
  res <- rbind(q, o)
  ath <- data.frame(fis_code = unique(res$fis_code), name = paste("ATH", unique(res$fis_code)), gender = "W",
                    stringsAsFactors = FALSE)
  list(races = races, results = res, athletes = ath)
}

test_that("field status names the FIS-sourced field, and none when only a fallback exists", {
  races <- prep_races()
  p <- prep_processed()
  expect_equal(prepare_field_status(races[1, ], p)$source, "fis_qual")
  st <- data.frame(race_id = "9001", fis_code = c("005", "003"), rank = NA_integer_, status = "START",
                   start_order = 1:2, bib = 2:1)
  p2 <- p; p2$results <- rbind(p2$results, st)
  expect_equal(prepare_field_status(races[1, ], p2)$source, "fis")
  p3 <- p; p3$races <- p3$races[p3$races$race_id != "q1", , drop = FALSE]
  expect_true(is.na(prepare_field_status(races[1, ], p3)$source))
  expect_true(is.na(prepare_field_status(races[1, ], NULL)$source))
})

test_that("a saved price always names the field it was priced on", {
  expect_equal(prepare_price_label(NA_character_, NA_character_), "none")
  expect_equal(prepare_price_label("fis", "fis"), "priced (fis)")
  expect_equal(prepare_price_label("previous", "fis_qual"), "re-price (fis_qual available)")
  expect_equal(prepare_price_label("fis_qual_entries", NA_character_), "priced (fis_qual_entries)")
})

prep_repo_config <- function() {
  repo <- normalizePath(file.path(testthat::test_path(), "..", ".."), winslash = "/")
  yaml::read_yaml(file.path(repo, "config", "settings.yml"))
}

prep_calendar_fixture <- function(dates, ids = as.character(seq_along(dates)), gender = "W") {
  season <- current_season()
  ev <- data.frame(event_id = "e1", place = "Wisla", nation = "POL", cancelled = FALSE, season = season,
                   stringsAsFactors = FALSE)
  atomic_save_rds(list(data = ev, fetched_at = Sys.time()), events_cache_path(season, "WC"))
  co <- data.frame(race_id = ids, place = "Wisla", date = as.Date(dates), time = NA_character_,
                   competition = "Individual Large Hill", sector = "JP", category = "WC", gender = gender,
                   cancelled = FALSE, season = season, event_id = "e1", event_place = "Wisla",
                   event_nation = "POL", stringsAsFactors = FALSE)
  atomic_save_rds(list(data = co, fetched_at = Sys.time()), competitions_cache_path("e1"))
  cfg <- prep_repo_config()
  cfg$data$seasons <- as.integer(season)
  cfg$data$event_categories <- "WC"
  cfg
}

test_that("the planbook lists missing cards and reports a stale card instead of aborting", {
  with_tmp_root({
    cfg <- prep_calendar_fixture(Sys.Date() + 2)
    prep_write_card(path_in("races", "2027", "stale.yml"),
                    c("date: 2026-12-09", "venue: Wisla", "gender: W", "event: WC",
                      "hill_type: Large", "race_id: 9999"))
    p <- plan_collect(cfg, days = 5)
    expect_match(paste(p$prep_issues, collapse = "\n"), "FIS race 9999")
    expect_true(any(grepl("without a card", vapply(p$actions, `[[`, "", "why"))))
    txt <- render_plan_md(p)
    expect_match(txt, "Preparation issues")
    expect_match(txt, "without a card")
    expect_match(txt, "9999")
  })
})

test_that("preparation never touches the network", {
  with_tmp_root({
    cfg <- prep_calendar_fixture(Sys.Date() + 2)
    calls <- 0L
    with_fake_http(function(...) { calls <<- calls + 1L; stop("network in preparation") }, {
      p <- prepare_collect(cfg, days = 5)
      w <- prepare_write(p$rows)
    })
    expect_equal(calls, 0L)
    expect_equal(length(w$created), 1L)
  })
})

test_that("prepare rejects unknown options before touching anything", {
  with_tmp_root({
    cfg <- prep_repo_config()
    expect_error(prepare_cli(c("--nope"), cfg), "unknown prepare option")
    expect_error(prepare_cli(c("--weekend"), cfg), "Value required")
  })
})