# Research experiment helpers (scripts/experiment_runner.R). Pure functions,
# unit-tested in tests/testthat/test-experiment.R. Nothing here is used by the
# production predict/backtest paths.

EXP_PARAM_KEYS <- c("jump.run_gamma", "jump.form_gain_mult", "jump.skill_n0",
                    "jump.offset_mu_weight", "jump.mu_gain_floor",
                    "jump.cat_offset.COC", "jump.cat_offset.GP", "jump.mf_delta",
                    "blend.a", "blend.g", "jump.intraday_cutoff", "jump.intraday_pdf_times")
EXP_VARIANT_KEYS <- c("id", "family", "hypothesis", "simpler", "grid", "control")
EXP_NULL_KINDS <- c("run_random", "perm_disagreement")
EXP_GRID_MAX <- 6L
EXP_CAT_NAMES <- c(COC = "Continental Cup", GP = "Grand Prix")

# Validate a parsed spec list; returns it (with defaults) or stops.
validate_exp_spec <- function(spec) {
  if (is.null(spec$id) || !nzchar(spec$id)) stop("spec needs an id", call. = FALSE)
  v <- spec$variants
  if (!length(v)) stop("spec has no variants", call. = FALSE)
  ids <- vapply(v, function(x) x$id %||% "", "")
  if (any(!nzchar(ids))) stop("every variant needs an id", call. = FALSE)
  if (anyDuplicated(ids)) stop("duplicate variant ids: ", paste(ids[duplicated(ids)], collapse = ", "), call. = FALSE)
  if (!"B0" %in% ids) stop("spec must contain the baseline variant B0", call. = FALSE)
  for (x in v) {
    bad <- setdiff(names(x), EXP_VARIANT_KEYS)
    if (length(bad)) stop(sprintf("variant %s: unknown keys %s", x$id, paste(bad, collapse = ", ")), call. = FALSE)
    if (is.null(x$family)) stop(sprintf("variant %s: needs a family", x$id), call. = FALSE)
    if (!is.null(x$simpler) && !x$simpler %in% ids)
      stop(sprintf("variant %s: simpler alternative %s not in spec", x$id, x$simpler), call. = FALSE)
    if (!is.null(x$control)) {
      if (!x$control$kind %in% EXP_NULL_KINDS) stop(sprintf("variant %s: unknown null kind", x$id), call. = FALSE)
      if (is.null(x$control$of) || !x$control$of %in% ids || match(x$control$of, ids) > match(x$id, ids))
        stop(sprintf("variant %s: null must reference an EARLIER variant", x$id), call. = FALSE)
    }
    g <- x$grid
    bad <- setdiff(names(g), EXP_PARAM_KEYS)
    if (length(bad)) stop(sprintf("variant %s: unknown grid params %s", x$id, paste(bad, collapse = ", ")), call. = FALSE)
    for (gd in c("M", "W")) {
      n <- nrow(exp_grid_points(g, gd))
      if (n > EXP_GRID_MAX) stop(sprintf("variant %s: grid has %d points for %s (max %d)", x$id, n, gd, EXP_GRID_MAX), call. = FALSE)
    }
  }
  spec
}

# Grid for one gender as a data.frame (one row per point; zero columns = 1 row).
# A param may be a vector or a per-gender map {M: [...], W: [...]}.
exp_grid_points <- function(grid, gender) {
  if (!length(grid)) return(data.frame(row.names = 1L))
  vals <- lapply(grid, function(v) {
    if (is.list(v) && !is.null(names(v)) && all(names(v) %in% c("M", "W"))) v <- v[[gender]]
    unlist(v)
  })
  expand.grid(vals, stringsAsFactors = FALSE, KEEP.OUT.ATTRS = FALSE)
}

# Apply one grid point to (jcfg, blend settings). Returns list(jcfg, a, g).
exp_apply_point <- function(point, jcfg, a) {
  g <- 0
  for (k in names(point)) {
    v <- point[[k]]
    if (k == "jump.run_gamma") jcfg$run_gamma <- v
    else if (k == "jump.form_gain_mult") jcfg$form_gain <- jcfg$form_gain * v
    else if (k == "jump.skill_n0") jcfg$skill_n0 <- v
    else if (k == "jump.offset_mu_weight") jcfg$offset_mu_weight <- as.numeric(v)
    else if (k == "jump.mu_gain_floor") jcfg$mu_gain_floor <- as.numeric(v)
    else if (k %in% c("jump.cat_offset.COC", "jump.cat_offset.GP")) {
      cat <- unname(EXP_CAT_NAMES[sub("jump.cat_offset.", "", k, fixed = TRUE)])
      co <- jcfg$cat_offset %||% list()
      co[[cat]] <- v
      jcfg$cat_offset <- co
    }
    else if (k == "jump.mf_delta") jcfg$mf_delta <- v
    else if (k == "jump.intraday_cutoff") jcfg$intraday_cutoff <- isTRUE(as.logical(v))
    else if (k == "jump.intraday_pdf_times") jcfg$intraday_pdf_times <- isTRUE(as.logical(v))
    else if (k == "blend.a") a <- v
    else if (k == "blend.g") g <- v
    else stop("unknown param ", k, call. = FALSE)
  }
  list(jcfg = jcfg, a = a, g = g)
}

exp_needs_replay <- function(point) any(grepl("^jump\\.", names(point)))

# Weekend key: venue + Monday-anchored ISO-style week (Fri-Sun share a key).
weekend_key <- function(venue, date) {
  paste(venue, (as.numeric(as.Date(date)) + 3) %/% 7)
}

# Paired mean difference with race-level SE and cluster-robust SE.
paired_stats <- function(d, cluster = NULL) {
  d <- as.numeric(d)
  ok <- is.finite(d)
  d <- d[ok]
  n <- length(d)
  if (!n) return(c(mean = NA, se = NA, se_cluster = NA, n = 0, n_clusters = 0))
  m <- mean(d)
  se <- if (n > 1) stats::sd(d) / sqrt(n) else NA_real_
  sec <- NA_real_; nc <- NA_real_
  if (!is.null(cluster)) {
    cl <- cluster[ok]
    s <- tapply(d - m, cl, sum)
    nc <- length(s)
    if (nc > 1) sec <- sqrt(sum(s^2) * nc / (nc - 1)) / n
  }
  c(mean = m, se = se, se_cluster = sec, n = n, n_clusters = nc)
}

# Pre-registered (2026-11-29) dev-survivor screen: both pooled dev point
# estimates below zero. SEs are reported, not gated.
is_dev_survivor <- function(d_win, d_h2h) is.finite(d_win) && is.finite(d_h2h) && d_win < 0 && d_h2h < 0

# Run directory lifecycle: work in <id>.partial, promote on completion.
exp_run_dirs <- function(root, run_id) {
  final <- file.path(root, run_id)
  partial <- paste0(final, ".partial")
  if (dir.exists(final)) stop("run already exists: ", final, call. = FALSE)
  if (dir.exists(partial)) stop("stale partial run exists (inspect/remove by hand): ", partial, call. = FALSE)
  dir.create(partial, recursive = TRUE)
  list(final = final, partial = partial)
}

exp_promote <- function(dirs) {
  if (!file.rename(dirs$partial, dirs$final)) stop("could not promote ", dirs$partial, call. = FALSE)
  invisible(dirs$final)
}

# Completed runs only (partial directories are never summarised).
exp_completed_runs <- function(root) {
  d <- list.dirs(root, recursive = FALSE, full.names = FALSE)
  d[!grepl("\\.partial$", d) & file.exists(file.path(root, d, "manifest.yml"))]
}

md5_files <- function(paths) {
  paths <- sort(paths)
  stats::setNames(unname(tools::md5sum(paths)), basename(paths))
}
