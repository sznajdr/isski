mk <- function(race_id, date, ranks, codes, category = "World Cup", is_qual = FALSE, hill = "Large", venue = "V") {
  data.frame(race_id = race_id, date = as.Date(date), venue = venue, category = category, is_qual = is_qual,
             hill_type = hill, fis_code = codes, name = codes, rank = ranks, stringsAsFactors = FALSE)
}

test_that("pairwise update is zero-sum and winner gains", {
  x <- mk("1", "2025-01-01", 1:3, c("a", "b", "c"))
  m <- run_elo(x, elo_config(), progress = FALSE)
  r <- m$ratings
  expect_equal(sum(r$elo_overall), 3 * 1500, tolerance = 1e-9)
  expect_equal(sum(r$elo_race), 3 * 1500, tolerance = 1e-9)
  expect_true(r$elo_race[r$fis_code == "a"] > 1500)
  expect_true(r$elo_race[r$fis_code == "c"] < 1500)
  expect_equal(unique(r$elo_qual), 1500)
})

test_that("first pair update uses K = 32 * weight / sqrt(n)", {
  x <- mk("1", "2025-01-01", 1:2, c("a", "b"))
  m <- run_elo(x, elo_config(), progress = FALSE)
  k <- 32 * 1.15 / sqrt(2)
  expect_equal(m$ratings$elo_overall[m$ratings$fis_code == "a"], 1500 + k * 0.5)
})

test_that("qualification moves qual Elo with doubled K but not race/hill Elo", {
  x <- mk("1", "2025-01-01", 1:2, c("a", "b"), category = "Qualification", is_qual = TRUE)
  m <- run_elo(x, elo_config(), progress = FALSE)
  a <- m$ratings[m$ratings$fis_code == "a", ]
  k <- 32 * 0.25 / sqrt(2)
  expect_equal(a$elo_qual, 1500 + 2 * k * 0.5)
  expect_equal(a$elo_race, 1500)
  expect_equal(a$elo_large_hill, 1500)
  expect_equal(a$elo_overall, 1500 + k * 0.5)
})

test_that("qual_in_overall = FALSE keeps overall untouched in quals", {
  x <- mk("1", "2025-01-01", 1:2, c("a", "b"), category = "Qualification", is_qual = TRUE)
  m <- run_elo(x, elo_config(list(qual_in_overall = FALSE, h2h_include_qual = FALSE)), progress = FALSE)
  expect_equal(unique(m$ratings$elo_overall), 1500)
  expect_equal(sum(m$h2h), 0)
})

test_that("simultaneous mode is zero-sum and order independent of processing", {
  x <- mk("1", "2025-01-01", 1:4, c("a", "b", "c", "d"))
  m <- run_elo(x, elo_config(list(update_mode = "simultaneous")), progress = FALSE)
  expect_equal(sum(m$ratings$elo_race), 4 * 1500, tolerance = 1e-9)
  expect_true(all(diff(m$ratings$elo_race[match(c("a", "b", "c", "d"), m$ratings$fis_code)]) < 0))
})

test_that("hook sees only strictly earlier races", {
  x <- rbind(mk("1", "2025-01-01", 1:2, c("a", "b")), mk("2", "2025-01-05", 1:2, c("b", "a")))
  seen <- list()
  run_elo(x, elo_config(), hook = function(d, s) seen[[as.character(d)]] <<- s$ratings,
          hook_dates = as.Date(c("2025-01-01", "2025-01-05")), progress = FALSE)
  expect_equal(unique(seen[["2025-01-01"]]$elo_race), 1500)
  expect_true(seen[["2025-01-05"]]$elo_race[seen[["2025-01-05"]]$fis_code == "a"] > 1500)
})
