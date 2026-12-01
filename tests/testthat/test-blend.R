# Blend model tests (offline, synthetic data only).

test_that("blend_config defaults and overrides", {
  bc <- blend_config()
  expect_equal(bc$a$M, 0.5)
  expect_equal(bc$beta_h2h$W, 2)
  bc2 <- blend_config(list(a = list(M = 0.75)))
  expect_equal(bc2$a$M, 0.75)
  expect_equal(bc2$a$W, 0.5)          # untouched gender keeps the default
})

test_that("blend_field z-scores and blend weight", {
  bf <- blend_field(c(2200, 2100, 2000), c(1.0, 0.5, -0.5), 0.5)
  expect_equal(sum(bf$z_prod), 0, tolerance = 1e-12)
  expect_equal(sum(bf$z_jump), 0, tolerance = 1e-12)
  expect_equal(bf$s_blend, 0.5 * bf$z_prod + 0.5 * bf$z_jump)
  # higher weight a pulls the blend toward the production ordering
  bf0 <- blend_field(c(2200, 2100, 2000), c(1.0, 0.5, -0.5), 0)
  expect_equal(bf0$s_blend, bf0$z_jump)
  # a=1 ignores the jump signal entirely
  bf1 <- blend_field(c(2200, 2100, 2000), c(1.0, 0.5, -0.5), 1)
  expect_equal(bf1$s_blend, bf1$z_prod)
})

test_that("blend_field degenerate fields give zeros, never NA", {
  bf1 <- blend_field(1500, 0, 0.5)
  expect_equal(bf1$s_blend, 0)
  expect_false(any(is.na(bf1$s_blend)))
  bf2 <- blend_field(c(1500, 1500), c(0, 0), 0.5)   # zero variance
  expect_equal(bf2$s_blend, c(0, 0))
})

test_that("predict_blend_card glues values to the right athletes (alignment)", {
  # Ratings table deliberately in a different order than the card start list,
  # with composite and jump signal disagreeing — a positional mix-up would
  # attach one athlete's blend score to another's name.
  codes <- c("101", "102", "103", "104", "105")
  ord <- c(3, 5, 1, 4, 2)          # ratings-table order of the same codes
  rtab <- data.frame(
    fis_code = codes[ord], name = paste0("N_", codes[ord]),
    elo_overall = rep(1500, 5), elo_race = rep(1500, 5), elo_qual = rep(1500, 5),
    elo_large_hill = rep(1500, 5), elo_normal_hill = rep(1500, 5), elo_flying_hill = rep(1500, 5),
    composite_rating = c(2200, 2100, 2000, 1900, 1800),   # D > E > A > B > C
    form_rating = rep(0, 5), recent_form = rep(0, 5), qual_form = rep(0, 5),
    consistency = rep(0, 5), wc_win_rate = rep(0, 5), podium_rate = rep(0, 5),
    wc_podium_rate = rep(0, 5), stringsAsFactors = FALSE)
  model <- list(ratings = rtab, form_history = setNames(replicate(5, numeric(0)), codes[ord]),
                qual_form_history = setNames(replicate(5, numeric(0)), codes[ord]),
                venue_env = new.env(parent = emptyenv()), ids = codes[ord],
                as_of = as.Date("2026-11-20"))
  # jump history: A is the clear jump leader (C never jumps -> prior 0)
  mkj <- function(id, d, base) data.frame(race_id = id, fis_code = codes, pts1 = base + c(4, 2, 0, 1, 1) * 10,
                                          pts2 = rep(NA_real_, 5), stringsAsFactors = FALSE)
  jres <- rbind(mkj("j1", as.Date("2026-11-01"), 100), mkj("j2", as.Date("2026-11-02"), 100))
  res <- data.frame(race_id = rep("rt", 5), fis_code = codes,
                    pts1 = rep(NA_real_, 5), pts2 = rep(NA_real_, 5), stringsAsFactors = FALSE)
  races <- rbind(
    data.frame(race_id = "j1", gender = "M", cancelled = FALSE, has_results = TRUE,
               date = as.Date("2026-11-01"), venue = "V", category = "World Cup", is_qual = FALSE,
               hill_type = "Large", stringsAsFactors = FALSE),
    data.frame(race_id = "j2", gender = "M", cancelled = FALSE, has_results = TRUE,
               date = as.Date("2026-11-02"), venue = "V", category = "World Cup", is_qual = FALSE,
               hill_type = "Large", stringsAsFactors = FALSE))
  processed <- list(races = races, results = rbind(jres, res),
                    athletes = data.frame(fis_code = codes, name = paste0("N_", codes), gender = "M"))
  f <- tempfile(fileext = ".yml")
  yaml::write_yaml(list(date = "2026-11-03", venue = "V", gender = "M", event = "WC",
                        hill_type = "Large", id = "aligntest",
                        startlist = as.list(codes)), f)
  card <- read_card(f)
  cfg <- list(predict = utils::modifyList(
                list(coherent = list(score = "composite", n_sims = 2000),
                     blend = list(a = list(M = 0.5, W = 0.5),
                                  beta_win = list(M = 2, W = 3),
                                  beta_h2h = list(M = 1.5, W = 2))),
                list(rank_pivot = 15, recent_n = 5, form_scale = 6.67, venue_scale = 5,
                     venue_min_races = 2, clutch_scale = 250,
                     clutch_mult = list(championship = 1.5, wc = 1, other = 0.5),
                     weights_race = list(hill_elo = 0.3, elo_race = 0.2, recent_form = 5,
                                         wc_clutch = 0.87, venue_bonus = 1.5, consistency = 0.67),
                     weights_qual = list(elo_qual = 0.35, elo_overall = 0.5, recent_form = 3.5,
                                        qual_form = 1, venue_bonus = 1.5, consistency = 0.25))),
              jump = list(min_round_jumpers = 3), elo = list(initial_rating = 1500))
  out <- predict_blend_card(card, model, processed, cfg, tempfile(), NULL)
  rc <- out$race
  # recompute the blend from the same known inputs and compare orderings
  tab <- jump_state_table(run_jump_model(jump_rows_for(processed, "M", jump_config(cfg$jump),
                                                       as_of = card$date), jump_config(cfg$jump)),
                          jump_config(cfg$jump), as_of = card$date)
  par <- jump_params(tab, codes, "Large")
  prod <- rtab$composite_rating[match(codes, rtab$fis_code)]
  s <- blend_field(prod, par$mean, 0.5)$s_blend
  expect <- codes[order(-s)]
  expect_equal(rc$fis_code, expect)   # row order must follow each athlete's own score
  # and the top row must be the athlete whose own score is highest
  expect_equal(rc$Name[1], paste0("N_", expect[1]))
})

test_that("blend_scores merges jump state point-in-time and z's the field", {
  jc <- jump_config(list(min_round_jumpers = 3))
  # one race, 5 athletes; jumps a week earlier give athlete 1 the best mean
  codes <- c("A1", "B2", "C3", "D4", "E5")
  res <- do.call(rbind, lapply(seq_along(codes), function(i)
    data.frame(race_id = "rt", fis_code = codes[i], pts1 = 120 + (5 - i) * 10,
               pts2 = rep(NA_real_, 1), stringsAsFactors = FALSE)))
  jres <- do.call(rbind, lapply(seq_along(codes), function(i)
    data.frame(race_id = sprintf("j%d", i), fis_code = codes[i], pts1 = 130 + (5 - i) * 10,
               pts2 = rep(NA_real_, 1), stringsAsFactors = FALSE)))
  mk_race <- function(id, d) data.frame(race_id = id, gender = "M", cancelled = FALSE,
                                        has_results = TRUE, date = d, venue = "V",
                                        category = "World Cup", is_qual = FALSE,
                                        hill_type = "Large", stringsAsFactors = FALSE)
  processed <- list(races = rbind(mk_race("rt", as.Date("2026-03-01")),
                                  mk_race(paste0("j", 1:5), as.Date("2026-02-20"))),
                    results = rbind(res, jres),
                    athletes = data.frame(fis_code = codes, name = codes, gender = "M"))
  scores <- data.frame(gender = "M", race_id = "rt", fis_code = codes,
                       date = as.Date("2026-03-01"), season = 2026, hill_type = "Large",
                       s_composite = seq(2200, 2000, length.out = 5), stringsAsFactors = FALSE)
  m <- blend_scores(processed, list(backtest = list(fit_season = 2025), jump = list()),
                    scores, "M", "s_composite", a = 0.5, jcfg = jc)
  expect_equal(nrow(m), 5)
  expect_false(any(is.na(m$s_blend)))
  expect_equal(m$s_blend, 0.5 * m$z_prod + 0.5 * m$z_jump)
  # best jump history (A1) also has the best Elo -> top of the blend
  expect_equal(m$fis_code[which.max(m$s_blend)], "A1")
})
