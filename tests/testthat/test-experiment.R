# Research mechanisms (off by default) and experiment-runner helpers. Offline, synthetic.

mk_jx <- function(z, codes = "A", cats = "World Cup", start = as.Date("2026-01-01")) {
  n <- length(z)
  data.frame(race_id = sprintf("r%02d", seq_len(n)), fis_code = rep_len(codes, n), round = 1L,
             pts = 100 + z, date = start + seq_len(n) - 1, venue = "V",
             category = rep_len(cats, n), is_qual = FALSE, hill_type = "Large", z = z,
             stringsAsFactors = FALSE)
}
state_vec <- function(st) c(st$mu, st$form, st$lsig2, st$hill)

test_that("neutral research settings leave the replay identical", {
  j <- mk_jx(c(1, 1.5, 0.8, -2, 0.3, 1.1, 1.2, 1.4), cats = c("World Cup", "Continental Cup"))
  j$mf_flag <- c(FALSE, TRUE, rep(FALSE, 6))
  base <- run_jump_model(j, jump_config())
  same <- run_jump_model(j, jump_config(list(cat_offset = list(`Continental Cup` = 0), mf_delta = 0, run_gamma = 1)))
  expect_identical(state_vec(base), state_vec(same))
  expect_null(base$run_hits)
})

test_that("E1 gamma applies only on the third same-sign residual", {
  j <- mk_jx(c(1, 1, 1, 1))
  st <- run_jump_model(j, jump_config(list(run_gamma = 0.5)))
  # residuals stay positive (form/mu lag the z=1 level), so rows 3 and 4 trigger
  expect_equal(unname(st$run_hits[["hits"]]), 2)
  expect_equal(unname(st$run_hits[["rows"]]), 4)
  j2 <- mk_jx(c(1, -1, 1, -1))
  expect_equal(unname(run_jump_model(j2, jump_config(list(run_gamma = 0.5)))$run_hits[["hits"]]), 0)
  b <- run_jump_model(j, jump_config()); e <- run_jump_model(j, jump_config(list(run_gamma = 0.5)))
  expect_lt(e$form, b$form)
})

test_that("E1 null uses a seeded rate, not residual signs", {
  j <- mk_jx(rnorm(200, 0, 1) * 0 + seq(-1, 1, length.out = 200))
  a1 <- run_jump_model(j, jump_config(list(run_gamma = 0.5, run_null = list(rate = 0.25, seed = 3))))
  a2 <- run_jump_model(j, jump_config(list(run_gamma = 0.5, run_null = list(rate = 0.25, seed = 3))))
  expect_identical(a1$run_hits, a2$run_hits)
  expect_true(abs(a1$run_hits[["hits"]] / 200 - 0.25) < 0.1)
})

test_that("E3b subtracts offsets only for listed categories", {
  j <- mk_jx(c(1, 1), cats = c("Continental Cup", "World Cup"), codes = c("A", "B"))
  st0 <- run_jump_model(j, jump_config())
  st <- run_jump_model(j, jump_config(list(cat_offset = list(`Continental Cup` = 1))))
  expect_lt(st$mu[st$ids == "A"], st0$mu[st0$ids == "A"])
  expect_equal(st$mu[st$ids == "B"], st0$mu[st0$ids == "B"])
})

test_that("E4 missed-final flag is regular-finalist and point-in-time", {
  mk <- function(made) {  # one athlete A + filler B always in final; one race per day
    rows <- list()
    for (k in seq_along(made)) {
      d <- as.Date("2026-01-01") + k
      rid <- sprintf("w%02d", k)
      rows[[length(rows) + 1]] <- data.frame(race_id = rid, fis_code = c("A", "B"), round = 1L, date = d,
                                             category = "World Cup", is_qual = FALSE, stringsAsFactors = FALSE)
      rows[[length(rows) + 1]] <- data.frame(race_id = rid, fis_code = c(if (made[k]) "A", "B"), round = 2L,
                                             date = d, category = "World Cup", is_qual = FALSE, stringsAsFactors = FALSE)
    }
    do.call(rbind, rows)
  }
  f <- jump_flag_missed_finals(mk(c(TRUE, TRUE, TRUE, FALSE, FALSE)))
  fa <- f[f$fis_code == "A" & f$round == 1, ]
  expect_equal(fa$mf_flag, c(FALSE, FALSE, FALSE, TRUE, TRUE))  # race 5: 3 of last 4 made -> still regular
  f2 <- jump_flag_missed_finals(mk(c(TRUE, TRUE, FALSE, TRUE)))
  expect_false(any(f2$mf_flag))                                  # only 2 earlier finals before race 3
  # adding a later race never changes earlier flags
  f3 <- jump_flag_missed_finals(mk(c(TRUE, TRUE, TRUE, FALSE, FALSE, TRUE)))
  expect_equal(f3$mf_flag[seq_len(nrow(f))], f$mf_flag)
  expect_false(any(f$mf_flag[f$round == 2]))
})

test_that("blend_field g = 0 is unchanged; E2 weight and permutation behave", {
  ps <- c(3, 1, 2, 5); jm <- c(0.2, 0.9, -0.1, 0.4)
  b0 <- blend_field(ps, jm, 0.25)
  expect_equal(b0$s_blend, 0.25 * b0$z_prod + 0.75 * b0$z_jump)
  b1 <- blend_field(ps, jm, 0.25, g = 0.1)
  aa <- pmin(pmax(0.25 + 0.1 * abs(b0$z_prod - b0$z_jump), 0), 1)
  expect_equal(b1$s_blend, aa * b0$z_prod + (1 - aa) * b0$z_jump)
  bp1 <- blend_field(ps, jm, 0.25, g = 0.1, perm_seed = 7)
  bp2 <- blend_field(ps, jm, 0.25, g = 0.1, perm_seed = 7)
  expect_identical(bp1$s_blend, bp2$s_blend)
})

test_that("production config: batch-1 mechanisms on for men, off for women", {
  cfg <- load_config(file.path(root, "config", "settings.yml"))
  jm <- jump_config(cfg$jump, gender = "M"); jw <- jump_config(cfg$jump, gender = "W")
  expect_equal(jm$run_gamma, 0.5)
  expect_equal(jm$cat_offset[["Continental Cup"]], 1.6)
  expect_equal(jw$run_gamma, 1)
  expect_null(jw$cat_offset)
  # code defaults stay off
  expect_equal(jump_config()$run_gamma, 1); expect_null(jump_config()$cat_offset)
})

test_that("spec validation rejects bad specs", {
  ok <- list(id = "t", variants = list(list(id = "B0", family = "baseline"),
                                        list(id = "E1", family = "x", grid = list(jump.run_gamma = c(0.5, 0.75)))))
  expect_silent(validate_exp_spec(ok))
  bad <- ok; bad$variants[[2]]$grid <- list(jump.nope = 1)
  expect_error(validate_exp_spec(bad), "unknown grid params")
  bad <- ok; bad$variants[[2]]$grid <- list(jump.run_gamma = 1:4, jump.skill_n0 = 1:2)
  expect_error(validate_exp_spec(bad), "max 6")
  bad <- ok; bad$variants[[2]]$id <- "B0"
  expect_error(validate_exp_spec(bad), "duplicate")
  bad <- ok; bad$variants[[2]]$colour <- "red"
  expect_error(validate_exp_spec(bad), "unknown keys")
  bad <- ok; bad$variants[[2]]$control <- list(kind = "run_random", of = "E9")
  expect_error(validate_exp_spec(bad), "EARLIER")
  pg <- exp_grid_points(list(blend.a = list(M = c(0.2, 0.3), W = 0.5)), "M")
  expect_equal(nrow(pg), 2)
  expect_equal(nrow(exp_grid_points(list(blend.a = list(M = c(0.2, 0.3), W = 0.5)), "W")), 1)
  ap <- exp_apply_point(list(jump.cat_offset.COC = 0.7, jump.form_gain_mult = 0.5), jump_config(), 0.25)
  expect_equal(ap$jcfg$cat_offset[["Continental Cup"]], 0.7)
  expect_equal(ap$jcfg$form_gain, 0.175)
  ap2 <- exp_apply_point(list(jump.offset_mu_weight = 0), jump_config(), 0.25)
  expect_equal(ap2$jcfg$offset_mu_weight, 0)
  expect_equal(jump_config()$offset_mu_weight, 1)   # production default
  ap3 <- exp_apply_point(list(jump.mu_gain_floor = 0.02), jump_config(), 0.25)
  expect_equal(ap3$jcfg$mu_gain_floor, 0.02)
  expect_equal(jump_config()$mu_gain_floor, 0)      # production default: no forgetting
})

test_that("paired stats and survivor screen", {
  s <- paired_stats(c(-1, -2, -3, 0), cluster = c("a", "a", "b", "b"))
  expect_equal(s[["mean"]], -1.5); expect_equal(s[["n"]], 4); expect_equal(s[["n_clusters"]], 2)
  expect_true(is.finite(s[["se_cluster"]]))
  expect_true(is_dev_survivor(-0.01, -0.001))
  expect_false(is_dev_survivor(-0.01, 0.001))
  expect_false(is_dev_survivor(NA, -1))
  expect_equal(weekend_key("V", as.Date("2026-01-02")), weekend_key("V", as.Date("2026-01-04")))
})

test_that("run dirs: partial never summarised, duplicates refused", {
  root <- tempfile("exp"); dir.create(root)
  d <- exp_run_dirs(root, "r1")
  expect_equal(exp_completed_runs(root), character(0))
  writeLines("x: 1", file.path(d$partial, "manifest.yml"))
  expect_equal(exp_completed_runs(root), character(0))
  exp_promote(d)
  expect_equal(exp_completed_runs(root), "r1")
  expect_error(exp_run_dirs(root, "r1"), "already exists")
})
