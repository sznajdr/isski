# The ported engine must reproduce legacy skijumpingelo.R (v2) outputs exactly.

legacy_model <- local({
  m <- NULL
  function() {
    if (is.null(m)) {
      x <- legacy_to_elo_input(readRDS(fixture("legacy_v2", "jp_3seasons_athlete_results.rds")))
      m <<- run_elo(x, elo_config(), progress = FALSE)
    }
    m
  }
})

test_that("ratings table matches jp_elo_ratings_v2.rds", {
  m <- legacy_model()
  old <- readRDS(fixture("legacy_v2", "jp_elo_ratings_v2.rds"))
  expect_identical(m$ratings$fis_code, old$fis_code)   # same order (composite desc)
  num <- names(old)[vapply(old, is.numeric, TRUE)]
  for (c in num) expect_equal(unname(m$ratings[[c]]), unname(old[[c]]), tolerance = 1e-9, info = c)
})

test_that("venue stats, form histories and H2H match v2", {
  m <- legacy_model()
  expect_equal(m$venue_stats, readRDS(fixture("legacy_v2", "jp_venue_stats_v2.rds")))
  fh <- readRDS(fixture("legacy_v2", "jp_form_history_v2.rds"))
  expect_equal(m$form_history[sort(names(fh))], fh[sort(names(fh))])
  qh <- readRDS(fixture("legacy_v2", "jp_qual_form_history.rds"))
  expect_equal(m$qual_form_history[sort(names(qh))], qh[sort(names(qh))])
  h_old <- readRDS(fixture("legacy_v2", "jp_h2h_v2.rds"))
  h_new <- h2h_list(list(h2h = m$h2h, ids = m$ids))
  expect_setequal(names(h_new), names(h_old))
  for (k in names(h_old)) expect_equal(h_new[[k]]$wins, h_old[[k]]$wins, info = k)
})

test_that("legacy_v2 prediction reproduces archived Bischofshofen output", {
  m <- legacy_model()
  cfg <- load_config()
  # Start list of the archived run (skijumpingelopred.R, Bischofshofen 2026-01-06).
  codes <- c("6151","2171","6392","5168","7537","6696","7067","7763","8615","5518","8021","7856",
             "5142","4321","6235","5435","8136","6999","6987","5298","7354","2928","6758","8585",
             "6100","5497","6711","6437","6996","6552","219795","7401","4801","219702","7333","7305",
             "5567","6880","8272","7349","7620","6288","5242","7395","7871","7450","6671","8281",
             "4678","7091")
  a <- build_prediction_ratings(m, codes, "Bischofshofen", "WC", "Large", cfg$predict)
  a <- a[order(-a$pred_rating, method = "radix"), ]
  old <- utils::read.csv(fixture("legacy_v2", "pred_20260106_Bischofshofen_WC_HS142.csv"), check.names = FALSE)
  expect_identical(a$name, old$Name)
  expect_equal(a$pred_rating, old$Rating, tolerance = 1e-9)
  p <- sim_legacy(10^(a$pred_rating / 250), 2000, as.numeric(as.Date("2026-01-06")))
  # Full 50k sims take ~20 s; with 2k sims just check the ranking of favourites.
  expect_equal(order(-p$win)[1:2], order(-old$`Win%`)[1:2])
})

test_that("legacy H2H probabilities match archived file", {
  m <- legacy_model()
  cfg <- load_config()
  old <- utils::read.csv(fixture("legacy_v2", "h2h_20260106_Bischofshofen_WC_HS142.csv"), check.names = FALSE)
  r <- m$ratings
  codes <- r$fis_code
  a <- build_prediction_ratings(m, codes, "Bischofshofen", "WC", "Large", cfg$predict)
  get <- function(nm) a$pred_rating[match(nm, a$name)]
  p1 <- 1 / (1 + 10^(-(get(old$Player1) - get(old$Player2)) / 1000))
  expect_equal(round(p1 * 100, 1), old$`P1%`)
})
