# One-time, offline path migration. Move complete forecast directories; never reprice.
Sys.setenv(ISSKI_ROOT = getwd())
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
root <- path_in("outputs", "predictions")
marker <- path_in("outputs", "prediction-history", "readable-layout-migration.csv")
if (file.exists(marker)) stop("Readable-layout migration already completed.")
rows <- list()
for (card_root in list.dirs(root, recursive = FALSE, full.names = TRUE)) {
  for (old in forecast_dirs(card_root)) {
    selector <- forecast_relative(old, card_root)
    if (grepl("/", selector)) stop("Unexpected nested forecast before migration: ", selector)
    meta <- yaml::read_yaml(file.path(old, "meta.yml"))
    current <- forecast_current_path(root, basename(card_root), meta$mode)
    dest <- if (grepl("@", selector)) file.path(forecast_history_root(current), forecast_stamp(meta)) else current
    base <- dest; i <- 1L
    while (dir.exists(dest)) { dest <- paste0(base, "-", i); i <- i + 1L }
    files <- list.files(old, full.names = TRUE)
    hashes <- tools::md5sum(files)
    # Absolute source/destination verified against this card root before the move.
    stopifnot(startsWith(normalizePath(old, winslash = "/"), paste0(normalizePath(card_root, winslash = "/"), "/")))
    ensure_dir(dirname(dest))
    if (!file.rename(old, dest)) stop("Move failed: ", selector)
    stopifnot(identical(unname(hashes), unname(tools::md5sum(file.path(dest, basename(files))))))
    new <- forecast_relative(dest, card_root)
    rows[[length(rows) + 1L]] <- data.frame(card = basename(card_root), old_path = selector, new_path = new,
      created = meta$created, mode = meta$mode, stringsAsFactors = FALSE)
  }
}
map <- do.call(rbind, rows)
sf <- path_in("outputs", "scorecard.csv")
if (file.exists(sf)) {
  sc <- utils::read.csv(sf, stringsAsFactors = FALSE)
  for (i in seq_len(nrow(map))) sc$mode[sc$card == map$card[i] & sc$mode == map$old_path[i]] <- map$new_path[i]
  utils::write.csv(sc, sf, row.names = FALSE, fileEncoding = "UTF-8")
}
utils::write.csv(map, marker, row.names = FALSE, fileEncoding = "UTF-8")
write_prediction_index(root)
cat("Moved", nrow(map), "forecasts; all file checksums unchanged during moves.\n")
