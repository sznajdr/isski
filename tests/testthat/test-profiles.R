# PDF profile layer tests (offline, synthetic data only).

prof_test_sessions <- function(n = 12, y = 1, hill = rep("Large", n),
                               start = as.Date("2025-11-01"), gap = 10,
                               code = "1") {
  data.frame(fis_code = code,
             race_id = paste0("r", seq_len(n)),
             date = start + gap * (seq_len(n) - 1L),
             season = as.integer(format(start + gap * (seq_len(n) - 1L), "%Y")),
             hill_type = hill,
             n_rounds = 1L,
             ch_skill = y,
             stringsAsFactors = FALSE)
}

prof_test_comps <- function() {
  data.frame(
    race_id = c("A", "A", "A", "B", "C", "C"),
    round = c(1L, 2L, 1L, 1L, 1L, 1L),
    fis_code = c("1", "1", "2", "1", "1", "3"),
    date = as.Date(c("2026-01-01", "2026-01-01", "2026-01-01", "2026-02-01",
                     "2026-03-01", "2026-03-01")),
    season = 2026L, venue = "V", hill_type = "Large", hill_size = 134,
    is_qual = c(FALSE, FALSE, FALSE, FALSE, TRUE, TRUE),
    category = c("World Cup", "World Cup", "World Cup", "World Cup", "Qualification", "Qualification"),
    gender = "M", link_race_id = c(NA, NA, NA, NA, "A", "A"),
    v_total = c(1, 2, 0.5, -1, 0.3, 0.4),
    v_distance = c(0.8, 1.5, 0.3, -0.8, 0.2, 0.3),
    v_style = c(0.1, 0.2, 0.1, -0.1, 0.05, 0.05),
    v_style_od = c(0, 0, 0, 0, 0, 0),
    v_comp_removed = c(0.9, 1.7, 0.4, -0.9, 0.25, 0.35),
    comp_abs = c(0.2, 0.4, 0.1, 0.3, 0.5, 0.5),
    speed_z = c(0.5, 0.7, 0.2, -0.4, 0.1, 0.2),
    eff_z = c(0.4, 0.6, 0.1, -0.3, 0.05, 0.1),
    status = "OK", section = c("final", "final", "final", "final", "qualification", "qualification"),
    distance_m = c(120, 125, 115, 110, 118, 119),
    speed_kmh = c(92, 93, 91, 90, 91.5, 91.8),
    wind_ms = c(0.2, 0.4, 0.1, 0.3, 0.5, 0.5),
    gate = c(9, 9, 9, 9, 9, 9), style_points = c(54, 55, 53, 52, 54, 54),
    round_points = c(130, 135, 125, 120, 128, 129),
    round_coverage = 1,
    stringsAsFactors = FALSE)
}

test_that("profiles_config defaults and normalisation", {
  p <- profiles_config()
  expect_equal(p$window_seasons, 3)
  expect_equal(p$n0_class, 8)
  expect_equal(p$n0_form, 1)
  expect_equal(p$max_se, 0.25)
  p2 <- profiles_config(list(min_sessions = 5, era_bands = list(c(2020, 2024))))
  expect_equal(p2$min_sessions, 5)
  expect_equal(p2$era_bands[[1]], c(2020L, 2024L))
})

test_that("prof_geometry_source links web and repository sources from the sheet folder", {
  with_tmp_root({
    dir.create(file.path(Sys.getenv("ISSKI_ROOT"), "docs"))
    writeLines("note", file.path(Sys.getenv("ISSKI_ROOT"), "docs", "hill.md"))
    g <- function(src, url) data.frame(source = src, source_url = url, stringsAsFactors = FALSE)
    expect_equal(prof_geometry_source(g("note", "docs/hill.md")), "[note](../../../../docs/hill.md)")
    expect_equal(prof_geometry_source(g("web", "https://example.test/a")), "[web](https://example.test/a)")
    expect_equal(prof_geometry_source(g("plain", "HS143 after rebuild")), "plain")
    expect_equal(prof_geometry_source(g("gone", "docs/missing.md")), "gone")
    expect_equal(prof_geometry_source(g("none", NA)), "none")
    expect_equal(prof_geometry_source(g(NA, NA)), "source not recorded")
    # The sheet directory is outputs/predictions/<card>/profiles: four levels below the root.
    sheet <- file.path(Sys.getenv("ISSKI_ROOT"), "outputs", "predictions", "card", "profiles")
    dir.create(sheet, recursive = TRUE)
    expect_true(file.exists(file.path(sheet, "../../../../docs/hill.md")))
  })
})

test_that("geometry config rows have the header's field count", {
  lines <- readLines(file.path(root, "config", "hills_geometry.csv"), encoding = "UTF-8", warn = FALSE)
  lines <- lines[!startsWith(lines, "#") & nzchar(lines)]
  n <- lengths(lapply(lines, function(x) utils::read.csv(text = x, header = FALSE)))
  expect_true(all(n == n[1]), info = paste(which(n != n[1]), collapse = ", "))
})

test_that("prof_flag accepts logical and text", {
  expect_true(all(prof_flag(c(TRUE, "TRUE", "true", "yes", "1"))))
  expect_false(any(prof_flag(c(FALSE, "FALSE", "no", "0", NA))))
})

test_that("prof_shrunk_mean shrinks and reports an SE", {
  s <- prof_shrunk_mean(c(1, 1, 1, 1), n0 = 4)
  expect_equal(s$mean, 0.5)
  expect_equal(s$n, 4)
  s2 <- prof_shrunk_mean(numeric(0))
  expect_true(is.na(s2$mean))
})

test_that("prof_pct ranks within the available athletes", {
  expect_equal(prof_pct(c(1, 2, 3, NA)), c(100 / 3, 200 / 3, 100, NA))
})

test_that("prof_state: class shrinks, form and hill offsets are measured from the raw level", {
  pcfg <- profiles_config()
  s <- prof_test_sessions(n = 12, y = 1)
  st <- prof_state(s, pcfg, as_of = max(s$date) + 1)
  d <- st[st$channel == "skill", ]
  # 12 sessions of 1, prior 8 -> class = 12/20
  expect_equal(d$class, 12 / 20, tolerance = 1e-9)
  expect_equal(d$form, 0, tolerance = 1e-9)
  expect_equal(d$off_large, 0, tolerance = 1e-9)
  expect_equal(d$now_large, 0.6, tolerance = 1e-9)
  expect_equal(d$se_best, 0, tolerance = 1e-9)
  expect_true(d$sufficient)
})

test_that("prof_state: sufficiency needs sessions, seasons and a small SE", {
  pcfg <- profiles_config()
  s9 <- prof_test_sessions(n = 9, y = 1)
  expect_false(prof_state(s9, pcfg, as_of = max(s9$date) + 1)$sufficient[1])
  s1 <- prof_test_sessions(n = 12, y = 1, start = as.Date("2026-01-01"), gap = 5)
  expect_false(prof_state(s1, pcfg, as_of = max(s1$date) + 1)$sufficient[1])  # one season only
})

test_that("prof_state: an improving athlete has positive form, a decliner negative", {
  pcfg <- profiles_config()
  up <- prof_test_sessions(n = 12, y = c(rep(0, 6), rep(1, 6)))
  st <- prof_state(up, pcfg, as_of = max(up$date) + 1)
  expect_gt(st$form[st$channel == "skill"], 0)
  dn <- prof_test_sessions(n = 12, y = c(rep(1, 6), rep(0, 6)))
  st2 <- prof_state(dn, pcfg, as_of = max(dn$date) + 1)
  expect_lt(st2$form[st2$channel == "skill"], 0)
})

test_that("prof_state: hill offset is positive on the athlete's better hill class", {
  pcfg <- profiles_config()
  y <- c(rep(1, 6), rep(0, 6))
  hill <- c(rep("Large", 6), rep("Normal", 6))
  s <- prof_test_sessions(n = 12, y = y, hill = hill)
  st <- prof_state(s, pcfg, as_of = max(s$date) + 1)
  expect_gt(st$off_large[st$channel == "skill"], 0)
  expect_lt(st$off_normal[st$channel == "skill"], 0)
})

test_that("prof_state: SE falls as the record grows", {
  pcfg <- profiles_config()
  a <- prof_test_sessions(n = 12, y = rep(c(-1, 1), 6))
  b <- prof_test_sessions(n = 60, y = rep(c(-1, 1), 30))
  sa <- prof_state(a, pcfg, as_of = max(a$date) + 1)
  sb <- prof_state(b, pcfg, as_of = max(b$date) + 1)
  expect_gt(sa$se_best[sa$channel == "skill"], sb$se_best[sb$channel == "skill"])
})

test_that("prof_sessions: one observation per session, paired round-2 delta, flags", {
  pcfg <- profiles_config()
  comps <- prof_test_comps()
  ses <- prof_sessions(comps, "M", as_of = as.Date("2026-02-15"), pcfg)
  s <- ses$sessions
  a1 <- s[s$race_id == "A" & s$fis_code == "1", ]
  expect_equal(a1$n_rounds, 2L)
  expect_equal(a1$ch_skill, 1.5)
  expect_equal(a1$r2_delta, 1)
  expect_false(a1$missed_final)
  a2 <- s[s$race_id == "A" & s$fis_code == "2", ]
  expect_equal(a2$n_rounds, 1L)
  expect_true(a2$missed_final)
  expect_false(any(s$race_id == "C"))       # later than as_of
  # session exposure: A has round exposures mean(0.2, 0.1) and 0.4 -> 0.275
  expect_equal(a1$q_s, mean(c(mean(c(0.2, 0.1)), 0.4)), tolerance = 1e-9)
})

test_that("prof_sessions: missed qualification uses the linked competition", {
  pcfg <- profiles_config()
  comps <- prof_test_comps()
  s <- prof_sessions(comps, "M", as_of = as.Date("2026-03-15"), pcfg)$sessions
  q1 <- s[s$race_id == "C" & s$fis_code == "1", ]
  q3 <- s[s$race_id == "C" & s$fis_code == "3", ]
  expect_false(q1$missed_qual)              # 1 appears in competition A
  expect_true(q3$missed_qual)               # 3 does not
})

test_that("prof_derived: rates and paired delta", {
  pcfg <- profiles_config()
  comps <- prof_test_comps()
  ses <- prof_sessions(comps, "M", as_of = as.Date("2026-03-15"), pcfg)
  dv <- prof_derived(ses$sessions, ses$jumps, pcfg)
  d1 <- dv[dv$fis_code == "1", ]
  expect_equal(d1$n_r2, 1L)
  expect_equal(d1$r2_delta, 1 / (1 + pcfg$n0_r2))
  expect_equal(d1$n_missed_final, 2L)       # A and B are races
  expect_equal(d1$missed_qual, 0)           # C: not missed
  expect_equal(d1$dsq_count, 0L)
})

test_that("prof_agg_split withholds thin cells", {
  d <- data.frame(fis_code = rep("1", 4), cell = rep("x", 4), ch_skill = c(1, 1, 1, 1))
  expect_null(prof_agg_split(d, "s", "ch_skill", "cell", 5, "session"))
  d6 <- data.frame(fis_code = rep("1", 6), cell = rep("x", 6), ch_skill = c(1, 1, 1, 1, 1, 1))
  a <- prof_agg_split(d6, "s", "ch_skill", "cell", 5, "session")
  expect_equal(a$n, 6L)
  expect_equal(a$mean_ch_skill, 1)
})

test_that("prof_splits: session and jump levels share columns", {
  pcfg <- profiles_config(list(min_split_n = 2))
  comps <- prof_test_comps()
  ses <- prof_sessions(comps, "M", as_of = as.Date("2026-03-15"), pcfg)
  sp <- prof_splits(ses$sessions, ses$jumps, pcfg)
  expect_true(all(c("fis_code", "level", "split", "cell", "n", "mean_ch_skill", "se") %in% names(sp)))
  expect_true(all(c("session", "jump") %in% sp$level))
  expect_true("round" %in% sp$split)
})

test_that("prof_hills: observed distributions and the round-2 ratio", {
  pcfg <- profiles_config()
  rows <- do.call(rbind, lapply(1:6, function(i) {
    d <- expand.grid(fis_code = sprintf("a%d", 1:6), round = 1:2, stringsAsFactors = FALSE)
    d$race_id <- sprintf("r%d", i)
    d$date <- as.Date("2026-01-01") + i
    d$season <- 2026L; d$venue <- "V"; d$hill_type <- "Large"; d$hill_size <- 134
    d$is_qual <- FALSE; d$category <- "World Cup"; d$gender <- "M"
    d$round_points <- 130 + as.integer(sub("a", "", d$fis_code)) + d$round
    d$distance_m <- d$round_points - 10
    d$speed_kmh <- 92 + as.integer(sub("a", "", d$fis_code)) / 10
    d$wind_ms <- 0.5; d$gate <- 9; d$style_points <- 54; d$comp_abs <- 0.2
    d$status <- "OK"; d$round_coverage <- 1
    d
  }))
  h <- prof_hills(rows, pcfg)
  expect_equal(h$races, 6)
  expect_equal(h$jumps, 72)
  expect_true(is.finite(h$r2_ratio))
  expect_equal(h$dist_median, 125)
})
