test_that("both CSV schemas preserve values and FIS identifiers", {
  r <- data.frame(Name = "Jumper", fis_code = "0012", rated = TRUE, Rating = 1.2,
    `Win%` = 16.6, WinOdds = 6.01, `Top3%` = 46.4, `Top10%` = 96.1, check.names = FALSE)
  f <- tempfile(fileext = ".csv")
  write_prediction_csv(r, f, "race")
  expect_true("win_probability_pct" %in% names(utils::read.csv(f)))
  expect_equal(read_prediction_csv(f, "race"), r)
  utils::write.csv(r, f, row.names = FALSE)
  expect_equal(read_prediction_csv(f, "race"), r)
  h <- data.frame(`#` = 1, Player1 = "A", Player2 = "B", `P1%` = 58,
    fis1 = "001", fis2 = "002", check.names = FALSE)
  write_prediction_csv(h, f, "h2h")
  expect_equal(read_prediction_csv(f, "h2h"), h)
})

test_that("event labels distinguish weekend races without model changes", {
  r <- data.frame(race_id = c("q", "a", "b"), event_id = "e", venue = "Ruka", gender = "M", series = "WC",
    date = as.Date(c("2026-11-27", "2026-11-28", "2026-11-29")), time = c("18:15", "17:30", "15:20"),
    is_qual = c(TRUE, FALSE, FALSE), hill_type = "Large", hill_size = 142)
  card <- list(date = as.Date("2026-11-28"), venue = "Ruka", gender = "M", event = "WC", race_id = "a")
  e <- event_context(card, list(races = r))
  expect_match(e$title, "Race 1 of 2")
  expect_equal(e$start, "17:30")
  expect_equal(length(e$weekend), 3)
  expect_equal(source_label("previous"), "Previous-race ranked finishers (not a confirmed entry list)")
})

test_that("settlement accepts both schemas with identical scores and separate versions", {
  with_tmp_root({
    card <- list(id = "t", race_id = "r", date = as.Date("2026-11-28"), gender = "M", event = "WC", venue = "Ruka")
    p <- list(results = data.frame(race_id = "r", fis_code = c("001", "002"), rank = c(1, 2)))
    r <- data.frame(Name = c("A", "B"), fis_code = c("001", "002"), `Win%` = c(60, 40),
      `Top3%` = c(100, 100), `Top10%` = c(100, 100), check.names = FALSE)
    h <- data.frame(fis1 = "001", fis2 = "002", `P1%` = 60, check.names = FALSE)
    for (v in c("blend", "blend@previous")) {
      d <- path_in("outputs", "predictions", "t", v); ensure_dir(d)
      if (v == "blend") {
        write_prediction_csv(r, file.path(d, "race.csv"), "race")
        write_prediction_csv(h, file.path(d, "h2h.csv"), "h2h")
      } else {
        utils::write.csv(r, file.path(d, "race.csv"), row.names = FALSE)
        utils::write.csv(h, file.path(d, "h2h.csv"), row.names = FALSE)
      }
    }
    a <- settle_card(card, p, "blend"); b <- settle_card(card, p, "blend@previous")
    expect_equal(a$win_ll, b$win_ll); expect_equal(a$h2h_ll, b$h2h_ll)
    settle_card(card, p, "blend")
    sc <- utils::read.csv(path_in("outputs", "scorecard.csv"))
    expect_equal(nrow(sc), 2)
    expect_setequal(sc$mode, c("blend", "blend@previous"))
    d <- path_in("outputs", "predictions", "t", "blend")
    yaml::write_yaml(list(startlist = "fis", created = "2026-11-28 01:00:00"), file.path(d, "meta.yml"))
    prepare_out_dir(d, list())
    sc <- utils::read.csv(path_in("outputs", "scorecard.csv"))
    expect_false("blend" %in% sc$mode)
    expect_true("blend@fis-20261128010000" %in% sc$mode)
  })
})

test_that("readable layout separates current, history, and alternative models", {
  with_tmp_root({
    root <- path_in("outputs", "predictions")
    d <- forecast_current_path(root, "t", "blend")
    expect_equal(d, file.path(root, "t", "current-prediction"))
    expect_equal(forecast_current_path(root, "t", "coherent"), file.path(root, "t", "model-comparisons", "elo-score-only", "latest"))
    expect_equal(forecast_current_path(root, "t", "jump"), file.path(root, "t", "model-comparisons", "jump-performance-only", "latest"))
    ensure_dir(d)
    yaml::write_yaml(list(mode = "blend", startlist = "previous", created = "2026-11-28 01:00:00"), file.path(d, "meta.yml"))
    writeLines("athlete,win_probability_pct\nA,60", file.path(d, "race.csv"))
    expect_equal(resolve_forecast_dir(root, "t", "blend"), d)
    prepare_out_dir(d, list())
    archived <- file.path(root, "t", "earlier-predictions", "2026-11-28_01-00-00")
    expect_true(file.exists(file.path(archived, "race.csv")))
    expect_equal(forecast_dirs(file.path(root, "t")), archived)
    expect_false(forecast_is_current(forecast_relative(archived, file.path(root, "t"))))
    expect_true(forecast_is_current("model-comparisons/elo-score-only/latest"))
    card <- list(id = "t", race_id = "r", date = as.Date("2026-11-28"), gender = "M", event = "WC", venue = "Ruka")
    rr <- data.frame(Name = "A", fis_code = "001", `Win%` = 60, `Top3%` = 100, `Top10%` = 100, check.names = FALSE)
    write_prediction_csv(rr, file.path(d, "race.csv"), "race")
    yaml::write_yaml(list(mode = "blend", startlist = "fis", created = "2026-11-28 02:00:00"), file.path(d, "meta.yml"))
    scored <- settle_card(card, list(results = data.frame(race_id = "r", fis_code = "001", rank = 1)), "blend")
    expect_equal(scored$mode, "current-prediction")
    prepare_out_dir(d, card)
    sc <- utils::read.csv(path_in("outputs", "scorecard.csv"))
    expect_equal(sc$mode, "earlier-predictions/2026-11-28_02-00-00")
  })
})

test_that("repeated forecasts never replace an earlier run", {
  d <- file.path(tempfile(), "blend"); dir.create(d, recursive = TRUE)
  yaml::write_yaml(list(startlist = "fis", created = "2026-11-28 01:01:04"), file.path(d, "meta.yml"))
  prepare_out_dir(d, list(.codes = structure("1", source = "fis")))
  expect_true(file.exists(paste0(d, "@fis-20261128010104/meta.yml")))
  expect_false(file.exists(file.path(d, "meta.yml")))
})
