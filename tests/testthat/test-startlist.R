# Start lists: FIS serves the start list on the results URL before a race.
# Fixture race_7802_startlist.html = Ruka M WC 2026-11-28, fetched 2026-11-28 00:4x
# (one reasoned call; "Order Bib FIS code Athlete Year Nation", 50 rows).

startlist_html <- function() read_fixture_html("7802_startlist")

test_that("start-list page is recognised and never yields ranks", {
  x <- parse_race_html(startlist_html(), "7802")
  expect_equal(x$meta$page_type, "startlist")
  expect_equal(nrow(x$results), 50)
  expect_true(all(is.na(x$results$rank)))
  expect_true(all(x$results$status == "START"))
  expect_equal(sort(x$results$start_order), 1:50)
  expect_equal(x$results$name[x$results$start_order == 1], "KESSELI Juri")
  expect_equal(cached_page_type(x), "startlist")
})

test_that("results pages stay results", {
  for (id in c("7797", "8010", "7505")) {
    x <- parse_race_html(read_fixture_html(id), id)
    expect_equal(x$meta$page_type, "results")
    expect_false(any(x$results$status == "START"))
    expect_equal(cached_page_type(x), "results")
  }
})

test_that("old caches without page_type: ranked rows with no scores are a start list", {
  r <- data.frame(rank = 1:3, bib = 3:1, fis_code = c("1", "2", "3"), name = c("A", "B", "C"),
                  dist1 = NA_real_, pts1 = NA_real_, points = NA_real_, status = "OK", stringsAsFactors = FALSE)
  s <- classify_startlist(r)
  expect_true(all(is.na(s$rank))); expect_equal(s$start_order, 1:3); expect_true(all(s$status == "START"))
  r$points <- c(120, 110, 100)
  expect_equal(classify_startlist(r)$rank, 1:3)
})

test_that("a start-list cache is not final; dead empty pages are", {
  x <- parse_race_html(startlist_html(), "7802")
  x$meta$date <- Sys.Date() - 5; x$fetched_at <- Sys.time()
  expect_false(race_cache_is_final(x))
  empty <- list(meta = list(date = Sys.Date() - 400), results = x$results[0, ], fetched_at = Sys.time())
  expect_true(race_cache_is_final(empty))
  fresh_empty <- list(meta = list(date = Sys.Date() - 3), results = x$results[0, ], fetched_at = Sys.time())
  expect_false(race_cache_is_final(fresh_empty))
})

test_that("future races: start lists only with ahead_days, never by default", {
  with_tmp_root({
    calls <- 0
    html <- startlist_html()
    cfg0 <- list(fetch = list(delay_seconds = 0))
    got <- with_fake_http(function(...) { calls <<- calls + 1; html },
                          fetch_race("7802", cfg0, race_date = Sys.Date() + 1))
    expect_null(got); expect_equal(calls, 0)
    got <- with_fake_http(function(...) { calls <<- calls + 1; html },
                          fetch_race("7802", cfg0, race_date = Sys.Date() + 1, ahead_days = 1))
    expect_equal(calls, 1); expect_equal(cached_page_type(got), "startlist")
  })
})

test_that("fetch_startlists skips pages fetched in the last 30 min (no hammering)", {
  with_tmp_root({
    calls <- 0
    html <- startlist_html()
    cal <- data.frame(race_id = "7802", date = as.character(Sys.Date()), time = "17:30", place = "Ruka",
                      gender = "M", competition = "Individual Large Hill", cancelled = FALSE, stringsAsFactors = FALSE)
    cfg0 <- list(fetch = list(delay_seconds = 0))
    with_fake_http(function(...) { calls <<- calls + 1; html }, {
      fetch_startlists(cal, cfg0, days = 1)
      fetch_startlists(cal, cfg0, days = 1)
    })
    expect_equal(calls, 1)
  })
})

# processed-like fixture for card_startlist
sl_processed <- function() {
  d <- as.Date("2026-11-28")
  races <- data.frame(race_id = c("q1", "r1", "old"), date = c(d - 1, d, d - 6), time = c("18:15", "17:30", "16:00"),
                      venue = c("Ruka", "Ruka", "Lillehammer"), gender = "M", is_qual = c(TRUE, FALSE, FALSE),
                      category = c("Qualification", "World Cup", "World Cup"), cancelled = FALSE,
                      has_results = c(TRUE, FALSE, TRUE), stringsAsFactors = FALSE)
  q <- data.frame(race_id = "q1", fis_code = sprintf("%03d", 1:60), rank = 1:60, status = "OK", start_order = NA_integer_, bib = 60:1)
  o <- data.frame(race_id = "old", fis_code = sprintf("%03d", 100:149), rank = 1:50, status = "OK", start_order = NA_integer_, bib = 1:50)
  res <- rbind(q, o)
  ath <- data.frame(fis_code = unique(res$fis_code), name = paste("ATH", unique(res$fis_code)), gender = "M", stringsAsFactors = FALSE)
  list(races = races, results = res, athletes = ath)
}
sl_card <- function(sl = "fis") list(date = as.Date("2026-11-28"), venue = "Ruka", gender = "M", event = "WC",
                                     hill_type = "Large", startlist = sl, id = "t")

test_that("startlist: fis prefers the race's own list, then the qualification top 50", {
  p <- sl_processed()
  got <- card_startlist(sl_card(), p)
  expect_equal(attr(got, "source"), "fis_qual"); expect_equal(length(got), 50); expect_equal(got[1], "001")
  st <- data.frame(race_id = "r1", fis_code = c("005", "003", "001"), rank = NA_integer_, status = "START",
                   start_order = 1:3, bib = 3:1)
  p$results <- rbind(p$results, st)
  got <- card_startlist(sl_card(), p)
  expect_equal(attr(got, "source"), "fis"); expect_equal(as.vector(got), c("005", "003", "001"))
})

test_that("startlist: fis falls back to previous when nothing is cached; previous is labelled", {
  p <- sl_processed()
  p$races <- p$races[p$races$race_id != "q1", ]
  got <- card_startlist(sl_card(), p)
  expect_equal(attr(got, "source"), "previous"); expect_equal(length(got), 50)
  expect_equal(attr(card_startlist(sl_card("previous"), sl_processed()), "source"), "previous")
})

test_that("re-pricing on a better start list keeps the earlier prediction", {
  d <- file.path(tempfile(), "card", "blend"); dir.create(d, recursive = TRUE)
  yaml::write_yaml(list(startlist = "previous"), file.path(d, "meta.yml"))
  card <- list(.codes = structure("1", source = "fis"))
  prepare_out_dir(d, card)
  expect_true(dir.exists(paste0(d, "@previous-unknown")))
  expect_true(dir.exists(d)); expect_false(file.exists(file.path(d, "meta.yml")))
  # Same-source reruns also preserve the earlier forecast.
  yaml::write_yaml(list(startlist = "fis"), file.path(d, "meta.yml"))
  prepare_out_dir(d, card)
  expect_true(file.exists(paste0(d, "@fis-unknown/meta.yml")))
  expect_false(file.exists(file.path(d, "meta.yml")))
})

test_that("build: an old start-list cache (no page_type, rank = order) loads as START rows", {
  with_tmp_root({
    x <- parse_race_html(startlist_html(), "7802")
    x$meta$page_type <- NULL                      # as written before 2026-11-28
    x$results$rank <- x$results$start_order; x$results$status <- "OK"; x$results$start_order <- NULL
    saveRDS(x, race_cache_path("7802"))
    got <- load_cached_races("7802")$results
    expect_equal(nrow(got), 50)
    expect_true(all(is.na(got$rank))); expect_true(all(got$status == "START"))
  })
})
