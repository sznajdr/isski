pool <- data.frame(fis_code = c("6288", "8000", "7091", "8132", "7450", "4321"),
                   name = c("KOBAYASHI Ryoyu", "KOBAYASHI Sakutaro", "PREVC Domen", "PREVC Nika", "HOERL Jan", "STOCH Kamil"),
                   gender = c("M", "M", "M", "W", "M", "M"), stringsAsFactors = FALSE)
no_alias <- data.frame(alias = character(), fis_code = character(), alias_norm = character())

test_that("names resolve in any order, case, accents", {
  expect_equal(resolve_athletes(c("Ryoyu Kobayashi", "PREVC Domen", "Jan Hörl", "4321"), pool, no_alias),
               c("6288", "7091", "7450", "4321"))
})

test_that("ambiguous or unknown names stop instead of guessing", {
  expect_error(resolve_athletes("Kobayashi", pool, no_alias), "not found|ambiguous")
  expect_error(resolve_athletes("Prevc", pool, no_alias), "Prevc")
  expect_error(resolve_athletes("Someone Else", pool, no_alias), "not found")
  expect_error(resolve_athletes("99999", pool, no_alias), "FIS code not in data")
})

test_that("gender filter separates siblings", {
  expect_equal(resolve_athletes("Nika Prevc", pool, no_alias, gender = "W"), "8132")
  expect_error(resolve_athletes("Nika Prevc", pool, no_alias, gender = "M"), "not found")
})

test_that("aliases resolve", {
  al <- data.frame(alias = "Kobayashi R.", fis_code = "6288"); al$alias_norm <- normalize_name(al$alias)
  expect_equal(resolve_athletes("Kobayashi R.", pool, al), "6288")
})

test_that("PL simulation: probabilities are coherent", {
  lw <- log(c(8, 4, 2, 1, 1, 1, 0.5, 0.5, 0.2, 0.2, 0.1, 0.1))
  P <- sim_pl(lw, 20000, 1, ks = c(1, 3, 10))
  expect_equal(sum(P[, "top1"]), 1, tolerance = 1e-9)
  expect_equal(sum(P[, "top3"]), 3, tolerance = 1e-9)
  expect_equal(sum(P[, "top10"]), 10, tolerance = 1e-9)
  # Win probability matches the analytic PL value w_i / sum(w)
  expect_equal(P[, "top1"], exp(lw) / sum(exp(lw)), tolerance = 0.01)
  expect_true(all(P[, "top1"] <= P[, "top3"] & P[, "top3"] <= P[, "top10"]))
})

test_that("pairwise metric: perfect ordering beats reverse", {
  good <- pair_logloss(c(3, 2, 1), c(1, 2, 3), 1)
  bad <- pair_logloss(c(1, 2, 3), c(1, 2, 3), 1)
  expect_lt(good["ll"], bad["ll"]); expect_equal(unname(good["acc"]), 1)
})

test_that("race card parsing validates fields", {
  f <- tempfile(fileext = ".yml")
  yaml::write_yaml(list(date = "2026-11-28", venue = "Ruka", gender = "m", event = "wc", hill_type = "Large"), f)
  c <- read_card(f)
  expect_equal(c$gender, "M"); expect_equal(c$event, "WC"); expect_equal(c$date, as.Date("2026-11-28"))
  yaml::write_yaml(list(date = "2026-11-28", venue = "Ruka"), f)
  expect_error(read_card(f), "missing")
})

test_that("default mode resolves per gender (scalar or map)", {
  expect_equal(per_gender("coherent", "M"), "coherent")
  expect_equal(per_gender(list(M = "coherent", W = "jump"), "W"), "jump")
  expect_equal(per_gender(list(M = "coherent", W = "jump"), "M"), "coherent")
})
