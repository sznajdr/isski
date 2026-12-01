# Intraday cutoff (jump.intraday_cutoff): eligibility rule and replay (offline, synthetic).

codes10 <- sprintf("%04d", 1:10)
mk_race_row <- function(id, d, time, is_qual, venue = "V", gender = "M", has_results = TRUE) {
  data.frame(race_id = id, date = as.Date(d), time = time, venue = venue, gender = gender,
             category = if (is_qual) "Qualification" else "World Cup", is_qual = is_qual,
             hill_type = "Large", cancelled = FALSE, has_results = has_results, season = 2026L,
             stringsAsFactors = FALSE)
}
mk_res_rows <- function(id, pts, status = "OK") {
  data.frame(race_id = id, fis_code = codes10, pts1 = pts, pts2 = NA_real_,
             rank = if (identical(status, "START")) NA_integer_ else rank(-pts, ties.method = "first"),
             status = status, stringsAsFactors = FALSE)
}
base_pts <- seq(130, 85, by = -5)

# history day 1 (race), day 2: Q1 08:30 (athlete 0010 jumps far ahead), race R 10:00,
# late Q2 17:00 (athlete 0009 ahead), untimed Q3 (athlete 0008 ahead)
mk_p <- function() {
  races <- rbind(mk_race_row("H", "2026-01-01", "10:00", FALSE),
                 mk_race_row("Q1", "2026-01-02", "08:30", TRUE),
                 mk_race_row("R", "2026-01-02", "10:00", FALSE),
                 mk_race_row("Q2", "2026-01-02", "17:00", TRUE),
                 mk_race_row("Q3", "2026-01-02", NA, TRUE))
  bump <- function(k) { v <- base_pts; v[k] <- 200; v }
  res <- rbind(mk_res_rows("H", base_pts), mk_res_rows("Q1", bump(10)), mk_res_rows("R", base_pts),
               mk_res_rows("Q2", bump(9)), mk_res_rows("Q3", bump(8)))
  list(races = races, results = res, athletes = data.frame(fis_code = codes10, name = codes10))
}
no_docs <- data.frame(race_id = character(), start_time = character())

test_that("hhmm parsing and start-time source order (HTML, then PDF, else none)", {
  expect_equal(hhmm_to_min(c("08:30", "8:31", "time not listed", NA, "", "25:00")),
               c(510, 511, NA, NA, NA, NA))
  races <- data.frame(race_id = c("a", "b", "c"), time = c("10:00", NA, NA))
  docs <- data.frame(race_id = c("a", "b"), start_time = c("11:00", "09:15"))
  s <- session_start_min(races, docs)
  expect_equal(s$start_min, c(600, 555, NA)); expect_equal(s$time_source, c("html", "pdf", "none"))
  s2 <- session_start_min(races, docs, use_pdf = FALSE)
  expect_equal(s2$time_source, c("html", "none", "none"))
})

test_that("plan: earlier qual included; later, untimed, incomplete, same-day race excluded", {
  p <- mk_p()
  p$races <- rbind(p$races, mk_race_row("Q4", "2026-01-02", "07:00", TRUE))
  p$results <- rbind(p$results, mk_res_rows("Q4", base_pts, status = "START"))
  jc <- jump_config(list(intraday_cutoff = TRUE))
  pl <- jump_intraday_plan(data.frame(race_id = "R", date = as.Date("2026-01-02")), p, jc, docs = no_docs)
  expect_equal(pl$include$R, "Q1")
  rs <- stats::setNames(pl$sessions$reason, pl$sessions$race_id)
  expect_equal(rs[["Q2"]], "not_before_target")
  expect_equal(rs[["Q3"]], "no_start_time")
  expect_equal(rs[["Q4"]], "incomplete")
  expect_false("H" %in% names(rs))             # other dates never candidates
  # a PDF time fills the untimed qual (06:00 -> before the race)
  pl2 <- jump_intraday_plan(data.frame(race_id = "R", date = as.Date("2026-01-02")), p, jc,
                            docs = data.frame(race_id = "Q3", start_time = "6:00"))
  expect_setequal(pl2$include$R, c("Q1", "Q3"))
  # unknown target start -> nothing counts
  p$races$time[p$races$race_id == "R"] <- NA
  pl3 <- jump_intraday_plan(data.frame(race_id = "R", date = as.Date("2026-01-02")), p, jc, docs = no_docs)
  expect_length(pl3$include$R, 0)
  # an earlier same-day race is not a qualification -> not a candidate by default
  p2 <- mk_p(); p2$races <- rbind(p2$races, mk_race_row("R2", "2026-01-02", "15:00", FALSE))
  p2$results <- rbind(p2$results, mk_res_rows("R2", base_pts))
  pl4 <- jump_intraday_plan(data.frame(race_id = "R2", date = as.Date("2026-01-02")), p2, jc, docs = no_docs)
  expect_false("R" %in% pl4$sessions$race_id)
  expect_equal(pl4$include$R2, "Q1")
})

test_that("intraday replay: target state contains exactly its included sessions", {
  p <- mk_p()
  jc <- jump_config(list(intraday_cutoff = TRUE))
  j <- jump_rows_for(p, "M", jc, as_of = as.Date("2026-01-03"), start = as.Date("2025-07-01"))
  pl <- jump_intraday_plan(data.frame(race_id = "R", date = as.Date("2026-01-02")), p, jc, docs = no_docs)
  seen <- NULL
  run_jump_model(j, jc, intraday = pl, hook = function(d, tab, rid) seen <<- tab)
  # reference: replay only H + Q1 date-only and read the final state
  ref <- jump_state_table(run_jump_model(j[j$race_id %in% c("H", "Q1"), ], jc), jc, as_of = as.Date("2026-01-02"))
  expect_equal(seen[order(seen$fis_code), "mu"], ref[order(ref$fis_code), "mu"])
  expect_equal(seen$n_mu[seen$fis_code == "0001"], 2)    # H + Q1, not R/Q2/Q3
  # date-only hook for comparison: Q1 absent
  d0 <- NULL
  run_jump_model(j, jc, hook = function(d, tab) d0 <<- tab, hook_dates = as.Date("2026-01-02"))
  expect_equal(d0$n_mu[d0$fis_code == "0001"], 1)
  expect_gt(seen$mu[seen$fis_code == "0010"], d0$mu[d0$fis_code == "0010"])
})

test_that("two targets on one day each get their own cutoff", {
  p <- mk_p()
  p$races <- rbind(p$races, mk_race_row("R2", "2026-01-02", "18:30", FALSE))
  p$results <- rbind(p$results, mk_res_rows("R2", base_pts))
  jc <- jump_config(list(intraday_cutoff = TRUE))
  tg <- data.frame(race_id = c("R", "R2"), date = as.Date("2026-01-02"))
  pl <- jump_intraday_plan(tg, p, jc, docs = no_docs)
  expect_equal(pl$include$R, "Q1"); expect_setequal(pl$include$R2, c("Q1", "Q2"))
  j <- jump_rows_for(p, "M", jc, as_of = as.Date("2026-01-03"), start = as.Date("2025-07-01"))
  seen <- list()
  run_jump_model(j, jc, intraday = pl, hook = function(d, tab, rid) seen[[rid]] <<- tab)
  expect_equal(seen$R$n_mu[seen$R$fis_code == "0001"], 2)
  expect_equal(seen$R2$n_mu[seen$R2$fis_code == "0001"], 3)
})

test_that("no included sessions -> intraday replay equals the date-only replay", {
  p <- mk_p()
  p$races <- p$races[p$races$race_id != "Q1", ]
  p$results <- p$results[p$results$race_id != "Q1", ]
  jc <- jump_config(list(intraday_cutoff = TRUE))
  j <- jump_rows_for(p, "M", jc, as_of = as.Date("2026-01-03"), start = as.Date("2025-07-01"))
  pl <- jump_intraday_plan(data.frame(race_id = "R", date = as.Date("2026-01-02")), p, jc, docs = no_docs)
  a <- NULL; b <- NULL
  st_a <- run_jump_model(j, jc, intraday = pl, hook = function(d, tab, rid) a <<- tab)
  st_b <- run_jump_model(j, jc, hook = function(d, tab) b <<- tab, hook_dates = as.Date("2026-01-02"))
  expect_identical(a, b)
  expect_identical(st_a, st_b)
})

test_that("flag off: blend_scores and predict state are the date-only ones", {
  p <- mk_p()
  sc <- data.frame(race_id = "R", date = as.Date("2026-01-02"), season = 2026L, gender = "M", venue = "V",
                   hill_type = "Large", fis_code = codes10, rank = 1:10, s_composite = seq(1600, 1510, by = -10),
                   stringsAsFactors = FALSE)
  off <- blend_scores(p, list(), sc, "M", "s_composite", 0.5, jcfg = jump_config())
  on <- blend_scores(p, list(), sc, "M", "s_composite", 0.5, jcfg = jump_config(list(intraday_cutoff = TRUE)))
  expect_false(isTRUE(all.equal(off$z_jump, on$z_jump)))
  expect_gt(on$z_jump[on$fis_code == "0010"], off$z_jump[off$fis_code == "0010"])
  card <- list(id = "c", gender = "M", date = as.Date("2026-01-02"), venue = "V", event = "WC", race_id = "R")
  cs0 <- jump_card_state(card, p, jump_config())
  expect_false(cs0$info$enabled)
  ref <- jump_state_table(run_jump_model(jump_rows_for(p, "M", jump_config(), as_of = card$date), jump_config()),
                          jump_config(), as_of = card$date)
  expect_identical(cs0$tab, ref)
  expect_identical(add_intraday_meta(list(a = 1), cs0$info), list(a = 1))
})

test_that("flag on: card state and meta list the same-day sessions", {
  p <- mk_p()
  jc <- jump_config(list(intraday_cutoff = TRUE, intraday_pdf_times = FALSE))
  card <- list(id = "c", gender = "M", date = as.Date("2026-01-02"), venue = "V", event = "WC", race_id = "R")
  cs <- jump_card_state(card, p, jc)
  expect_true(cs$info$applied)
  expect_equal(cs$info$target_start, "10:00")
  expect_equal(vapply(cs$info$included, `[[`, "", "race_id"), "Q1")
  expect_setequal(vapply(cs$info$excluded, `[[`, "", "race_id"), c("Q2", "Q3"))
  expect_equal(cs$tab$n_mu[cs$tab$fis_code == "0001"], 2)
  m <- add_intraday_meta(list(), cs$info)
  expect_true(m$jump_intraday$applied)
  # unresolvable card race -> date-only fallback, reason recorded
  card2 <- card; card2$race_id <- "NOPE"
  cs2 <- jump_card_state(card2, p, jc)
  expect_false(cs2$info$applied); expect_match(cs2$info$reason, "date-only")
})

test_that("experiment keys accept the intraday params", {
  ap <- exp_apply_point(list(jump.intraday_cutoff = TRUE, jump.intraday_pdf_times = FALSE), jump_config(), 0.5)
  expect_true(ap$jcfg$intraday_cutoff); expect_false(ap$jcfg$intraday_pdf_times)
  expect_true(exp_needs_replay(list(jump.intraday_cutoff = TRUE)))
  jw <- jump_config(list(intraday_cutoff = list(M = TRUE, W = FALSE)), gender = "W")
  expect_false(jw$intraday_cutoff)
})
