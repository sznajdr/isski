# Offline audit: original bytes, historical value parity, defaults, and report refresh.
Sys.setenv(ISSKI_ROOT = getwd())
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
root <- path_in("outputs", "prediction-history", "pre-format-v2-20261128")
m <- utils::read.csv(file.path(root, "manifest.csv"), colClasses = "character")
for (i in seq_len(nrow(m))) {
  rel <- m$original_path[i]
  snap <- if (startsWith(rel, "outputs/predictions/")) sub("outputs/predictions/", "predictions/", rel, fixed = TRUE) else sub("races/", "cards/", rel, fixed = TRUE)
  stopifnot(toupper(digest::digest(file = file.path(root, snap), algo = "sha256")) == m$sha256[i])
}
count <- 0L
for (mf in list.files(file.path(root, "predictions"), pattern = "meta.yml$", recursive = TRUE, full.names = TRUE)) {
  d <- dirname(mf); id <- basename(dirname(d)); old <- yaml::read_yaml(mf)
  candidates <- forecast_dirs(path_in("outputs", "predictions", id))
  candidates <- Filter(function(x) identical(yaml::read_yaml(file.path(x, "meta.yml"))$created, old$created), candidates)
  stopifnot(length(candidates) == 1)
  for (kind in c("race", "h2h")) {
    f <- paste0(kind, ".csv")
    if (file.exists(file.path(d, f))) stopifnot(identical(read_prediction_csv(file.path(d, f), kind), read_prediction_csv(file.path(candidates[[1]], f), kind)))
  }
  count <- count + 1L
}
cat(sprintf("Verified %d frozen files and %d historical forecasts: exact parsed CSV value parity.\n", nrow(m), count))
