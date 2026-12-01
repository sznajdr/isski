# Jump-level challenger model tests (offline, synthetic data only).

pool <- data.frame(fis_code = c("6288", "7091", "7450"), name = c("KOBAYASHI Ryoyu", "PREVC Domen", "HOERL Jan"),
                   gender = c("M", "M", "M"), stringsAsFactors = FALSE)
mk_processed <- function() list(races = data.frame(), results = data.frame(), athletes = pool)
no_adjust_card <- list(id = "t", gender = "M")

# minimal jump table for the replay engine
mk_j <- function(z_list, start = as.Date("2026-01-01")) {
  rows <- list()
  for (a in names(z_list)) {
    zs <- z_list[[a]]
    for (i in seq_along(zs)) {
      rows[[length(rows) + 1]] <- data.frame(
        race_id = sprintf("r%s_%d", a, i), fis_code = a, round = 1L, pts = 100 + zs[[i]] * 10,
        date = start + i - 1, venue = "V", category = "World Cup", is_qual = FALSE,
        hill_type = "Large", z = zs[[i]], stringsAsFactors = FALSE)
    }
  }
  do.call(rbind, rows)
}

test_that("jump_config resolves per-gender form params (priced == judged)", {
  jm <- jump_config(list(form_gain = list(M = 0.35, W = 0.2),
                         form_halflife_days = list(M = 60, W = 60)), gender = "M")
  expect_equal(jm$form_gain, 0.35); expect_equal(jm$form_halflife_days, 60)
  jw <- jump_config(list(form_gain = list(M = 0.35, W = 0.2),
                         form_halflife_days = list(M = 60, W = 60)), gender = "W")
  expect_equal(jw$form_gain, 0.2); expect_equal(jw$form_halflife_days, 60)
  js <- jump_config(list(form_gain = 0.3))
  expect_equal(js$form_gain, 0.3)   # scalars pass through (both genders)
})

test_that("fit grid expands all combos", {
  g <- jump_fit_grid(list(form_gain = c(0.2, 0.5), form_halflife_days = c(14, 30)))
  expect_equal(length(g), 4)
  expect_true(any(vapply(g, function(c) c$form_gain == 0.5 && c$form_halflife_days == 14, TRUE)))
  expect_equal(jump_fit_grid(NULL), list(list()))
})

test_that("jump_rows_for z-scores are robust within (race, round)", {
  res <- data.frame(race_id = rep("r1", 5), fis_code = c("6288", "7091", "7450", "1111", "2222"),
                    pts1 = c(130, 120, 110, 100, 90), pts2 = rep(NA_real_, 5), stringsAsFactors = FALSE)
  races <- data.frame(race_id = "r1", gender = "M", cancelled = FALSE, has_results = TRUE,
                      date = as.Date("2026-01-01"), venue = "V", category = "World Cup",
                      is_qual = FALSE, hill_type = "Large", stringsAsFactors = FALSE)
  j <- jump_rows_for(list(races = races, results = res, athletes = pool), "M", jump_config())
  expect_equal(nrow(j), 5)
  # median z is 0, symmetric around it under median/MAD
  expect_equal(j$z[order(j$pts)][3], 0, tolerance = 1e-12)
  expect_equal(j$z[order(j$pts)][1], -j$z[order(j$pts)][5], tolerance = 1e-12)
})

test_that("one fat-tail draw barely moves mu, but does move form (Prevc effect)", {
  jc <- jump_config()
  good <- rep(0.8, 30)
  j2 <- mk_j(list(A = good))
  tab2 <- jump_state_table(run_jump_model(j2, jc), jc)
  expect_gt(tab2$mu[1], 0.1)
  expect_equal(tab2$mu[1] + tab2$form[1], 0.8, tolerance = 0.3)   # effective level tracked
  j <- mk_j(list(A = c(good, -3.0)))
  tab <- jump_state_table(run_jump_model(j, jc), jc)
  # the single bad jump moves form clearly, mu almost not at all
  expect_lt(tab$form[1], tab2$form[1] - 0.1)
  expect_gt(tab$mu[1], tab2$mu[1] - 0.05)
  expect_gt(tab$mu[1] + tab$form[1], 0.3)                        # still priced strong
})

test_that("repeated weak jumps move the rating and mu", {
  jc <- jump_config()
  j <- mk_j(list(B = rep(-2, 15)))
  tab <- jump_state_table(run_jump_model(j, jc), jc)
  expect_lt(tab$mu[1] + tab$form[1], -1.2)
  expect_lt(tab$mu[1], -0.2)
})

test_that("one crash does not blow up sigma (Kraft at Lillehammer)", {
  set.seed(1)
  jc <- jump_config()
  steady <- rep(1.0, 60) + rnorm(60, 0, 0.5)
  tab0 <- jump_state_table(run_jump_model(mk_j(list(K = steady)), jc), jc)
  tab <- jump_state_table(run_jump_model(mk_j(list(K = c(steady, -6.0))), jc), jc)
  expect_lt(tab$sigma[1], 1.3)                # a single z=-6 draw is a fat-tail event, not 3x volatility
  expect_gt(tab$mu[1], tab0$mu[1] - 0.05)     # and it barely touches the skill estimate
  expect_gt(tab$mu[1] + tab$form[1], 0.6)     # the athlete is still priced strong
})

test_that("volatile athlete earns higher sigma than consistent one", {
  jc <- jump_config()
  j <- mk_j(list(NOISY = rep(c(2, -2), 12), STEADY = rep(0, 24)))
  tab <- jump_state_table(run_jump_model(j, jc), jc)
  s <- setNames(tab$sigma, tab$fis_code)
  expect_gt(s[["NOISY"]], s[["STEADY"]] + 0.5)
})

test_that("replay is point-in-time: same-date jumps are excluded from the hook state", {
  jc <- jump_config()
  j <- mk_j(list(A = c(1, 1, 1)), start = as.Date("2026-01-01"))
  d2 <- as.Date("2026-01-04")
  j <- rbind(j, data.frame(race_id = "rx", fis_code = "A", round = 1L, pts = 50, date = d2,
                          venue = "V", category = "World Cup", is_qual = FALSE, hill_type = "Large",
                          z = -10, stringsAsFactors = FALSE))
  seen <- list()
  run_jump_model(j, jc, hook = function(d, tab) seen[[as.character(d)]] <<- tab, hook_dates = d2)
  tab <- seen[["2026-01-04"]]
  # state before d2's jump: three good jumps, the -10 must not have leaked
  expect_gt(tab$mu[1] + tab$form[1], 0.5)
  expect_lt(tab$sigma[1], 1.05)
})

test_that("form decays with calendar days to the as-of date", {
  jc <- jump_config(list(form_halflife_days = 10))
  j <- mk_j(list(A = c(1, 1)))
  st <- run_jump_model(j, jc)
  t_now <- jump_state_table(st, jc, as_of = max(j$date))
  t_late <- jump_state_table(st, jc, as_of = max(j$date) + 10)
  expect_gt(t_now$form[1], t_late$form[1])
  expect_true(t_late$form[1] < 0.55 * t_now$form[1])   # ~one half-life
})

test_that("unknown athletes get the population prior", {
  tab <- jump_state_table(new_jump_state("7091"), jump_config())
  tab$mu[1] <- 0.5; tab$sigma[1] <- 1.4
  p <- jump_params(tab, c("7091", "9999"), "Large")
  expect_equal(p$mean[1], 0.5 + tab$hill_large[1], tolerance = 1e-12)
  expect_true(p$rated[1]); expect_false(p$rated[2])
  expect_equal(p$mean[2], 0); expect_equal(p$sigma[2], 1)
})

test_that("simulation: dominant athlete wins most, makes the final, pair matrix coherent", {
  set.seed(7)
  mean <- c(2.5, 0.3, 0.2, 0.1, 0, -0.1, -0.2, -0.3)
  sig <- rep(0.5, 8)
  pr <- jump_sim(mean, sig, n_rounds = 2, n_sims = 4000, seed = 11)
  expect_gt(pr$win[1], 0.5)
  expect_equal(sum(pr$win), 1, tolerance = 1e-9)
  expect_gt(pr$makes_final[1], 0.9)
  # monotone markets
  expect_true(all(pr$win <= pr$top3 & pr$top3 <= pr$top10))
  # pair matrix is a proper distribution (off-diagonal complements)
  expect_equal((pr$P + t(pr$P))[!diag(8)], rep(1, 8 * 7), tolerance = 1e-9)
  expect_equal(unname(pr$P[1, 1]), 0)
  # one-round simulation: no cut effect, still coherent
  pr1 <- jump_sim(mean, sig, n_rounds = 1, n_sims = 2000, seed = 11)
  expect_equal(sum(pr1$win), 1, tolerance = 1e-9)
  expect_gt(pr1$win[1], pr$win[1] - 0.15)
})

test_that("cut: a mid-level athlete can miss the final in a deep elite field", {
  set.seed(3)
  # 3 named athletes + 37 stronger ones: the z=0 athlete fights for top-30
  mean <- c(1.0, 0, -0.2, rep(0.5, 37))
  sig <- rep(0.6, length(mean))
  pr <- jump_sim(mean, sig, n_rounds = 2, n_sims = 3000, seed = 5)
  expect_gt(pr$makes_final[1], pr$makes_final[2])
  expect_lt(pr$makes_final[2], 0.95)   # a z=0 athlete is not a lock for top-30 here
})

test_that("race metrics: simulated truths beat simulated reversals", {
  rank <- c(1, 2, 3, 4)
  pr <- list(win = c(0.7, 0.2, 0.08, 0.02), top3 = c(0.95, 0.7, 0.3, 0.05), top10 = rep(1, 4),
             makes_final = rep(1, 4),
             P = outer(rank, rank, function(a, b) as.numeric(a < b)))
  m <- jump_race_metrics(pr, rank, made_final = rep(TRUE, 4))
  expect_lt(m["win_ll"], 0.4)
  expect_equal(unname(m["h2h_acc"]), 1)
  expect_lt(m["h2h_ll"], 2e-6)   # only the LL_FLOOR clamp keeps it from exactly 0
  m2 <- jump_race_metrics(pr, rev(rank), made_final = rep(TRUE, 4))
  expect_gt(m2["win_ll"], 2)
  expect_gt(m2["h2h_ll"], 1)
})

test_that("empty state table has zero form, never NA (pre-window hooks)", {
  jc <- jump_config()
  tab <- jump_state_table(new_jump_state("7091"), jc, as_of = as.Date("2020-01-05"))
  expect_equal(nrow(tab), 1)
  expect_equal(tab$mu[1], 0); expect_equal(tab$form[1], 0); expect_equal(tab$sigma[1], 1)
  p <- jump_params(tab, "7091", "Large")
  expect_false(any(is.na(p$mean)))   # a NA here would poison a whole simulated race
})

test_that("jump table honours an explicit start (multi-season backtests)", {
  jc <- jump_config()
  codes <- c("6288", "7091", "7450", "1111", "2222")
  mk_res <- function(id, base) data.frame(race_id = rep(id, 5), fis_code = codes,
                                          pts1 = base + c(0, 10, 20, 30, 40), pts2 = rep(NA_real_, 5),
                                          stringsAsFactors = FALSE)
  mk_race <- function(id, d) data.frame(race_id = id, gender = "M", cancelled = FALSE,
                                        has_results = TRUE, date = d, venue = "V", category = "World Cup",
                                        is_qual = FALSE, hill_type = "Large", stringsAsFactors = FALSE)
  races <- rbind(mk_race("r1", as.Date("2020-01-05")), mk_race("r2", as.Date("2026-03-01")))
  p <- list(races = races, results = rbind(mk_res("r1", 100), mk_res("r2", 120)),
            athletes = pool)
  late_only <- jump_rows_for(p, "M", jc, as_of = as.Date("2026-03-02"))
  expect_equal(unique(late_only$race_id), "r2")
  wide <- jump_rows_for(p, "M", jc, as_of = as.Date("2026-03-02"), start = as.Date("2017-07-01"))
  expect_equal(sort(unique(wide$race_id)), c("r1", "r2"))
})

test_that("adjustments parse, apply and reject unknown keys", {
  card <- list(id = "t", gender = "M",
               adjustments = list(list(athlete = "PREVC Domen", skill = 0.4, volatility = 1.25,
                                       hill = list(Large = 0.1), form = 0.2, note = "gear change")))
  ad <- parse_card_adjustments(card, mk_processed())
  expect_equal(nrow(ad), 4)
  expect_true(all(ad$fis_code == "7091"))
  # unknown key stops
  card2 <- list(id = "t", gender = "M",
                adjustments = list(list(athlete = "PREVC Domen", makes_final = 1.2)))
  expect_error(parse_card_adjustments(card2, mk_processed()), "unknown adjustment keys")
  # unknown hill class stops
  card3 <- list(id = "t", gender = "M",
                adjustments = list(list(athlete = "PREVC Domen", hill = list(Mega = 0.1))))
  expect_error(parse_card_adjustments(card3, mk_processed()), "unknown hill class")
  # unresolved athlete stops
  card4 <- list(id = "t", gender = "M", adjustments = list(list(athlete = "Nobody Here", skill = 1)))
  expect_error(parse_card_adjustments(card4, mk_processed()), "Unresolved athletes")

  tab <- data.frame(fis_code = "7091", mu = 0.5, form = 0.1, sigma = 1.0,
                    hill_normal = 0, hill_large = -0.2, hill_flying = 0,
                    n_mu = 10L, n_sigma = 10L, last_jump = as.Date("2026-11-22"))
  tab2 <- apply_jump_adjustments(tab, ad[ad$key != "elo", , drop = FALSE])
  expect_equal(tab2$mu[1], 0.9, tolerance = 1e-12)
  expect_equal(tab2$form[1], 0.3, tolerance = 1e-12)
  expect_equal(tab2$sigma[1], 1.25, tolerance = 1e-12)
  expect_equal(tab2$hill_large[1], -0.1, tolerance = 1e-12)
})

test_that("research trace is a pure read: identical state, one row per jump", {
  j <- mk_j(list(A = c(1.0, -2.0, 0.5, 3.0), B = c(0.2, 0.1)))
  jc <- jump_config()
  a <- run_jump_model(j, jc)
  b <- run_jump_model(j, jc, trace = TRUE)
  expect_identical(jump_state_table(a, jc), jump_state_table(b, jc))
  expect_null(attr(a, "trace"))
  tr <- attr(b, "trace")
  expect_equal(nrow(tr), nrow(j))
  expect_named(tr, c("race_id", "fis_code", "round", "date", "venue", "category", "is_qual",
                     "hill_type", "z", "loc", "scale", "n_jumps"))
  expect_true(all(is.finite(tr$loc)))
  expect_true(all(is.finite(tr$scale)))
  js <- j[order(j$date, j$race_id, j$round, method = "radix"), , drop = FALSE]
  expect_equal(tr$z, js$z)
  expect_equal(tr$race_id, as.character(js$race_id))
})

test_that("trace carries the one-step prediction made BEFORE the update", {
  jc <- jump_config()
  tr <- attr(run_jump_model(mk_j(list(A = c(2.0))), jc, trace = TRUE), "trace")
  expect_equal(tr$z[1], 2.0)
  expect_equal(tr$loc[1], 0)        # fresh athlete: mu = form = hill = 0
  expect_equal(tr$scale[1], 1)      # unit volatility before any residual
  # a second, better jump must be predicted above zero after the first one moved
  # mu and form up
  tr2 <- attr(run_jump_model(mk_j(list(A = c(2.0, 2.0))), jc, trace = TRUE), "trace")
  expect_gt(tr2$loc[2], 0)
})

test_that("jump_t_nll is the model's normalised t predictive density", {
  nu <- 4
  for (pars in list(c(0, 1), c(0.4, 1.7), c(-1.2, 0.6))) {
    area <- stats::integrate(function(x) exp(-jump_t_nll(x, pars[1], pars[2], nu)),
                             -Inf, Inf)$value
    expect_equal(area, 1, tolerance = 1e-6)
  }
  expect_gt(jump_t_nll(2, 0, 1, nu), jump_t_nll(2, 1.5, 1, nu))   # a closer prediction is cheaper
  expect_gt(jump_t_nll(2, 0, 1, nu), jump_t_nll(2, 0, 2, nu))     # wider is cheaper
  expect_equal(jump_t_nll(0.3, 0.3, 1.1, nu),
               -stats::dt(0 / sqrt((nu - 2) / nu), nu, log = TRUE) + log(sqrt((nu - 2) / nu)) + log(1.1),
               tolerance = 1e-12)
})


test_that("offset_mu_weight 0 keeps a weak-series jump out of the level", {
  j <- mk_j(list(A = c(0.5)))
  j$category <- "Continental Cup"
  jc <- jump_config(list(cat_offset = list("Continental Cup" = 1.6)), gender = "M")
  st1 <- run_jump_model(j, jc)
  jc0 <- jc; jc0$offset_mu_weight <- 0
  st0 <- run_jump_model(j, jc0)
  expect_lt(st1$mu[1], 0)                     # production: the offset reaches mu
  expect_equal(st0$mu[1], 0)                  # form-only: the level is untouched
  expect_lt(st0$form[1], 0)                   # the form step still sees the offset
  expect_equal(st0$form[1], st1$form[1])      # first jump: form is identical
  expect_equal(st0$n_mu[1], st1$n_mu[1])      # the prior count is unchanged
})

test_that("offset_mu_weight 0 still moves mu on a World Cup jump", {
  j <- mk_j(list(A = c(0.5)))
  jc <- jump_config(list(cat_offset = list("Continental Cup" = 1.6),
                         offset_mu_weight = 0), gender = "M")
  expect_gt(run_jump_model(j, jc)$mu[1], 0)
})

# mu forgetting (docs/_20261201_mu_forgetting_run.md): a lower bound on the
# mu gain. Default 0 = production, which must stay bit-identical.

test_that("mu_gain_floor defaults to 0 and leaves the replay bit-identical", {
  expect_equal(jump_config()$mu_gain_floor, 0)
  j <- mk_j(list(A = c(1.2, -0.7, 0.4, 2.1, 0.3, -1.4, 0.9, 0.2, 1.1, -0.5),
                 B = c(0.6, 0.1, -2.0)))
  jc <- jump_config()
  a <- jump_state_table(run_jump_model(j, jc), jc)
  b <- jump_state_table(run_jump_model(j, jump_config(list(mu_gain_floor = 0))), jc)
  expect_identical(a$mu, b$mu)
  expect_identical(a$form, b$form)
  expect_identical(a$n_mu, b$n_mu)
  # the helper returns the scaled STEP so the default path is literally step / den
  expect_identical(mu_step_scale(0.37, 12, 0), 0.37 / 12)
})

test_that("mu_gain_floor binds exactly when 1/(skill_n0 + n) falls below it", {
  # skill_n0 10, floor 0.04: the jump with n_mu = 15 (den 25) still uses the
  # production gain, the jump with n_mu = 16 (den 26) uses the floor.
  expect_identical(mu_step_scale(1, 25, 0.04), 1 / 25)
  expect_identical(mu_step_scale(1, 26, 0.04), 0.04)
  expect_identical(mu_step_scale(1, 200, 0.01), 0.01)
  expect_identical(mu_step_scale(1, 90, 0.01), 1 / 90)
  expect_identical(mu_step_scale(1, 40, 0.02), 1 / 40)
})

test_that("a floor changes the level only after it binds, and never its sign", {
  j20 <- mk_j(list(A = rep(0.5, 20)))
  jc <- jump_config()
  jf <- jump_config(list(mu_gain_floor = 0.04))
  mu0 <- jump_state_table(run_jump_model(j20, jc), jc)$mu[1]
  mu_f <- jump_state_table(run_jump_model(j20, jf), jf)$mu[1]
  expect_gt(mu_f, mu0)                              # recent jumps weigh more
  expect_gt(mu_f, 0)                                # not biased toward zero
  expect_equal(jump_state_table(run_jump_model(j20, jf), jf)$n_mu[1], 20L)
  # 15 jumps stay below 0.04 -> identical state (last den 24 -> 1/24 > 0.04)
  j15 <- mk_j(list(A = rep(0.5, 15)))
  expect_identical(jump_state_table(run_jump_model(j15, jf), jf)$mu,
                   jump_state_table(run_jump_model(j15, jc), jc)$mu)
  # a negative run never flips sign
  jn <- mk_j(list(A = rep(-0.5, 20)))
  expect_lt(jump_state_table(run_jump_model(jn, jf), jf)$mu[1], 0)
})

test_that("mu_gain_floor resolves per gender and rejects malformed values", {
  jm <- jump_config(list(mu_gain_floor = list(M = 0.02, W = 0)), gender = "M")
  jw <- jump_config(list(mu_gain_floor = list(M = 0.02, W = 0)), gender = "W")
  expect_equal(jm$mu_gain_floor, 0.02)
  expect_equal(jw$mu_gain_floor, 0)
  expect_equal(jump_config(list(mu_gain_floor = 0.01))$mu_gain_floor, 0.01)
  expect_error(jump_config(list(mu_gain_floor = -0.01)), "mu_gain_floor")
  expect_error(jump_config(list(mu_gain_floor = NA_real_)), "mu_gain_floor")
  expect_error(jump_config(list(mu_gain_floor = c(0.01, 0.02))), "mu_gain_floor")
  expect_error(mu_step_scale(1, 30, list(M = 0.01)), "one number")
})
