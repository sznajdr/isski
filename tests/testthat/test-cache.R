test_that("final cached race is not re-fetched (no network)", {
  with_tmp_root({
    saveRDS(parse_race_html(read_fixture_html("7797"), "7797"), race_cache_path("7797"))
    calls <- 0
    got <- with_fake_http(function(...) { calls <<- calls + 1; stop("network!") },
                          fetch_race("7797", list(fetch = list(delay_seconds = 0)), race_date = "2026-11-22"))
    expect_equal(calls, 0)
    expect_equal(nrow(got$results), 50)
  })
})

test_that("future races are never fetched", {
  with_tmp_root({
    calls <- 0
    got <- with_fake_http(function(...) { calls <<- calls + 1; "" },
                          fetch_race("1", list(fetch = list(delay_seconds = 0)), race_date = Sys.Date() + 3))
    expect_null(got)
    expect_equal(calls, 0)
  })
})

test_that("missing race is fetched once, parsed and cached", {
  with_tmp_root({
    calls <- 0
    html <- read_fixture_html("7797")
    got <- with_fake_http(function(...) { calls <<- calls + 1; html },
                          fetch_race("7797", list(fetch = list(delay_seconds = 0)), race_date = "2026-11-22"))
    expect_equal(calls, 1)
    expect_true(file.exists(race_cache_path("7797")))
    expect_equal(nrow(got$results), 50)
  })
})
