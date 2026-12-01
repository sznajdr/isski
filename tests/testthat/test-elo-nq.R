# Non-qualifier ("did not reach the final round") handling in the Elo engine.

mk_nq <- function(race_id, date, codes, nq, category = "World Cup") {
  data.frame(race_id = race_id, date = as.Date(date), venue = "V", category = category, is_qual = FALSE,
             hill_type = "Large", fis_code = codes, name = codes, rank = seq_along(codes),
             nq = nq, has_final = TRUE, stringsAsFactors = FALSE)
}
x1 <- mk_nq("1", "2025-01-01", c("a", "b", "c", "d"), c(FALSE, FALSE, TRUE, TRUE))

test_that("default config ignores nq columns (v2 behaviour)", {
  x0 <- x1; x0$nq <- FALSE; x0$has_final <- FALSE
  expect_equal(run_elo(x1, elo_config(), progress = FALSE)$ratings,
               run_elo(x0, elo_config(), progress = FALSE)$ratings)
})

test_that("weight < 1 shrinks the loss of non-qualifiers only", {
  base <- run_elo(x1, elo_config(), progress = FALSE)$ratings
  half <- run_elo(x1, elo_config(list(nq = list(weight = 0.5))), progress = FALSE)$ratings
  g <- function(r, id) r$elo_race[r$fis_code == id]
  expect_lt(1500 - g(half, "d"), 1500 - g(base, "d"))
  expect_lt(1500 - g(half, "c"), 1500 - g(base, "c"))
  # zero-sum is kept
  expect_equal(sum(half$elo_race), 4 * 1500, tolerance = 1e-9)
  # weight 0: non-qualifiers keep their rating; the qualifiers' game is unchanged
  zero <- run_elo(x1, elo_config(list(nq = list(weight = 0))), progress = FALSE)$ratings
  expect_equal(g(zero, "c"), 1500); expect_equal(g(zero, "d"), 1500)
})

test_that("tie_among: NQ vs NQ is a draw", {
  # simultaneous mode: all pairs see pre-race ratings, so symmetry is exact
  r <- run_elo(x1, elo_config(list(update_mode = "simultaneous", nq = list(weight = 1, tie_among = TRUE))),
               progress = FALSE)$ratings
  g <- function(id) r$elo_race[r$fis_code == id]
  expect_equal(g("c"), g("d"))
  r0 <- run_elo(x1, elo_config(list(update_mode = "simultaneous")), progress = FALSE)$ratings
  expect_gt(r0$elo_race[r0$fis_code == "c"], r0$elo_race[r0$fis_code == "d"])
})

test_that("only_if_regular protects usual finalists, not usual non-qualifiers", {
  # a always reaches the final, d never does; in the last race both miss it.
  hist <- do.call(rbind, lapply(1:5, function(k) mk_nq(as.character(k), as.Date("2025-01-01") + k,
                                                      c("a", "b", "c", "d"), c(FALSE, FALSE, FALSE, TRUE))))
  last <- mk_nq("9", "2025-02-01", c("b", "c", "a", "d"), c(FALSE, FALSE, TRUE, TRUE))
  cfg_r <- elo_config(list(nq = list(weight = 0, only_if_regular = TRUE, regular_window = 5, regular_share = 0.8)))
  pre <- run_elo(hist, cfg_r, progress = FALSE)$ratings
  post <- run_elo(rbind(hist, last), cfg_r, progress = FALSE)$ratings
  g <- function(r, id) r$elo_race[r$fis_code == id]
  expect_gt(g(post, "a"), g(pre, "a") - 1e-9)   # protected: no loss (may gain vs d)
  expect_lt(g(post, "d"), g(pre, "d"))          # not a regular finalist: normal loss
})

test_that("form_rank_cap caps the rank in form stats, not the Elo order", {
  r <- run_elo(x1, elo_config(list(nq = list(weight = 1, form_rank_cap = 3))), progress = FALSE)
  expect_equal(r$form_history[["d"]], 3)
  expect_equal(r$form_history[["b"]], 2)
  base <- run_elo(x1, elo_config(), progress = FALSE)$ratings
  expect_equal(r$ratings$elo_race[match(base$fis_code, r$ratings$fis_code)], base$elo_race)
})
