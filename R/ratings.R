# Build Elo models from processed data (per gender), with the rolling window
# defined in config (elo.lookback_seasons, elo.categories).

elo_window_start <- function(as_of, cfg) {
  s <- season_of(as_of)
  as.Date(sprintf("%d-07-01", s - (cfg$elo$lookback_seasons %||% 3)))
}

elo_rows_for <- function(processed, gender, cfg, as_of = Sys.Date() + 1) {
  x <- elo_input(processed, gender)
  start <- elo_window_start(as_of, cfg)
  cats <- unlist(cfg$elo$categories)
  x[x$date >= start & x$date < as_of & x$category %in% cats, , drop = FALSE]
}

model_path <- function(gender) path_in("models", sprintf("elo_%s.rds", gender))

build_ratings <- function(cfg, processed = load_processed(), genders = unlist(cfg$data$genders),
                          as_of = Sys.Date() + 1, save = TRUE) {
  ecfg <- elo_config(cfg$elo)
  out <- list()
  for (g in genders) {
    x <- elo_rows_for(processed, g, cfg, as_of)
    if (!nrow(x)) { log_msg("no rows for gender ", g, .level = "WARN"); next }
    log_msg(sprintf("elo %s: %d rows, %d races, %d athletes, %s..%s", g, nrow(x), length(unique(x$race_id)),
                    length(unique(x$fis_code)), min(x$date), max(x$date)))
    m <- run_elo(x, ecfg, progress = FALSE)
    m$gender <- g
    m$config_hash <- config_hash(cfg$elo)
    if (save) {
      save_elo_model(m, model_path(g))
      utils::write.csv(m$ratings, path_in("models", sprintf("elo_%s_ratings.csv", g)), row.names = FALSE)
    }
    out[[g]] <- m
  }
  invisible(out)
}
