test_that("2026-27 WC race page parses (two rounds, new 'Individual' labels)", {
  x <- parse_race_html(read_fixture_html("7797"), "7797")
  expect_equal(x$meta$kind, "Men's Individual Large Hill")
  expect_equal(x$meta$date, as.Date("2026-11-22"))
  r <- x$results
  expect_equal(nrow(r), 50)
  expect_equal(r$rank[1:3], 1:3)
  expect_equal(r$fis_code[1], "8021")
  expect_equal(r$name[1], "SUNDAL Kristoffer Eriksen")
  expect_equal(r$dist1[1], 136); expect_equal(r$dist2[1], 138)
  expect_equal(r$points[1], 304)
  expect_true(all(is.na(r$dist2[r$rank > 31])))   # top 30 + ties reach round 2
  expect_true(all(!is.na(r$dist2[r$rank <= 30])))
  expect_true(all(r$status == "OK"))
})

test_that("qualification page with a disqualified athlete", {
  x <- parse_race_html(read_fixture_html("8010"), "8010")
  r <- x$results
  expect_equal(nrow(r), 66)
  dsq <- r[r$status == "DSQ", ]
  expect_equal(nrow(dsq), 1)
  expect_equal(dsq$fis_code, "6100")
  expect_true(is.na(dsq$rank))
  expect_equal(sum(!is.na(r$rank)), 65)
})

test_that("last-season page parses and matches legacy ranks", {
  r <- parse_race_html(read_fixture_html("7505"), "7505")$results
  old <- readRDS(fixture("legacy_v2", "jp_3seasons_athlete_results.rds"))
  old <- old[old$race_id == "7505", c("fis_code", "rank")]
  m <- merge(old, r[, c("fis_code", "rank")], by = "fis_code")
  expect_equal(nrow(m), nrow(old))
  expect_equal(m$rank.x, m$rank.y)
})

test_that("hill type and venue normalisation", {
  expect_equal(hill_type_of(c("Individual Large Hill", "Individual Normal Hill Qualification",
                              "Individual Flying Hill", "Team Large Hill")),
               c("Large", "Normal", "Flying", "Large"))
  expect_equal(venue_key(c("Garmisch-Partenkirschen", "Garmisch Partenkirchen", "Ruka", "Lillehammer",
                           "Kulm Bad Mitterndorf/Tauplitz", "Lake Placid, NY/ORDA")),
               c("Garmisch-Partenkirchen", "Garmisch-Partenkirchen", "Ruka", "Lillehammer", "Kulm", "Lake Placid"))
  expect_equal(lookup_hill_size("Ruka", "Large"), 142L)
  expect_true(is.na(lookup_hill_size("Nowhere", "Large")))
})

test_that("season code follows FIS convention", {
  expect_equal(season_of(as.Date(c("2026-11-24", "2027-03-20", "2026-06-30"))), c(2027L, 2027L, 2026L))
})

test_that("team events and tournament standings are not individual races", {
  expect_equal(is_individual_competition(c("Individual Large Hill", "Team Large Hill", "Mixed Team Large Hill",
                                           "Overall Standings", "Individual Normal Hill Qualification")),
               c(TRUE, FALSE, FALSE, FALSE, TRUE))
})
