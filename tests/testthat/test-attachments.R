test_that("OR policy includes qualification results from saved fixture", {
  expect_identical(attachment_type(c("Official Results", " Qualification Results ",
    "Speed Analysis", "Results Training", "Results Trial Round", "Results 1st Round")),
    c("OR", "OR", "SA", "other", "other", "other"))
  x <- parse_race_html(read_fixture_html("8010"), "8010")
  q <- x$attachments[x$attachments$label == "Qualification Results", , drop = FALSE]
  expect_equal(nrow(q), 1)
  expect_identical(attachment_type(q$label), "OR")
})

test_that("saved fixture retains all attachment pairs without altering results", {
  x <- parse_race_html(read_fixture_html("7797"), "7797")
  expect_identical(x$attachment_schema, 1L)
  expect_equal(nrow(x$attachments), 11)
  expect_identical(x$attachments$label[1], "Official Results")
  expect_identical(x$attachments$url[1], paste0("https://www.fis-ski.com/DB/v2/download/competition-attachment/",
    "52f21e7e-9f02-4810-a550-d577cc31d1b5.pdf"))
  expect_identical(x$attachments$url[x$attachments$label == "Speed Analysis"], paste0(
    "https://www.fis-ski.com/DB/v2/download/competition-attachment/6bee7164-f592-4691-8c71-f8525d8577ee.pdf"))
  expect_equal(nrow(x$results), 50)
  expect_equal(x$results$points[1], 304)
  expect_equal(x$attachment_diagnostics, list(rejected = 0L, duplicates = 0L))
})

test_that("link parser distinguishes empty, invalid, duplicates and unknown types", {
  a <- parse_attachment_links(xml2::read_html('<html><body></body></html>'))
  expect_identical(a$links, data.frame(label = character(), url = character()))
  a <- parse_attachment_links(xml2::read_html(paste0('<html><body>',
    '<div data-ga-download=" Other " data-link="https://example.test/a.pdf"></div>',
    '<div data-ga-download="Other" data-link="https://example.test/a.pdf"></div>',
    '<div data-ga-download="Bad" data-link="javascript:x"></div>',
    '<div data-ga-download="Missing"></div></body></html>')))
  expect_equal(nrow(a$links), 1)
  expect_equal(a$rejected, 2)
  expect_equal(a$duplicates, 1)
  expect_identical(attachment_type(a$links$label), "other")
})

with_attachment_fakes <- function(http, code) {
  old_http <- attachment_http; old_wait <- polite_wait
  assign("attachment_http", http, globalenv())
  assign("polite_wait", function(delay) invisible(NULL), globalenv())
  on.exit({assign("attachment_http", old_http, globalenv()); assign("polite_wait", old_wait, globalenv())})
  force(code)
}
attachment_test_scope <- function() data.frame(race_id = "1", season = 2027L, gender = "M",
  hill_type = "Large", is_qual = FALSE)
attachment_test_object <- function(urls = "https://example.test/a.pdf") {
  list(meta = list(race_id = "1", date = as.Date("2026-11-01")), results = data.frame(rank = 1L),
    fetched_at = as.POSIXct("2026-11-01", tz = "UTC"), attachment_schema = 1L,
    attachments = data.frame(label = rep("Official Results", length(urls)), url = urls))
}
attachment_test_cfg <- function() list(fetch = list(delay_seconds = 1.5, max_retries = 1L))

test_that("collector promotes valid PDFs and resumes without requests", with_tmp_root({
  atomic_save_rds(attachment_test_object(), race_cache_path("1"))
  calls <- 0L
  with_attachment_fakes(function(url, cfg, dest) {
    calls <<- calls + 1L; writeBin(charToRaw("%PDF-test"), dest)
    structure(list(status_code = 200L), class = "response")
  }, {
    collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 2L)
    collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 2L)
  })
  expect_equal(calls, 1)
  m <- attachment_manifest(); expect_length(m$documents, 1)
  expect_true(attachment_cached(m$documents[[1]]))
  expect_identical(readRDS(race_cache_path("1"))$results, data.frame(rank = 1L))
  expect_false(dir.exists(file.path(dirname(attachment_manifest_path()), "collector.lock")))
}))

test_that("future collection does not discover legacy links; enrichment preserves scores", with_tmp_root({
  obj <- attachment_test_object(); obj$attachment_schema <- NULL; obj$attachments <- NULL
  atomic_save_rds(obj, race_cache_path("1"))
  with_attachment_fakes(function(...) stop("NETWORK MUST NOT RUN"), {
    collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 1L)
  })
  expect_false(attachment_inventory(attachment_test_scope())$links_known)
  attachment_observe("1", data.frame(label = character(), url = character()), list(rejected = 0), Sys.time())
  got <- readRDS(race_cache_path("1"))
  expect_identical(got$results, obj$results); expect_identical(got$meta, obj$meta)
  expect_identical(got$fetched_at, obj$fetched_at)
  expect_true(attachment_inventory(attachment_test_scope())$links_known)
  expect_equal(attachment_inventory(attachment_test_scope())$pdf_requests_ceiling, 0)
}))

test_that("attempt cap counts physical retries and stops before another HTTP call", with_tmp_root({
  s <- new.env(); s$attempts <- 0L; s$cap <- 1L; s$consecutive <- 0L
  cfg <- attachment_test_cfg(); cfg$fetch$max_retries <- 3L
  # Avoid real retry backoff in this test by exhausting cap on an otherwise successful first call.
  calls <- 0L
  with_attachment_fakes(function(...) {calls <<- calls + 1L; structure(list(status_code = 200L, content = charToRaw("ok"),
    headers = list(`content-type` = "text/plain; charset=UTF-8")), class = "response")}, {
    expect_equal(attachment_request("https://example.test", cfg, s, "1", "attachment_page"), "ok")
    expect_error(attachment_request("https://example.test", cfg, s, "1", "attachment_page"), "cap exhausted")
  })
  expect_equal(calls, 1); expect_equal(s$attempts, 1)
}))

test_that("rate limits abort immediately and invalid bodies checkpoint errors", with_tmp_root({
  atomic_save_rds(attachment_test_object(), race_cache_path("1"))
  cfg <- attachment_test_cfg(); cfg$fetch$max_retries <- 3L
  calls <- 0L
  with_attachment_fakes(function(...) {calls <<- calls + 1L; structure(list(status_code = 429L), class = "response")}, {
    expect_error(collect_attachments(attachment_test_scope(), cfg, "fetch", "OR", 10L), "access/rate limit")
  })
  expect_equal(calls, 1)
  expect_identical(attachment_manifest()$documents[[1]]$status, "error")
  with_attachment_fakes(function(url, cfg, dest) {
    writeBin(charToRaw("<html>bad</html>"), dest)
    structure(list(status_code = 200L), class = "response")
  }, collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 2L))
  expect_identical(attachment_manifest()$documents[[1]]$status, "error")
  expect_false(file.exists(attachment_manifest()$documents[[1]]$path))
}))

test_that("shared URLs download once and changed links retain historical associations", with_tmp_root({
  obj <- attachment_test_object(); atomic_save_rds(obj, race_cache_path("1"))
  atomic_save_rds(obj, race_cache_path("2"))
  scope <- rbind(attachment_test_scope(), transform(attachment_test_scope(), race_id = "2"))
  calls <- 0L
  with_attachment_fakes(function(url, cfg, dest) {
    calls <<- calls + 1L; writeBin(charToRaw("%PDF-test"), dest)
    structure(list(status_code = 200L), class = "response")
  }, {
    collect_attachments(scope, attachment_test_cfg(), "fetch", "OR", 4L)
    expect_equal(calls, 1)
    obj$attachments$url <- "https://example.test/b.pdf"; atomic_save_rds(obj, race_cache_path("1"))
    collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 4L)
  })
  m <- attachment_manifest(); expect_length(m$documents, 2); expect_length(m$associations, 3)
  expect_equal(sum(vapply(m$associations, function(a) a$current, logical(1))), 2)
}))

test_that("three exhausted operations abort and lock prevents concurrent collector", with_tmp_root({
  urls <- paste0("https://example.test/", 1:4, ".pdf")
  atomic_save_rds(attachment_test_object(urls), race_cache_path("1"))
  calls <- 0L
  with_attachment_fakes(function(...) {calls <<- calls + 1L; stop("offline synthetic failure")}, {
    expect_error(collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 10L),
      "offline synthetic failure")
  })
  expect_equal(calls, 3)
  lock <- file.path(dirname(attachment_manifest_path()), "collector.lock"); dir.create(lock)
  expect_error(collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 10L), "locked")
}))

test_that("a failed HTTP attempt retries with budget and per-attempt logging", with_tmp_root({
  s <- new.env(); s$attempts <- 0L; s$cap <- 2L; s$consecutive <- 0L
  cfg <- attachment_test_cfg(); cfg$fetch$max_retries <- 2L
  calls <- 0L
  with_attachment_fakes(function(...) {
    calls <<- calls + 1L
    if (calls == 1L) stop("synthetic transient")
    structure(list(status_code = 200L, content = charToRaw("ok"),
      headers = list(`content-type` = "text/plain; charset=UTF-8")), class = "response")
  }, expect_equal(attachment_request("https://example.test", cfg, s, "1", "attachment_page"), "ok"))
  expect_equal(s$attempts, 2); expect_equal(s$consecutive, 0)
  log <- read.csv(path_in("data", "raw", "fetch_log.csv"))
  expect_identical(log$status, c("error", "ok"))
}))

test_that("historical discovery enriches only attachment fields", with_tmp_root({
  obj <- attachment_test_object(); obj$attachment_schema <- NULL; obj$attachments <- NULL
  atomic_save_rds(obj, race_cache_path("1"))
  html <- '<html><body><div data-ga-download="Unselected" data-link="https://example.test/a.pdf"></div></body></html>'
  with_attachment_fakes(function(url, cfg, dest) {
    expect_null(dest)
    structure(list(status_code = 200L, content = charToRaw(html),
      headers = list(`content-type` = "text/html; charset=UTF-8")), class = "response")
  }, collect_attachments(attachment_test_scope(), attachment_test_cfg(), "backfill", "OR", 1L))
  got <- readRDS(race_cache_path("1"))
  expect_identical(got$meta, obj$meta); expect_identical(got$results, obj$results)
  expect_identical(got$fetched_at, obj$fetched_at); expect_identical(got$attachment_schema, 1L)
  expect_length(attachment_manifest()$documents, 0)
  expect_equal(nrow(attachment_manifest()$observations[["1"]]$links), 1)
}))

test_that("CLI defaults offline and rejects ambiguous or unfrozen backfills", {
  expect_error(attachments_cli(c("--fetch", "--backfill"), attachment_test_cfg()), "one attachment mode")
  expect_error(attachments_cli(c("--types"), attachment_test_cfg()), "Value required")
  expect_error(attachments_cli(c("--surprise"), attachment_test_cfg()), "Unknown attachment option")
  expect_error(collect_attachments(attachment_test_scope(), attachment_test_cfg(), "fetch", "OR", 0), "Positive integer")
})

test_that("pdf coverage report counts validated sessions and flags recent gaps", {
  races <- data.frame(race_id = c("1", "2", "3", "4"), series = "WC", gender = "M",
                      has_results = TRUE, cancelled = FALSE, season = c(2026L, 2026L, 2027L, 2027L),
                      date = as.Date(c("2026-11-20", "2026-11-27", "2026-12-05", "2026-12-09")),
                      stringsAsFactors = FALSE)
  v <- tempfile(fileext = ".csv")
  utils::write.csv(data.frame(race_id = c(1, 2), fis_code = c(1, 1)), v, row.names = FALSE)
  tab <- pdf_coverage_report(validated_path = v, races = races, as_of = as.Date("2026-12-10"))
  expect_equal(nrow(tab), 2L)
  expect_equal(tab$season, c(2026L, 2027L))
  expect_equal(tab$sessions, c(2L, 2L))
  expect_equal(tab$with_pdf, c(2L, 0L))
  expect_equal(tab$share, c(1, 0))
  expect_equal(attr(tab, "recent_missing"), c("3", "4"))
})

test_that("pdf coverage report degrades to zero coverage when no extraction exists", {
  races <- data.frame(race_id = "9", series = "WC", gender = "W", has_results = TRUE,
                      cancelled = FALSE, season = 2027L, date = as.Date("2026-12-08"),
                      stringsAsFactors = FALSE)
  tab <- suppressMessages(pdf_coverage_report(validated_path = tempfile(), races = races,
                                             as_of = as.Date("2026-12-10")))
  expect_equal(tab$with_pdf, 0L)
  expect_equal(attr(tab, "recent_missing"), "9")
})
