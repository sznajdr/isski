# PDF knowledge layer: athlete channel ratings and hill profiles.
#
# Descriptive layer built from the frozen Official-Results extraction. It never
# feeds pricing: a card's prices are computed by R/predict.R before this code
# runs, and the per-card sheet is written afterwards. See docs/PROFILES.md.
#
# Units. Point-based channels use the jump model's own convention: the round
# median and stats::mad() (R's default 1.4826 constant), so a channel value and
# the model's z are on the same scale and a sheet gap of +0.10 is +0.10 in the
# card's `skill`/`form` adjustment units. Speed and speed-efficiency are
# within-group SD units and are labelled as such.
#
# One observation per athlete per SESSION (race_id): an athlete's rounds in a
# session are averaged, which removes within-session correlation by
# construction. Jump-level values are kept for volatility and the round-2 delta.
#
# WC-only corpus (measured 2026-12-01: 696 races carry Official-Results links,
# all series = WC). The sheet says so on every card.

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------

profiles_config <- function(cfg = NULL) {
  d <- list(
    window_seasons = 3,
    n0_class = 8,
    n0_form = 1,
    n0_hill = 6,
    form_halflife_days = 60,
    nu = 4,
    min_sessions = 10,
    min_seasons = 2,
    max_se = 0.25,
    min_round_rows = 5,
    min_round_sd = 0.5,
    min_round_coverage = 0.60,
    min_speed_rows = 5,
    min_speed_sd = 0.01,
    min_split_n = 5,
    n0_r2 = 4,
    era_bands = list(c(2019L, 2022L), c(2023L, 2024L), c(2025L, 2027L)),
    month_bands = list(c(11L, 12L), c(1L, 2L), c(3L, 4L)),
    sheet_in_predict = TRUE
  )
  if (is.null(cfg)) return(d)
  out <- utils::modifyList(d, cfg)
  # band lists are replaced wholesale, never merged element-wise
  if (!is.null(cfg$era_bands)) out$era_bands <- cfg$era_bands
  if (!is.null(cfg$month_bands)) out$month_bands <- cfg$month_bands
  # yaml reads [[2019, 2022], ...] as a list; normalise to a list of integer vectors
  out$era_bands <- lapply(out$era_bands, function(b) as.integer(unlist(b)))
  out$month_bands <- lapply(out$month_bands, function(b) as.integer(unlist(b)))
  out
}

PROF_CHANNELS <- c("skill", "length", "style", "style_od", "speed", "eff", "comp_removed")

# Channel -> component column in the components table.
prof_channel_col <- function(channel) {
  switch(channel,
    skill = "v_total",
    length = "v_distance",
    style = "v_style",
    style_od = "v_style_od",
    speed = "speed_z",
    eff = "eff_z",
    comp_removed = "v_comp_removed",
    stop("unknown channel: ", channel, call. = FALSE))
}

prof_channel_label <- function(channel) {
  c(skill = "Skill (total z)", length = "Length", style = "Style (judges)",
    style_od = "Style over distance", speed = "Speed", eff = "Distance per km/h",
    comp_removed = "Compensation-removed skill")[channel]
}

# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

# Coerce the extraction's mixed TRUE/FALSE/"Yes"/"No" columns to logical.
prof_flag <- function(x) {
  if (is.logical(x)) return(!is.na(x) & x)
  tolower(as.character(x)) %in% c("true", "yes", "1", "t")
}

prof_md5 <- function(files) {
  files <- files[file.exists(files)]
  if (!length(files)) return(character())
  unname(tools::md5sum(files))
}

prof_window_start <- function(as_of, pcfg) {
  jump_window_start(as.Date(as_of), list(lookback_seasons = pcfg$window_seasons))
}

prof_era_band <- function(season, pcfg) {
  for (i in seq_along(pcfg$era_bands)) {
    b <- pcfg$era_bands[[i]]
    if (season >= b[1] && season <= b[2]) return(sprintf("%d-%d", b[1], b[2]))
  }
  "other"
}

prof_month_band <- function(month, pcfg) {
  for (i in seq_along(pcfg$month_bands)) {
    b <- pcfg$month_bands[[i]]
    if (month %in% b) return(sprintf("%02d-%02d", b[1], b[2]))
  }
  "other"
}

prof_hill_size_band <- function(hs) {
  ifelse(is.na(hs), "unknown",
    ifelse(hs < 100, "<100", ifelse(hs < 130, "100-129",
      ifelse(hs < 150, "130-149", "150+"))))
}

prof_shrunk_mean <- function(y, w = NULL, n0 = 0) {
  y <- as.numeric(y[!is.na(y)])
  if (!length(y)) return(list(mean = NA_real_, se = NA_real_, n = 0L, n_eff = 0))
  if (is.null(w)) w <- rep(1, length(y))
  w <- as.numeric(w[!is.na(y)])
  sw <- sum(w)
  m <- sum(w * y) / (sw + n0)
  se <- if (length(y) > 1 && sw > 0) {
    sqrt(sum(w^2 * (y - m)^2)) / sw * sqrt(length(y) / (length(y) - 1))
  } else NA_real_
  list(mean = m, se = se, n = length(y), n_eff = sw)
}

prof_pct <- function(x) {
  ok <- !is.na(x)
  out <- rep(NA_real_, length(x))
  if (sum(ok) > 0) out[ok] <- 100 * rank(x[ok]) / sum(ok)
  out
}

# ---------------------------------------------------------------------------
# Hill geometry (sourced scaffold; empty fields are unknown, never zero)
# ---------------------------------------------------------------------------

prof_geometry <- function(file = path_in("config", "hills_geometry.csv")) {
  if (!file.exists(file)) return(NULL)
  g <- utils::read.csv(file, comment.char = "#", stringsAsFactors = FALSE,
                       fileEncoding = "UTF-8", na.strings = c("", "NA"))
  if (!nrow(g) || !"venue" %in% names(g)) return(NULL)
  num <- c("hs", "k", "inrun_length_m", "inrun_incline_deg", "table_length_m",
           "table_angle_deg", "table_height_m", "landing_slope_deg", "hn_ratio",
           "nominal_speed_kmh", "rebuild_year")
  for (cc in intersect(num, names(g))) g[[cc]] <- suppressWarnings(as.numeric(g[[cc]]))
  g$venue_key <- venue_key(g$venue)
  g$hill_type <- as.character(g$hill_type)
  g <- g[!is.na(g$venue_key), , drop = FALSE]
  g[!duplicated(paste(g$venue_key, g$hill_type)), , drop = FALSE]
}

prof_geometry_for <- function(geo, venue, hill_type) {
  if (is.null(geo) || !nrow(geo)) return(NULL)
  i <- which(geo$venue_key == venue_key(venue) & geo$hill_type == hill_type)
  if (!length(i)) return(NULL)
  geo[i[1], , drop = FALSE]
}

prof_geometry_gaps <- function(comps, geo) {
  want <- unique(comps[, c("venue", "hill_type")])
  want$venue_key <- venue_key(want$venue)
  have <- if (is.null(geo)) character() else paste(geo$venue_key, geo$hill_type)
  want$covered <- paste(want$venue_key, want$hill_type) %in% have
  list(covered = sum(want$covered), total = nrow(want),
       missing = want[!want$covered, c("venue", "hill_type"), drop = FALSE])
}

# ---------------------------------------------------------------------------
# Component table: validated PDF jumps with the model's own normalization
# ---------------------------------------------------------------------------

prof_components_path <- function() path_in("data", "processed", "jump_components.rds")

# Build (or load) the component table. Returns list(comps, audit).
# Every exclusion is counted; nothing is silently dropped. Conflicting
# duplicates stop the build (repo rule: no silent guessing).
prof_components <- function(cfg, rebuild = FALSE, save = TRUE) {
  pcfg <- profiles_config(cfg$profiles)
  out <- prof_components_path()
  if (!rebuild && file.exists(out)) {
    obj <- readRDS(out)
    if (is.list(obj) && !is.null(obj$comps)) return(obj)
  }
  audit <- list(exclusions = list(), inputs = character(), n_rounds_dropped = 0L)
  jfile <- path_in("outputs", "pdf_full", "jumps_validated.csv")
  if (!file.exists(jfile)) stop("missing ", jfile, "; run scripts/or_pdf_full.R first", call. = FALSE)
  raw <- read.csv(jfile, fileEncoding = "UTF-8", stringsAsFactors = FALSE, check.names = FALSE)
  n_raw <- nrow(raw)
  audit$n_raw <- n_raw
  audit$inputs["jumps_validated.csv"] <- unname(tools::md5sum(jfile))

  # -- filters, each counted -------------------------------------------------
  keep <- raw$validation_class == "validated"
  audit$exclusions$validation_class <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  keep <- raw$identity_status %in% c("resolved_bib", "resolved_name") & !prof_flag(raw$duplicate_identity)
  audit$exclusions$identity <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  keep <- prof_flag(raw$arithmetic_ok) & prof_flag(raw$html_ok)
  audit$exclusions$arithmetic_html <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  keep <- !is.na(raw$status) & raw$status == "OK"
  audit$exclusions$status <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  keep <- as.integer(raw$round) %in% c(1L, 2L) & !is.na(raw$fis_code) & nzchar(as.character(raw$fis_code))
  audit$exclusions$round_or_id <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  for (cc in c("round_points", "distance_points", "style_points", "gate_points", "wind_points")) {
    raw[[cc]] <- suppressWarnings(as.numeric(raw[[cc]]))
  }
  keep <- !is.na(raw$round_points)
  audit$exclusions$missing_points <- sum(!keep); raw <- raw[keep, , drop = FALSE]
  raw$race_id <- as.character(raw$race_id)
  raw$fis_code <- as.character(raw$fis_code)
  raw$round <- as.integer(raw$round)

  # -- conflicting duplicates stop; identical duplicates collapse ------------
  key <- paste(raw$race_id, raw$round, raw$fis_code)
  if (anyDuplicated(key)) {
    cmp <- c("round_points", "distance_points", "style_points", "gate_points", "wind_points")
    bad <- vapply(split(as.data.frame(raw[, cmp]), key), function(z) nrow(unique(z)) > 1, TRUE)
    if (any(bad)) stop("conflicting duplicate jump rows: ", paste(utils::head(names(bad)[bad], 5), collapse = ", "),
                       call. = FALSE)
    audit$duplicates_collapsed <- sum(duplicated(key))
    raw <- raw[!duplicated(key), , drop = FALSE]
  }
  audit$n_after_filters <- nrow(raw)

  # -- race metadata (WC only: the extraction is WC-only, filter for safety) --
  r <- readRDS(path_in("data", "processed", "races.rds"))
  r$race_id <- as.character(r$race_id)
  ri <- match(raw$race_id, r$race_id)
  keep <- !is.na(ri) & r$series[ri] == "WC" & r$has_results[ri] & !r$cancelled[ri]
  audit$exclusions$race_meta <- sum(!keep); raw <- raw[keep, , drop = FALSE]; ri <- ri[keep]
  audit$inputs["races.rds"] <- unname(tools::md5sum(path_in("data", "processed", "races.rds")))
  for (cc in c("date", "venue", "gender", "hill_type", "hill_size", "is_qual", "category", "event_id")) {
    raw[[cc]] <- r[[cc]][ri]
  }
  raw$date <- as.Date(raw$date)
  raw$season <- season_of(raw$date)
  raw$hill_size <- suppressWarnings(as.numeric(raw$hill_size))
  raw$is_qual <- prof_flag(raw$is_qual)

  # qual -> competition link: exact via event_id + gender (measured 288/291).
  # A qual row carries the competition it fed; competition rows carry NA.
  cm <- r[!r$is_qual & r$has_results & !r$cancelled, c("race_id", "event_id", "gender", "date")]
  cm <- cm[order(cm$date), , drop = FALSE]
  ck <- paste(cm$event_id, cm$gender)
  raw$link_race_id <- ifelse(raw$is_qual,
                             cm$race_id[match(paste(raw$event_id, raw$gender), ck)], NA_character_)
  audit$qual_unlinked <- sum(raw$is_qual & is.na(raw$link_race_id))

  # -- round sizes vs HTML, coverage gate ------------------------------------
  res <- readRDS(path_in("data", "processed", "results.rds"))
  res$race_id <- as.character(res$race_id)
  n1 <- tapply(!is.na(res$pts1), res$race_id, sum)
  n2 <- tapply(!is.na(res$pts2), res$race_id, sum)
  raw$round_n_html <- ifelse(raw$round == 1L, unname(n1[raw$race_id]), unname(n2[raw$race_id]))
  raw$round_n_html[is.na(raw$round_n_html)] <- 0L
  audit$inputs["results.rds"] <- unname(tools::md5sum(path_in("data", "processed", "results.rds")))

  key <- paste(raw$race_id, raw$round)
  raw$round_n_pdf <- as.integer(ave(seq_len(nrow(raw)), key, FUN = length))
  raw$round_sd <- ave(raw$round_points, key, FUN = function(v) stats::sd(v))
  raw$round_coverage <- pmin(1, ifelse(raw$round_n_html > 0,
                                       raw$round_n_pdf / raw$round_n_html, NA_real_))
  ok_round <- raw$round_n_pdf >= (pcfg$min_round_rows %||% 5) &
    !is.na(raw$round_sd) & raw$round_sd > (pcfg$min_round_sd %||% 0.5) &
    !is.na(raw$round_coverage) & raw$round_coverage >= (pcfg$min_round_coverage %||% 0.6)
  audit$n_rounds_dropped <- length(unique(key[!ok_round]))
  audit$exclusions$round_gate <- sum(!ok_round)
  raw <- raw[ok_round, , drop = FALSE]
  if (!nrow(raw)) stop("no rounds pass the coverage gate", call. = FALSE)
  key <- paste(raw$race_id, raw$round)

  # -- normalization: median / stats::mad (1.4826), the model's convention ---
  raw$round_med <- ave(raw$round_points, key, FUN = stats::median)
  raw$round_mad <- ave(raw$round_points, key, FUN = function(v) stats::mad(v) + 1e-6)
  comp_cols <- c(distance = "distance_points", style = "style_points",
                 gate = "gate_points", wind = "wind_points")
  for (nm in names(comp_cols)) {
    cc <- comp_cols[[nm]]
    m <- ave(raw[[cc]], key, FUN = function(v) mean(v, na.rm = TRUE))
    raw[[paste0("v_", nm)]] <- (raw[[cc]] - m) / raw$round_mad
  }
  raw$v_total <- (raw$round_points - raw$round_med) / raw$round_mad
  raw$comp_abs <- (abs(raw$gate_points) + abs(raw$wind_points)) / raw$round_mad
  cr <- raw$round_points - raw$gate_points - raw$wind_points
  mcr <- ave(cr, key, FUN = function(v) mean(v, na.rm = TRUE))
  raw$v_comp_removed <- (cr - mcr) / raw$round_mad

  # style orthogonal to distance within the round
  raw$sxx <- ave(raw$v_distance^2, key, FUN = sum)
  raw$sxy <- ave(raw$v_distance * raw$v_style, key, FUN = sum)
  slope <- ifelse(raw$sxx > 0, raw$sxy / raw$sxx, 0)
  raw$v_style_od <- raw$v_style - slope * raw$v_distance

  # speed z within race x round x gate
  gkey <- paste(raw$race_id, raw$round, raw$gate)
  ok_sp <- !is.na(raw$speed_kmh)
  raw$sp_mean <- ave(ifelse(ok_sp, raw$speed_kmh, NA_real_), gkey, FUN = function(v) mean(v, na.rm = TRUE))
  raw$sp_sd <- ave(ifelse(ok_sp, raw$speed_kmh, NA_real_), gkey, FUN = function(v) stats::sd(v, na.rm = TRUE))
  raw$sp_n <- ave(as.integer(ok_sp), gkey, FUN = sum)
  min_sp <- pcfg$min_speed_rows %||% 5; min_spsd <- pcfg$min_speed_sd %||% 0.01
  raw$speed_z <- ifelse(ok_sp & raw$sp_n >= min_sp & !is.na(raw$sp_sd) & raw$sp_sd > min_spsd,
                        (raw$speed_kmh - raw$sp_mean) / raw$sp_sd, NA_real_)

  # distance leftover of speed within the round (eff_z)
  ok_ef <- !is.na(raw$distance_m) & !is.na(raw$speed_kmh)
  x <- ifelse(ok_ef, raw$speed_kmh, NA_real_)
  y <- ifelse(ok_ef, raw$distance_m, NA_real_)
  mx <- ave(x, key, FUN = function(v) mean(v, na.rm = TRUE))
  my <- ave(y, key, FUN = function(v) mean(v, na.rm = TRUE))
  nok <- ave(as.integer(ok_ef), key, FUN = sum)
  sxx <- ave(ifelse(ok_ef, (raw$speed_kmh - mx)^2, 0), key, FUN = sum)
  sxy <- ave(ifelse(ok_ef, (raw$speed_kmh - mx) * (raw$distance_m - my), 0), key, FUN = sum)
  sl <- ifelse(sxx > 0, sxy / sxx, NA_real_)
  it <- my - sl * mx
  resid <- raw$distance_m - (it + sl * raw$speed_kmh)
  rss <- ave(ifelse(ok_ef, resid^2, 0), key, FUN = sum)
  rsd <- sqrt(rss / pmax(nok - 2, 1))
  raw$eff_z <- ifelse(ok_ef & nok >= min_sp & sxx > 0 & !is.na(rsd) & rsd > 0.01, resid / rsd, NA_real_)

  # -- judges: five marks per jump; dispersion only (identity is incomplete) --
  raw$judge_sd <- NA_real_; raw$judge_range <- NA_real_; raw$n_marks <- 0L
  jfile2 <- path_in("outputs", "pdf_full", "judges_validated.csv")
  if (file.exists(jfile2)) {
    ju <- read.csv(jfile2, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
    ju$race_id <- as.character(ju$race_id); ju$round <- as.integer(ju$round)
    ju$bib <- as.character(ju$bib); raw$bib_chr <- as.character(raw$bib)
    bk <- paste(raw$race_id, raw$round, raw$bib_chr)
    jk <- paste(ju$race_id, ju$round, ju$bib)
    ju$fis_code <- raw$fis_code[match(jk, bk)]
    ju <- ju[!is.na(ju$fis_code) & !is.na(ju$raw_mark), , drop = FALSE]
    jkey <- paste(ju$race_id, ju$round, ju$fis_code)
    jsd <- tapply(ju$raw_mark, jkey, stats::sd)
    jrg <- tapply(ju$raw_mark, jkey, function(v) diff(range(v)))
    jn <- tapply(ju$raw_mark, jkey, length)
    k2 <- paste(raw$race_id, raw$round, raw$fis_code)
    raw$judge_sd <- unname(jsd[k2]); raw$judge_range <- unname(jrg[k2]); raw$n_marks <- unname(jn[k2])
    raw$n_marks[is.na(raw$n_marks)] <- 0L
    audit$inputs["judges_validated.csv"] <- unname(tools::md5sum(jfile2))
  }

  # -- final table -----------------------------------------------------------
  keep_cols <- c("race_id", "round", "fis_code", "bib", "section", "status", "date", "season",
                 "venue", "gender", "series", "category", "is_qual", "hill_type", "hill_size", "event_id",
                 "link_race_id",
                 "distance_m", "distance_points", "style_points", "gate", "gate_points", "wind_ms",
                 "wind_points", "round_points", "rank", "round_rank", "speed_kmh",
                 "judge_sd", "judge_range", "n_marks",
                 "v_distance", "v_style", "v_gate", "v_wind", "v_total", "v_style_od",
                 "v_comp_removed", "comp_abs", "speed_z", "eff_z",
                 "round_n_pdf", "round_n_html", "round_coverage", "round_sd", "round_mad", "document_id")
  keep_cols <- intersect(keep_cols, names(raw))
  comps <- raw[, keep_cols, drop = FALSE]
  comps <- comps[order(comps$date, comps$race_id, comps$round, comps$fis_code), , drop = FALSE]
  rownames(comps) <- NULL

  audit$n_final <- nrow(comps)
  audit$n_races <- length(unique(comps$race_id))
  audit$n_athletes <- length(unique(comps$fis_code))
  audit$built_at <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  audit$coverage <- as.data.frame(table(season = comps$season, gender = comps$gender,
                                        section = comps$section), stringsAsFactors = FALSE)
  obj <- list(comps = comps, audit = audit)
  if (save) {
    ensure_dir(dirname(out))
    atomic_save_rds(obj, out)
    prof_write_provenance(obj)
  }
  obj
}

prof_write_provenance <- function(obj) {
  dir <- path_in("data", "processed", "profiles")
  ensure_dir(dir)
  a <- obj$audit
  ex <- data.frame(kind = "exclusion", item = names(a$exclusions),
                   value = unname(unlist(a$exclusions)), stringsAsFactors = FALSE)
  inp <- data.frame(kind = "input", item = names(a$inputs), value = unname(a$inputs),
                    stringsAsFactors = FALSE)
  cnt <- data.frame(kind = "count", item = c("rows_raw", "rows_after_filters", "rows_final",
                                             "races", "athletes", "rounds_dropped"),
                    value = c(a$n_raw %||% NA, a$n_after_filters %||% NA, a$n_final,
                              a$n_races, a$n_athletes, a$n_rounds_dropped), stringsAsFactors = FALSE)
  cov <- a$coverage
  cov$kind <- "coverage"; cov$item <- paste(cov$season, cov$gender, cov$section, sep = "|")
  cov$value <- cov$Freq
  cov <- cov[, c("kind", "item", "value")]
  prov <- rbind(ex, inp, cnt, cov)
  utils::write.csv(prov, file.path(dir, "provenance.csv"), row.names = FALSE)
  invisible(prov)
}

prof_load_components <- function(cfg, rebuild = FALSE) {
  prof_components(cfg, rebuild = rebuild, save = TRUE)$comps
}

# ---------------------------------------------------------------------------
# Sessions: one observation per athlete per race_id
# ---------------------------------------------------------------------------

# Strictly-earlier dates only, the model's own 3-season window. An athlete's
# rounds in a session are averaged (one observation per session); jump-level
# rows are returned separately for volatility, round splits and DSQ counts.
prof_sessions <- function(comps, gender, as_of, pcfg) {
  start <- prof_window_start(as_of, pcfg)
  d <- comps[comps$gender == gender & comps$date >= start & comps$date < as.Date(as_of), , drop = FALSE]
  if (!nrow(d)) return(NULL)

  # session/round exposure: how much of the round's points were compensation
  rkey <- paste(d$race_id, d$round)
  d$round_exposure <- ave(d$comp_abs, rkey, FUN = function(v) mean(v, na.rm = TRUE))

  # competition round-1 entrants, for missed qualification
  comp_rows <- !comps$is_qual & comps$round == 1L
  comp_set <- unique(paste(comps$race_id[comp_rows], comps$fis_code[comp_rows], sep = "|"))
  d$in_comp <- paste(d$link_race_id, d$fis_code, sep = "|") %in% comp_set

  key <- paste(d$fis_code, d$race_id, sep = "|")
  ord <- !duplicated(key)
  cols <- c("v_total", "v_distance", "v_style", "v_style_od", "v_comp_removed",
            "speed_z", "eff_z", "comp_abs", "round_exposure")
  mat <- as.matrix(d[, cols, drop = FALSE])
  sums <- rowsum(mat, key, reorder = FALSE, na.rm = TRUE)
  cnts <- rowsum(matrix(as.numeric(!is.na(mat)), nrow = nrow(mat), dimnames = list(NULL, cols)),
                 key, reorder = FALSE, na.rm = FALSE)
  means <- sums / cnts
  means[!is.finite(means)] <- NA_real_

  base <- d[ord, c("fis_code", "race_id", "date", "season", "venue", "hill_type", "hill_size",
                   "is_qual", "category", "gender", "link_race_id"), drop = FALSE]
  base$n_rounds <- as.integer(tapply(d$round, key, length)[key[ord]])
  base$max_round <- as.integer(tapply(d$round, key, max)[key[ord]])
  base$in_comp <- as.logical(tapply(d$in_comp, key, function(v) all(v, na.rm = TRUE))[key[ord]])
  base$q_s <- means[, "round_exposure"]

  ch_map <- c(skill = "v_total", length = "v_distance", style = "v_style",
              style_od = "v_style_od", speed = "speed_z", eff = "eff_z",
              comp_removed = "v_comp_removed")
  for (ch in names(ch_map)) base[[paste0("ch_", ch)]] <- means[, ch_map[[ch]]]

  # second-round delta: paired round 1 -> round 2 within the same session
  base$r2_delta <- NA_real_; base$r2_v1 <- NA_real_
  r1 <- d[d$round == 1L, c("fis_code", "race_id", "v_total")]
  r2 <- d[d$round == 2L, c("fis_code", "race_id", "v_total")]
  if (nrow(r2)) {
    k2 <- paste(r2$fis_code, r2$race_id, sep = "|")
    r2$v1 <- r1$v_total[match(k2, paste(r1$fis_code, r1$race_id, sep = "|"))]
    i <- match(k2, key[ord])
    ok <- !is.na(i) & !is.na(r2$v1)
    base$r2_delta[i[ok]] <- r2$v_total[ok] - r2$v1[ok]
    base$r2_v1[i[ok]] <- r2$v1[ok]
  }

  base$missed_final <- !base$is_qual & base$max_round == 1L
  base$missed_qual <- ifelse(base$is_qual & is.na(base$link_race_id), NA,
                             base$is_qual & !base$in_comp)
  attr(base, "window_start") <- start
  list(sessions = base, jumps = d, window_start = start)
}

# ---------------------------------------------------------------------------
# Channel state: class (slow), form (fast), hill-class offsets, SE, sufficiency
# ---------------------------------------------------------------------------

prof_ols <- function(x, y) {
  ok <- !is.na(x) & !is.na(y)
  x <- x[ok]; y <- y[ok]; n <- length(x)
  if (n < 3) return(list(slope = NA_real_, se = NA_real_, t = NA_real_, n = n))
  mx <- mean(x); my <- mean(y)
  sxx <- sum((x - mx)^2); sxy <- sum((x - mx) * (y - my))
  if (!is.finite(sxx) || sxx <= 0) return(list(slope = NA_real_, se = NA_real_, t = NA_real_, n = n))
  b <- sxy / sxx; a <- my - b * mx
  rss <- sum((y - (a + b * x))^2)
  se <- sqrt(rss / (n - 2) / sxx)
  list(slope = b, se = se, t = if (is.finite(se) && se > 0) b / se else NA_real_, n = n)
}

prof_state <- function(sessions, pcfg, as_of) {
  codes <- sort(unique(sessions$fis_code))
  idx <- split(seq_len(nrow(sessions)), sessions$fis_code)
  out <- list()
  for (ch in PROF_CHANNELS) {
    col <- paste0("ch_", ch)
    y_all <- sessions[[col]]
    scale <- stats::mad(y_all, na.rm = TRUE)
    if (!is.finite(scale) || scale <= 0) scale <- stats::sd(y_all, na.rm = TRUE)
    if (!is.finite(scale) || scale <= 0) scale <- 1
    rows <- lapply(idx, function(ii) {
      dd <- sessions[ii, , drop = FALSE]
      yy <- dd[[col]]
      ok <- !is.na(yy)
      if (!any(ok)) return(NULL)
      yy <- yy[ok]; dd <- dd[ok, , drop = FALSE]
      G <- length(yy)
      # robust location: center the t-weights on the athlete's own median, so a
      # consistently strong athlete is not systematically pulled down (measured
      # 2026-12-01: uncentered weights cost ~0.2 z on the top athletes).
      m0 <- stats::median(yy)
      w <- t_weight((yy - m0) / scale, pcfg$nu)
      w <- w / t_weight(0, pcfg$nu)          # centre weight 1: the prior is in n0_class
      sw <- sum(w)
      raw <- sum(w * yy) / sw                # unshrunk robust long-run level
      cls <- raw * sw / (sw + pcfg$n0_class) # shrunk level; form/hill are measured from `raw`
      se_cls <- if (G > 1 && sw > 0) sqrt(sum(w^2 * (yy - raw)^2)) / sw * sqrt(G / (G - 1)) else NA_real_
      age <- as.numeric(as.Date(as_of) - as.Date(dd$date))
      kap <- 0.5^(pmax(age, 0) / pcfg$form_halflife_days)
      # the fast form uses the same robust weights as the class: one crash must
      # not dominate the recent read (measured: Kraft's 80 m jump drove a naive
      # recency mean to -0.69 while the model's robust step stayed at -0.15)
      kw <- kap * w
      skw <- sum(kw)
      frm <- sum(kw * (yy - raw)) / (skw + pcfg$n0_form)
      se_frm <- if (G > 1 && skw > 0) sqrt(sum(kw^2 * (yy - raw)^2)) / (skw + pcfg$n0_form) * sqrt(G / (G - 1)) else NA_real_
      hc <- tolower(as.character(dd$hill_type))
      off <- setNames(rep(0, 3), c("normal", "large", "flying"))
      se_off <- setNames(rep(0, 3), c("normal", "large", "flying"))
      for (k in names(off)) {
        kk <- which(hc == k)
        if (length(kk)) {
          yk <- yy[kk]; wk <- w[kk]; Gk <- length(kk); skk <- sum(wk)
          off[k] <- sum(wk * (yk - raw)) / (skk + pcfg$n0_hill)
          se_off[k] <- if (Gk > 1 && skk > 0)
            sqrt(sum(wk^2 * (yk - raw)^2)) / (skk + pcfg$n0_hill) * sqrt(Gk / (Gk - 1)) else NA_real_
        }
      }
      now <- cls + frm + off
      se_now <- sqrt(se_cls^2 + se_frm^2 + se_off^2)
      # Sufficiency is about the LEVEL estimate (the athlete mean). The fast form
      # term is reported with its own SE but does not hide the class rating.
      sufficient <- G >= pcfg$min_sessions &&
        length(unique(dd$season)) >= pcfg$min_seasons &&
        is.finite(se_cls) && se_cls <= pcfg$max_se
      data.frame(
        fis_code = dd$fis_code[1], channel = ch,
        class = cls, form = frm,
        now_normal = now[["normal"]], now_large = now[["large"]], now_flying = now[["flying"]],
        off_normal = off[["normal"]], off_large = off[["large"]], off_flying = off[["flying"]],
        se_class = se_cls, se_form = se_frm,
        se_off_normal = se_off[["normal"]], se_off_large = se_off[["large"]], se_off_flying = se_off[["flying"]],
        se_now_normal = sqrt(se_cls^2 + se_frm^2 + se_off[["normal"]]^2),
        se_now_large = sqrt(se_cls^2 + se_frm^2 + se_off[["large"]]^2),
        se_now_flying = sqrt(se_cls^2 + se_frm^2 + se_off[["flying"]]^2),
        se_best = se_cls,
        n_sessions = G, n_jumps = sum(dd$n_rounds), n_seasons = length(unique(dd$season)),
        first_date = min(dd$date), last_date = max(dd$date),
        sufficient = sufficient, scale = scale, stringsAsFactors = FALSE)
    })
    rows <- rows[!vapply(rows, is.null, TRUE)]
    if (length(rows)) out[[ch]] <- do.call(rbind, rows)
  }
  if (!length(out)) return(NULL)
  st <- do.call(rbind, out)
  for (k in c("normal", "large", "flying")) st[[paste0("pct_", k)]] <- NA_real_
  for (ch in PROF_CHANNELS) {
    for (k in c("normal", "large", "flying")) {
      i <- st$channel == ch & st$sufficient
      if (any(i)) st[[paste0("pct_", k)]][i] <- prof_pct(st[[paste0("now_", k)]][i])
    }
  }
  st[order(st$fis_code, st$channel), , drop = FALSE]
}

# ---------------------------------------------------------------------------
# Derived metrics
# ---------------------------------------------------------------------------

prof_derived <- function(sessions, jumps, pcfg) {
  sp <- split(sessions, sessions$fis_code)
  jp <- split(jumps, jumps$fis_code)
  rows <- lapply(names(sp), function(code) {
    d <- sp[[code]]; jj <- jp[[code]]
    n_r2 <- sum(!is.na(d$r2_delta))
    m_r2 <- if (n_r2) sum(d$r2_delta, na.rm = TRUE) / (n_r2 + pcfg$n0_r2) else NA_real_
    se_r2 <- if (n_r2 > 1) stats::sd(d$r2_delta, na.rm = TRUE) / sqrt(n_r2) else NA_real_
    v <- if (!is.null(jj) && nrow(jj)) pmin(pmax(jj$v_total, -3), 3) else numeric(0)
    vol <- if (length(v) > 1) stats::sd(v, na.rm = TRUE) else NA_real_
    vol_se <- if (length(v) > 1) vol / sqrt(nrow(d)) else NA_real_
    mq <- d$is_qual & !is.na(d$link_race_id)
    n_mq <- sum(mq)
    p_mq <- if (n_mq) mean(d$missed_qual[mq], na.rm = TRUE) else NA_real_
    mf <- !d$is_qual
    n_mf <- sum(mf)
    p_mf <- if (n_mf) mean(d$missed_final[mf], na.rm = TRUE) else NA_real_
    dsq <- if (!is.null(jj)) sum(jj$status %in% c("DSQ", "DNS"), na.rm = TRUE) else 0L
    cr <- prof_ols(d$q_s, d$ch_skill)
    data.frame(
      fis_code = code,
      r2_delta = m_r2, se_r2 = se_r2, n_r2 = n_r2,
      volatility = vol, se_volatility = vol_se, n_volatility = length(v),
      missed_qual = p_mq, se_missed_qual = if (n_mq > 0 && !is.na(p_mq)) sqrt(p_mq * (1 - p_mq) / n_mq) else NA_real_,
      n_missed_qual = n_mq,
      missed_final = p_mf, se_missed_final = if (n_mf > 0 && !is.na(p_mf)) sqrt(p_mf * (1 - p_mf) / n_mf) else NA_real_,
      n_missed_final = n_mf,
      dsq_count = dsq,
      condition_slope = cr$slope, se_condition = cr$se, t_condition = cr$t, n_condition = cr$n,
      sufficient_r2 = n_r2 >= 5,
      sufficient_volatility = n_mf >= 5,
      sufficient_missed_qual = n_mq >= 5,
      sufficient_missed_final = n_mf >= 5,
      sufficient_condition = cr$n >= 20 && is.finite(cr$t) && abs(cr$t) >= 2,
      stringsAsFactors = FALSE)
  })
  rows <- rows[!vapply(rows, is.null, TRUE)]
  do.call(rbind, rows)
}

# ---------------------------------------------------------------------------
# Condition splits (descriptive cells, withheld below min_split_n)
# ---------------------------------------------------------------------------

prof_agg_split <- function(d, split_name, cols, cell_col = "cell", min_n = 5, level = "session") {
  d <- d[!is.na(d[[cell_col]]), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  key <- paste(d$fis_code, d[[cell_col]], sep = "\r")
  g <- split(seq_len(nrow(d)), key)
  rows <- lapply(g, function(ii) {
    if (length(ii) < min_n) return(NULL)
    dd <- d[ii, , drop = FALSE]
    rec <- data.frame(fis_code = dd$fis_code[1], level = level, split = split_name,
                      cell = as.character(dd[[cell_col]][1]), n = length(ii),
                      stringsAsFactors = FALSE)
    for (cc in cols) rec[[paste0("mean_", cc)]] <- mean(dd[[cc]], na.rm = TRUE)
    v <- dd[[cols[1]]]
    rec$se <- if (sum(!is.na(v)) > 1) stats::sd(v, na.rm = TRUE) / sqrt(sum(!is.na(v))) else NA_real_
    rec
  })
  rows <- rows[!vapply(rows, is.null, TRUE)]
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

prof_splits <- function(sessions, jumps, pcfg) {
  s <- sessions
  s$month <- as.integer(format(as.Date(s$date), "%m"))
  s$era <- vapply(s$season, prof_era_band, "", pcfg = pcfg)
  s$month_band <- vapply(s$month, prof_month_band, "", pcfg = pcfg)
  s$hill_class <- tolower(as.character(s$hill_type))
  s$size_band <- prof_hill_size_band(s$hill_size)
  s$qual <- ifelse(s$is_qual, "qualification", "race")
  q <- s$q_s
  br <- unique(stats::quantile(q, probs = seq(0, 1, 0.25), na.rm = TRUE))
  s$comp_band <- if (length(br) >= 2)
    as.character(cut(q, breaks = br, include.lowest = TRUE, labels = paste0("Q", seq_len(length(br) - 1))))
  else "Q1"
  s$category[is.na(s$category)] <- "unknown"

  cols <- c("ch_skill", "ch_length", "ch_style", "ch_style_od", "ch_speed", "ch_eff", "ch_comp_removed")
  specs <- list(venue = "venue", hill_class = "hill_class", hill_size = "size_band",
                qualification = "qual", era = "era", month = "month_band",
                compensation = "comp_band", category = "category")
  out <- lapply(names(specs), function(sp) {
    s$cell <- s[[specs[[sp]]]]
    prof_agg_split(s, sp, cols, "cell", pcfg$min_split_n, "session")
  })
  j <- jumps
  j$cell <- as.character(j$round)
  jcols <- c("ch_skill", "ch_length", "ch_style", "ch_style_od", "ch_comp_removed", "ch_speed", "ch_eff")
  names(j)[match(c("v_total", "v_distance", "v_style", "v_style_od", "v_comp_removed", "speed_z", "eff_z"),
                 names(j))] <- jcols
  out[[length(out) + 1]] <- prof_agg_split(j, "round", jcols, "cell", pcfg$min_split_n, "jump")
  out <- out[!vapply(out, is.null, TRUE)]
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}

# ---------------------------------------------------------------------------
# Hill profiles: what the hill actually produces
# ---------------------------------------------------------------------------

prof_hills <- function(comps, pcfg) {
  d <- comps
  d$era <- vapply(d$season, prof_era_band, "", pcfg = pcfg)
  d$hill_class <- tolower(as.character(d$hill_type))
  q <- function(v, p) suppressWarnings(as.numeric(stats::quantile(v, p, na.rm = TRUE)))
  key <- paste(d$venue, d$hill_type, d$era, d$gender, sep = "|")
  g <- split(d, key)
  rows <- lapply(g, function(x) {
    rr <- split(x, x$race_id)
    r2r <- vapply(rr, function(z) {
      a <- z$round_points[z$round == 1L]; b <- z$round_points[z$round == 2L]
      if (length(a) >= 5 && length(b) >= 5) stats::mad(b) / stats::mad(a) else NA_real_
    }, 0)
    at <- function(k) vapply(rr, function(z) {
      a <- sort(z$round_points[z$round == 1L], decreasing = TRUE)
      if (length(a) >= k) a[k] else NA_real_
    }, 0)
    dmax <- if (any(!is.na(x$distance_m))) max(x$distance_m, na.rm = TRUE) else NA_real_
    data.frame(
      venue = x$venue[1], hill_type = x$hill_type[1], hill_class = x$hill_class[1],
      era = x$era[1], gender = x$gender[1],
      races = length(rr), jumps = nrow(x), athletes = length(unique(x$fis_code)),
      dist_p10 = q(x$distance_m, 0.1), dist_median = q(x$distance_m, 0.5),
      dist_p90 = q(x$distance_m, 0.9), dist_max = dmax,
      speed_p10 = q(x$speed_kmh, 0.1), speed_median = q(x$speed_kmh, 0.5), speed_p90 = q(x$speed_kmh, 0.9),
      wind_share_1 = mean(abs(x$wind_ms) > 1, na.rm = TRUE),
      wind_share_2 = mean(abs(x$wind_ms) > 2, na.rm = TRUE),
      comp_mean = mean(x$comp_abs, na.rm = TRUE),
      comp_share = mean(x$comp_abs > 1, na.rm = TRUE),
      style_mean = mean(x$style_points, na.rm = TRUE),
      field_median = stats::median(as.numeric(table(x$race_id))),
      r2_ratio = stats::median(r2r, na.rm = TRUE),
      pts_rank1 = stats::median(at(1), na.rm = TRUE),
      pts_rank10 = stats::median(at(10), na.rm = TRUE),
      pts_rank30 = stats::median(at(30), na.rm = TRUE),
      dsq = sum(x$status != "OK", na.rm = TRUE),
      coverage = mean(x$round_coverage, na.rm = TRUE),
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# ---------------------------------------------------------------------------
# Reliability audit: split-half and season-to-season stability
# ---------------------------------------------------------------------------

prof_reliability <- function(sessions, pcfg) {
  out <- list()
  for (ch in PROF_CHANNELS) {
    col <- paste0("ch_", ch)
    s <- sessions[!is.na(sessions[[col]]), , drop = FALSE]
    if (!nrow(s)) next
    idx <- split(seq_len(nrow(s)), s$fis_code)
    ha <- hb <- numeric(0)
    for (ii in idx) {
      d <- s[ii, , drop = FALSE]
      d <- d[order(d$date), , drop = FALSE]
      if (nrow(d) < 10) next
      par <- rep(1:2, length.out = nrow(d))
      a <- d[[col]][par == 1]; b <- d[[col]][par == 2]
      if (length(a) >= 3 && length(b) >= 3) { ha <- c(ha, mean(a)); hb <- c(hb, mean(b)) }
    }
    r <- if (length(ha) >= 5) stats::cor(ha, hb) else NA_real_
    out[[length(out) + 1]] <- data.frame(channel = ch, test = "split_half", n = length(ha),
      r = r, r_sb = if (!is.na(r)) 2 * r / (1 + r) else NA_real_,
      note = "odd/even date order", stringsAsFactors = FALSE)
    k <- paste(s$fis_code, s$season, sep = "|")
    m <- tapply(s[[col]], k, function(v) if (sum(!is.na(v)) >= 5) mean(v, na.rm = TRUE) else NA_real_)
    df <- data.frame(fis_code = sub("\\|.*$", "", names(m)),
                     season = as.integer(sub("^.*\\|", "", names(m))),
                     mean = as.numeric(m), stringsAsFactors = FALSE)
    df <- df[!is.na(df$mean), , drop = FALSE]
    ss <- sort(unique(df$season))
    for (se in ss[-1]) {
      a <- df[df$season == se - 1L, , drop = FALSE]; b <- df[df$season == se, , drop = FALSE]
      i <- match(b$fis_code, a$fis_code); ok <- !is.na(i)
      rr <- if (sum(ok) >= 5) stats::cor(a$mean[i[ok]], b$mean[ok]) else NA_real_
      out[[length(out) + 1]] <- data.frame(channel = ch, test = sprintf("season_%d_%d", se - 1L, se),
        n = sum(ok), r = rr, r_sb = NA_real_, note = "athlete season means, >=5 sessions each",
        stringsAsFactors = FALSE)
    }
  }
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}

# ---------------------------------------------------------------------------
# Build the profile database and the season report
# ---------------------------------------------------------------------------

prof_wide <- function(st, dv, ath) {
  codes <- sort(unique(st$fis_code))
  base <- data.frame(fis_code = codes, stringsAsFactors = FALSE)
  base$name <- ath$name[match(codes, ath$fis_code)]
  base$gender <- ath$gender[match(codes, ath$fis_code)]
  for (ch in PROF_CHANNELS) {
    d <- st[st$channel == ch, , drop = FALSE]
    i <- match(codes, d$fis_code)
    base[[paste0(ch, "_now_large")]] <- d$now_large[i]
    base[[paste0(ch, "_se")]] <- d$se_best[i]
    base[[paste0(ch, "_n")]] <- d$n_sessions[i]
    base[[paste0(ch, "_pct")]] <- d$pct_large[i]
    base[[paste0(ch, "_ok")]] <- d$sufficient[i]
  }
  m <- match(codes, dv$fis_code)
  for (cc in c("r2_delta", "se_r2", "n_r2", "volatility", "se_volatility",
               "missed_qual", "se_missed_qual", "n_missed_qual",
               "missed_final", "se_missed_final", "n_missed_final", "dsq_count",
               "condition_slope", "t_condition", "n_condition")) {
    base[[cc]] <- dv[[cc]][m]
  }
  base
}

prof_fmt <- function(x, d = 2) {
  if (is.null(x)) return(character(0))
  ifelse(is.na(x), "-", formatC(as.numeric(x), format = "f", digits = d))
}

prof_report <- function(st, dv, hills, rel, per, as_of, pcfg, audit, geometry = NULL) {
  ath <- readRDS(path_in("data", "processed", "athletes.rds"))
  st$name <- ath$name[match(st$fis_code, ath$fis_code)]
  L <- c("# PDF profile layer", "",
    sprintf("Built for as-of **%s** from the frozen Official-Results extraction. Corpus: World Cup only (%d races with validated PDF rows). Descriptive layer; it does not feed pricing.",
            as.character(as_of), audit$n_races),
    sprintf("Window: %d seasons from %s. One observation per athlete per session. Sufficiency: n>=%d sessions, >=%d seasons, SE<=%.2f z.",
            pcfg$window_seasons, as.character(as.Date(min(vapply(per, function(x) as.numeric(x$window_start), 0)))),
            pcfg$min_sessions, pcfg$min_seasons, pcfg$max_se), "",
    "## Coverage", "")
  for (g in names(per)) {
    x <- per[[g]]
    L <- c(L, sprintf("- %s: %d sessions, %d athletes, window from %s.",
                      g, x$n_sessions, length(unique(x$sessions$fis_code)), as.character(x$window_start)))
  }
  L <- c(L, "", "## Sufficient ratings by channel", "")
  tab <- do.call(rbind, lapply(names(per), function(g) {
    x <- per[[g]]$state
    do.call(rbind, lapply(PROF_CHANNELS, function(ch) {
      d <- x[x$channel == ch, , drop = FALSE]
      data.frame(gender = g, channel = prof_channel_label(ch), athletes = nrow(d),
                 sufficient = sum(d$sufficient, na.rm = TRUE),
                 median_n = stats::median(d$n_sessions, na.rm = TRUE), stringsAsFactors = FALSE)
    }))
  }))
  L <- c(L, md_table(tab), "")
  for (g in names(per)) {
    for (ch in PROF_CHANNELS) {
      d <- st[st$gender == g & st$channel == ch & st$sufficient, , drop = FALSE]
      if (!nrow(d)) next
      d <- d[order(-d$now_large), , drop = FALSE]
      d <- utils::head(d, 10)
      t <- data.frame(Athlete = d$name, now = prof_fmt(d$now_large), se = prof_fmt(d$se_best),
                      `n` = d$n_sessions, seasons = d$n_seasons, pct = prof_fmt(d$pct_large, 0),
                      check.names = FALSE)
      L <- c(L, sprintf("### %s - %s (top 10, large hill)", g, prof_channel_label(ch)), "", md_table(t), "")
    }
  }
  L <- c(L, "## Reliability", "",
    "Split-half correlates odd/even session halves (reproducibility of the estimate, not predictive value); season rows correlate season means. r_sb is Spearman-Brown corrected.", "")
  if (!is.null(rel)) {
    r <- rel[rel$test == "split_half", , drop = FALSE]
    t <- data.frame(gender = r$gender, channel = prof_channel_label(r$channel), n = r$n,
                    r = prof_fmt(r$r, 2), r_sb = prof_fmt(r$r_sb, 2), check.names = FALSE)
    L <- c(L, md_table(t), "")
    s <- rel[rel$test != "split_half", , drop = FALSE]
    s <- s[!is.na(s$r), , drop = FALSE]
    if (nrow(s)) {
      s <- s[order(s$channel, s$test), , drop = FALSE]
      t2 <- data.frame(gender = s$gender, channel = prof_channel_label(s$channel), pair = s$test,
                       n = s$n, r = prof_fmt(s$r, 2), check.names = FALSE)
      L <- c(L, md_table(t2), "")
    }
  }
  L <- c(L, "## Hill geometry coverage", "")
  if (!is.null(geometry)) {
    L <- c(L, sprintf("%d of %d venue x hill combinations in the components carry sourced geometry (config/hills_geometry.csv). Empty fields are unknown, never zero.",
                      geometry$covered, geometry$total), "")
    if (nrow(geometry$missing))
      L <- c(L, "Missing:", "", paste0("- ", geometry$missing$venue, " (", geometry$missing$hill_type, ")"), "")
  } else L <- c(L, "No geometry file.", "")
  L <- c(L, "## Hills observed in the window", "")
  h <- hills[hills$era == hills$era[nrow(hills)], , drop = FALSE]
  h <- h[order(-h$races), , drop = FALSE]
  h <- utils::head(h, 15)
  if (nrow(h)) {
    t <- data.frame(Venue = h$venue, Hill = h$hill_type, G = h$gender, races = h$races,
                    `median m` = prof_fmt(h$dist_median, 1), `p90 m` = prof_fmt(h$dist_p90, 1),
                    `km/h` = prof_fmt(h$speed_median, 1), `wind >1` = prof_fmt(100 * h$wind_share_1, 0),
                    comp = prof_fmt(h$comp_mean, 2), check.names = FALSE)
    L <- c(L, md_table(t), "")
  }
  L <- c(L, "## Notes", "",
    "- Point channels use the jump model's median/MAD convention, so a value is comparable with the model's within-round z.",
    "- The corpus is World Cup only; championship and Continental Cup jumps are not in the components.",
    "- A rating is printed only when the sufficiency rule passes; otherwise the sheet says insufficient.",
    "- The gap on a card is indicative: the profile is WC-only and shrunk differently from the model's state.",
    "- Assumed labels: month bands are a surface/conditions proxy; judge identity is not used (43% missing).")
  writeLines(enc2utf8(L), path_in("outputs", "profiles", "report.md"), useBytes = TRUE)
  invisible(L)
}

profiles_build <- function(cfg = load_config(), as_of = NULL, genders = c("M", "W"), rebuild = TRUE) {
  pcfg <- profiles_config(cfg$profiles)
  obj <- prof_components(cfg, rebuild = rebuild)
  comps <- obj$comps
  audit <- obj$audit
  geo <- prof_geometry()
  gap <- prof_geometry_gaps(comps, geo)
  log_msg(sprintf("profiles: geometry covers %d/%d venue x hill rows%s", gap$covered, gap$total,
                  if (nrow(gap$missing)) paste0("; missing: ",
                    paste(gap$missing$venue, gap$missing$hill_type, sep = "/", collapse = ", ")) else ""))
  if (is.null(as_of)) as_of <- max(comps$date) + 1
  as_of <- as.Date(as_of)
  per <- list()
  for (g in genders) {
    ses <- prof_sessions(comps, g, as_of, pcfg)
    if (is.null(ses)) { log_msg("profiles: no sessions for ", g, .level = "WARN"); next }
    st <- prof_state(ses$sessions, pcfg, as_of)
    dv <- prof_derived(ses$sessions, ses$jumps, pcfg)
    sp <- prof_splits(ses$sessions, ses$jumps, pcfg)
    st$gender <- g; dv$gender <- g
    if (!is.null(sp)) sp$gender <- g
    per[[g]] <- list(state = st, derived = dv, splits = sp, sessions = ses$sessions,
                     window_start = ses$window_start, n_sessions = nrow(ses$sessions))
    log_msg(sprintf("profiles %s: %d sessions, %d athletes, %d/%d sufficient channel rows",
                    g, nrow(ses$sessions), length(unique(ses$sessions$fis_code)),
                    sum(st$sufficient), nrow(st)))
  }
  if (!length(per)) stop("profiles: no sessions in the window", call. = FALSE)
  st <- do.call(rbind, lapply(per, `[[`, "state"))
  dv <- do.call(rbind, lapply(per, `[[`, "derived"))
  sp <- do.call(rbind, lapply(per, function(x) x$splits))
  hills <- prof_hills(comps, pcfg)
  rel <- do.call(rbind, lapply(names(per), function(g) {
    x <- prof_reliability(per[[g]]$sessions, pcfg)
    if (!is.null(x)) { x$gender <- g; x } else NULL
  }))
  ath <- readRDS(path_in("data", "processed", "athletes.rds"))

  dir <- path_in("data", "processed", "profiles"); ensure_dir(dir)
  odir <- path_in("outputs", "profiles"); ensure_dir(odir)
  atomic_save_rds(st, file.path(dir, "athlete_ratings.rds"))
  atomic_save_rds(dv, file.path(dir, "athlete_derived.rds"))
  atomic_save_rds(sp, file.path(dir, "athlete_splits.rds"))
  atomic_save_rds(hills, file.path(dir, "hill_profiles.rds"))
  wide <- prof_wide(st, dv, ath)
  utils::write.csv(wide, file.path(odir, "athletes.csv"), row.names = FALSE)
  utils::write.csv(hills, file.path(odir, "hills.csv"), row.names = FALSE)
  if (!is.null(rel)) utils::write.csv(rel, file.path(odir, "reliability.csv"), row.names = FALSE)
  if (!is.null(sp)) utils::write.csv(sp, file.path(odir, "splits.csv"), row.names = FALSE)

  meta <- list(
    built_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    as_of = as.character(as_of),
    window_seasons = pcfg$window_seasons,
    window_start = as.character(as.Date(min(vapply(per, function(x) as.numeric(x$window_start), 0)))),
    corpus = "World Cup Official-Results PDFs only",
    thresholds = list(min_sessions = pcfg$min_sessions, min_seasons = pcfg$min_seasons,
                      max_se = pcfg$max_se, min_round_rows = pcfg$min_round_rows,
                      min_round_coverage = pcfg$min_round_coverage, min_split_n = pcfg$min_split_n),
    counts = list(components = audit$n_final, races = audit$n_races, athletes = audit$n_athletes,
                  rating_rows = nrow(st), derived_rows = nrow(dv), hill_rows = nrow(hills),
                  sufficient = sum(st$sufficient)),
    inputs = as.list(audit$inputs),
    exclusions = as.list(audit$exclusions),
    qual_unlinked = audit$qual_unlinked,
    geometry = list(rows = if (is.null(geo)) 0L else nrow(geo),
                    covered = gap$covered, total = gap$total,
                    missing = paste(gap$missing$venue, gap$missing$hill_type, sep = "/")))
  yaml::write_yaml(meta, file.path(odir, "meta.yml"))
  prof_report(st, dv, hills, rel, per, as_of, pcfg, audit,
              geometry = list(covered = gap$covered, total = gap$total, missing = gap$missing))
  log_msg(sprintf("profiles built: %d rating rows, %d derived, %d hills, as_of %s",
                  nrow(st), nrow(dv), nrow(hills), as_of))
  invisible(list(ratings = st, derived = dv, splits = sp, hills = hills, reliability = rel, meta = meta))
}

# ---------------------------------------------------------------------------
# Per-card field table and sheet
# ---------------------------------------------------------------------------

prof_card_data <- function(card, processed, cfg, race = NULL, comps = NULL) {
  pcfg <- profiles_config(cfg$profiles)
  if (is.null(comps)) {
    obj <- prof_components(cfg)
    comps <- obj$comps
    built_at <- obj$audit$built_at
  } else built_at <- NA_character_
  as_of <- as.Date(card$date)
  ses <- prof_sessions(comps, card$gender, as_of, pcfg)
  if (is.null(ses)) return(NULL)
  st <- prof_state(ses$sessions, pcfg, as_of)
  dv <- prof_derived(ses$sessions, ses$jumps, pcfg)
  codes <- card_startlist(card, processed)
  jcfg <- jump_config(cfg$jump, gender = card$gender)
  cs <- jump_card_state(card, processed, jcfg)
  par <- jump_params(cs$tab, codes, card$hill_type)
  hk <- unname(JUMP_HILL_CLASS[card$hill_type])
  if (is.na(hk)) hk <- "large"

  sk <- st[st$channel == "skill", , drop = FALSE]
  si <- match(codes, sk$fis_code)
  field <- data.frame(
    fis_code = codes,
    name = processed$athletes$name[match(codes, processed$athletes$fis_code)],
    model_mu = par$mu, model_form = par$form, model_hill = par$hill, model_mean = par$mean,
    skill_now = sk[[paste0("now_", hk)]][si],
    skill_se = sk$se_best[si],
    skill_se_now = sk[[paste0("se_now_", hk)]][si],
    skill_n = sk$n_sessions[si],
    skill_pct = sk[[paste0("pct_", hk)]][si],
    skill_ok = sk$sufficient[si],
    stringsAsFactors = FALSE)
  field$gap <- field$skill_now - field$model_mean
  field$skill_class <- sk$class[si]
  field$skill_form <- sk$form[si]
  field$skill_hill <- sk[[paste0("off_", hk)]][si]
  field$gap_level <- field$skill_class - field$model_mu
  field$gap_form <- field$skill_form - field$model_form
  field$gap_hill <- field$skill_hill - field$model_hill
  for (ch in setdiff(PROF_CHANNELS, "skill")) {
    d <- st[st$channel == ch, , drop = FALSE]
    i <- match(codes, d$fis_code)
    field[[paste0(ch, "_now")]] <- d[[paste0("now_", hk)]][i]
    field[[paste0(ch, "_se")]] <- d[[paste0("se_now_", hk)]][i]
    field[[paste0(ch, "_pct")]] <- d[[paste0("pct_", hk)]][i]
    field[[paste0(ch, "_ok")]] <- d$sufficient[i]
  }
  di <- match(codes, dv$fis_code)
  for (cc in c("r2_delta", "se_r2", "n_r2", "volatility", "missed_qual", "n_missed_qual",
               "missed_final", "n_missed_final", "dsq_count", "condition_slope", "t_condition",
               "n_condition")) {
    field[[cc]] <- dv[[cc]][di]
  }
  field$status <- ifelse(is.na(field$skill_n), "no PDF history",
                         ifelse(!field$skill_ok, "insufficient", "ok"))
  field$model_rank <- rank(-field$model_mean, ties.method = "min")
  field$profile_rank <- rank(-field$skill_now, ties.method = "min", na.last = "keep")
  if (!is.null(race) && "Win%" %in% names(race)) {
    ri <- match(field$fis_code, race$fis_code)
    field$win <- race[["Win%"]][ri]
    if ("Rating" %in% names(race)) field$rating <- race$Rating[ri]
  }
  ord <- if (!is.null(field$win)) -field$win else -field$model_mean
  field <- field[order(ord), , drop = FALSE]

  hcomps <- comps[comps$gender == card$gender & comps$date < as_of &
                    comps$date >= ses$window_start, , drop = FALSE]
  hill <- if (nrow(hcomps)) prof_hills(hcomps, pcfg) else NULL
  if (!is.null(hill)) hill <- hill[hill$venue == card$venue & hill$hill_type == card$hill_type, , drop = FALSE]
  geo_row <- prof_geometry_for(prof_geometry(), card$venue, card$hill_type)

  ev <- lapply(codes, function(code) {
    d <- ses$jumps[ses$jumps$fis_code == code, , drop = FALSE]
    d <- d[order(d$date, d$round), , drop = FALSE]
    utils::tail(d[, c("date", "venue", "round", "section", "v_total", "distance_m", "speed_kmh",
                      "wind_ms", "gate", "comp_abs", "style_points", "status")], 10)
  })
  names(ev) <- codes
  list(field = field, hill = hill, geometry = geo_row, evidence = ev, hill_class = hk,
       names = stats::setNames(field$name, field$fis_code),
       meta = list(card = card$id, as_of = as.character(as_of),
                   window_start = as.character(ses$window_start),
                   components_built_at = built_at,
                   n_sessions = nrow(ses$sessions),
                   n_field = nrow(field),
                   n_sufficient = sum(field$skill_ok, na.rm = TRUE),
                   intraday = cs$info))
}

prof_evidence_md <- function(ev, names_map = NULL) {
  out <- character(0)
  for (nm in names(ev)) {
    label <- if (!is.null(names_map) && nm %in% names(names_map))
      sprintf("%s (%s)", unname(names_map[[nm]]), nm) else nm
    d <- ev[[nm]]
    if (!nrow(d)) { out <- c(out, sprintf("- **%s**: no PDF history in the window.", label), ""); next }
    out <- c(out, sprintf("- **%s** (%d recent sessions):", label, nrow(d)))
    for (i in seq_len(nrow(d))) {
      out <- c(out, sprintf("  - %s %s R%s: z %s, %s m, %s km/h, wind %s, gate %s, comp %s, style %s%s",
        d$date[i], d$venue[i], d$round[i], prof_fmt(d$v_total[i], 2), prof_fmt(d$distance_m[i], 1),
        prof_fmt(d$speed_kmh[i], 1), prof_fmt(d$wind_ms[i], 2), prof_fmt(d$gate[i], 0),
        prof_fmt(d$comp_abs[i], 2), prof_fmt(d$style_points[i], 1),
        if (!is.na(d$status[i]) && d$status[i] != "OK") paste0(", ", d$status[i]) else ""))
    }
    out <- c(out, "")
  }
  out
}

# Markdown source line for a geometry row. Web links pass through. A repository file in
# source_url resolves from the sheet directory (outputs/predictions/<card>/profiles, four
# levels below the root). Any other value is not a link: print the source name only.
prof_geometry_source <- function(g, depth = 4L) {
  src <- as.character(g$source %||% NA_character_)
  if (length(src) != 1L || is.na(src) || !nzchar(src)) src <- "source not recorded"
  url <- if ("source_url" %in% names(g)) as.character(g$source_url) else NA_character_
  if (length(url) != 1L || is.na(url) || !nzchar(url)) return(src)
  if (grepl("^https?://", url)) return(sprintf("[%s](%s)", src, url))
  if (!grepl("^[A-Za-z][A-Za-z0-9+.-]*:|^/", url) && file.exists(path_in(url)))
    return(sprintf("[%s](%s%s)", src, strrep("../", depth), url))
  src
}

write_profile_sheet <- function(card, processed, cfg, race = NULL) {
  pcfg <- profiles_config(cfg$profiles)
  d <- prof_card_data(card, processed, cfg, race = race)
  if (is.null(d)) { log_msg("profiles: no data for card ", card$id, .level = "WARN"); return(invisible(NULL)) }
  dir <- path_in("outputs", "predictions", card$id, "profiles"); ensure_dir(dir)
  f <- d$field
  hk <- d$hill_class

  level <- data.frame(
    Athlete = f$name,
    `M mean` = prof_fmt(f$model_mean, 2), `M#` = f$model_rank,
    `P now` = prof_fmt(f$skill_now, 2), `P#` = prof_fmt(f$profile_rank, 0),
    `P-M` = prof_fmt(f$gap, 2),
    n = f$skill_n, SE = prof_fmt(f$skill_se, 2),
    `Win %` = if (!is.null(f$win)) prof_fmt(f$win, 1) else rep("-", nrow(f)),
    Status = f$status, check.names = FALSE)
  comp <- data.frame(
    Athlete = f$name,
    `M mu` = prof_fmt(f$model_mu, 2), `M form` = prof_fmt(f$model_form, 2),
    `M hill` = prof_fmt(f$model_hill, 2),
    `P class` = prof_fmt(f$skill_class, 2), `P form` = prof_fmt(f$skill_form, 2),
    `P hill` = prof_fmt(f$skill_hill, 2),
    check.names = FALSE)
  ch_tab <- data.frame(Athlete = f$name,
    `Length` = paste0(prof_fmt(f$length_now, 2), " (", prof_fmt(f$length_pct, 0), ")"),
    `Style` = paste0(prof_fmt(f$style_now, 2), " (", prof_fmt(f$style_pct, 0), ")"),
    `Style/d` = paste0(prof_fmt(f$style_od_now, 2), " (", prof_fmt(f$style_od_pct, 0), ")"),
    `Speed` = paste0(prof_fmt(f$speed_now, 2), " (", prof_fmt(f$speed_pct, 0), ")"),
    `m per km/h` = paste0(prof_fmt(f$eff_now, 2), " (", prof_fmt(f$eff_pct, 0), ")"),
    `Comp-rem` = paste0(prof_fmt(f$comp_removed_now, 2), " (", prof_fmt(f$comp_removed_pct, 0), ")"),
    `R2 d` = prof_fmt(f$r2_delta, 2), Vol = prof_fmt(f$volatility, 2),
    `Miss Q` = prof_fmt(100 * f$missed_qual, 0), `Miss F` = prof_fmt(100 * f$missed_final, 0),
    check.names = FALSE)

  h <- d$hill
  L <- c(sprintf("# PDF profiles - %s %s (%s)", card$venue, card$date, gender_label(card$gender)), "",
    "Descriptive layer from the frozen Official-Results PDFs. It does not change the prices in this folder.",
    sprintf("Corpus: World Cup only. Window from %s. Components built %s. Card as-of %s.",
            d$meta$window_start, d$meta$components_built_at %||% "unknown", d$meta$as_of),
    sprintf("Sufficiency: n>=%d sessions, >=%d seasons, SE<=%.2f (model z units). %d of %d entrants sufficient.",
            pcfg$min_sessions, pcfg$min_seasons, pcfg$max_se, d$meta$n_sufficient, d$meta$n_field),
    if (isTRUE(d$meta$intraday$applied) && length(d$meta$intraday$included))
      "Model state includes same-day sessions; the PDF profiles use strictly earlier dates only." else
      "No same-day session entered the model state; the PDF profiles use strictly earlier dates only.",
    "", "## Hill", "")
  g <- d$geometry
  if (!is.null(g)) {
    gt <- data.frame(`HS` = prof_fmt(g$hs, 0), `K` = prof_fmt(g$k, 0),
                     `inrun m` = prof_fmt(g$inrun_length_m, 1), `inrun deg` = prof_fmt(g$inrun_incline_deg, 1),
                     `table m` = prof_fmt(g$table_length_m, 2), `table deg` = prof_fmt(g$table_angle_deg, 2),
                     `table h` = prof_fmt(g$table_height_m, 2), `landing deg` = prof_fmt(g$landing_slope_deg, 1),
                     `h/n` = prof_fmt(g$hn_ratio, 3), `km/h` = prof_fmt(g$nominal_speed_kmh, 1),
                     `rebuilt` = prof_fmt(g$rebuild_year, 0), check.names = FALSE)
    L <- c(L, "Sourced geometry (config/hills_geometry.csv; blanks are unknown):", "", md_table(gt), "")
    src <- prof_geometry_source(g)
    note <- if ("notes" %in% names(g) && !is.na(g$notes) && nzchar(g$notes)) paste0(" Notes: ", g$notes) else ""
    L <- c(L, paste0("Source: ", src, ".", note), "")
  } else L <- c(L, "No sourced geometry for this venue and hill type.", "")
  if (!is.null(h) && nrow(h)) {
    t <- data.frame(Era = h$era, races = h$races, jumps = h$jumps,
                    `median m` = prof_fmt(h$dist_median, 1), `p90 m` = prof_fmt(h$dist_p90, 1),
                    `km/h` = prof_fmt(h$speed_median, 1), `wind >1` = prof_fmt(100 * h$wind_share_1, 0),
                    comp = prof_fmt(h$comp_mean, 2), `r2/r1` = prof_fmt(h$r2_ratio, 2),
                    `pts 1/10/30` = paste(prof_fmt(h$pts_rank1, 0), prof_fmt(h$pts_rank10, 0),
                                          prof_fmt(h$pts_rank30, 0), sep = "/"),
                    check.names = FALSE)
    L <- c(L, md_table(t), "")
  } else L <- c(L, "No observed profile for this venue and hill type in the window.", "")
  L <- c(L, "## Field - level", "",
    "M mean = model mu + form + hill. P now = profile class + form + hill offset. P-M is the difference of two DIFFERENT estimators.",
    "The model's mu is a deliberately slow state (gain 1/(n0 + n)); a positive P-M on a strong athlete is that damping, not an error and not an adjustment size. M# / P# are the comparable part: ranks in this field by model mean and by profile now.",
    "", md_table(level), "",
    "### Components - what each estimator is built from", "",
    "P form is a 60-day recency-weighted residual with the model's z units; the model's form is its own EWMA step. The two are shown side by side, not as a difference.",
    "", md_table(comp), "",
    "## Field - channels (now, percentile among sufficient athletes)", "",
    "Length, style, speed and compensation-removed values are model-z units; speed and m per km/h are within-group units. In each cell: value (percentile).",
    "", md_table(ch_tab), "",
    "## Evidence - last sessions behind each rating", "")
  L <- c(L, prof_evidence_md(d$evidence, d$names))
  L <- c(L, "## How to read it", "",
    "- M# / P# disagreement is the comparable signal; P-M is dominated by the model's deliberate damping.",
    "- `form` adjustment: the last sessions in the evidence trail, not the season average.",
    "- `volatility`: the Vol column; the model's sigma multiplier is around 1.",
    "- `hill.<class>`: the hill offset is already inside P now; do not double-count it.",
    "- The corpus is World Cup only; if the evidence trail is thin, the model has jumps the profile does not.",
    "- Reliable means n>=10 sessions in two or more seasons at SE<=0.25 on the class; everything else is withheld above.")
  writeLines(enc2utf8(L), file.path(dir, "profiles.md"), useBytes = TRUE)
  utils::write.csv(f, file.path(dir, "field_profiles.csv"), row.names = FALSE)
  evdf <- do.call(rbind, lapply(names(d$evidence), function(nm) {
    x <- d$evidence[[nm]]; if (!nrow(x)) return(NULL)
    data.frame(fis_code = nm, name = unname(d$names[[nm]]), x, stringsAsFactors = FALSE)
  }))
  if (!is.null(evdf)) utils::write.csv(evdf, file.path(dir, "evidence.csv"), row.names = FALSE)
  yaml::write_yaml(c(list(profile = TRUE, hill_class = hk, corpus = "World Cup PDFs only"), d$meta),
                   file.path(dir, "meta.yml"))
  card_root <- path_in("outputs", "predictions", card$id)
  if (dir.exists(card_root) && file.exists(file.path(card_root, "current-prediction", "meta.yml")))
    tryCatch(write_race_index(card_root), error = function(e) NULL)
  invisible(d)
}

# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

profiles_cli <- function(args, cfg) {
  opt <- function(name, default = NULL) {
    i <- match(name, args)
    if (is.na(i)) return(default)
    if (i == length(args) || startsWith(args[i + 1], "--")) return(TRUE)
    args[i + 1]
  }
  as_of <- opt("--as-of")
  if (!is.null(as_of) && !isTRUE(as_of)) as_of <- as.Date(as_of)
  g <- opt("--gender")
  genders <- if (is.null(g) || isTRUE(g)) c("M", "W") else toupper(strsplit(g, ",")[[1]])
  do_build <- isTRUE(opt("--build", FALSE))
  do_report <- isTRUE(opt("--report", FALSE))
  card_path <- opt("--card")
  weekend <- opt("--weekend")
  if (do_build || (!do_report && (is.null(card_path) || isTRUE(card_path)) && is.null(weekend)))
    profiles_build(cfg, as_of = if (isTRUE(as_of)) NULL else as_of, genders = genders,
                   rebuild = isTRUE(opt("--rebuild-components", FALSE)))
  if (do_report) profiles_build(cfg, as_of = if (isTRUE(as_of)) NULL else as_of,
                                genders = genders, rebuild = isTRUE(opt("--rebuild-components", FALSE)))
  if (!is.null(card_path) && !isTRUE(card_path)) {
    processed <- load_processed()
    write_profile_sheet(read_card(card_path), processed, cfg)
  }
  if (!is.null(weekend) && !isTRUE(weekend)) {
    processed <- load_processed()
    files <- list.files(path_in("races"), pattern = "\\.yml$", full.names = TRUE)
    for (f in files) {
      card <- tryCatch(read_card(f), error = function(e) NULL)
      if (is.null(card)) next
      if (as.character(card$date) == as.character(as.Date(weekend)))
        tryCatch(write_profile_sheet(card, processed, cfg),
                 error = function(e) log_msg("profiles: ", basename(f), ": ", conditionMessage(e), .level = "WARN"))
    }
  }
  invisible(0)
}
