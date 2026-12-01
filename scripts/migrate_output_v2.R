# Offline one-time format conversion. The frozen snapshot is never modified.
Sys.setenv(ISSKI_ROOT = getwd())
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
root <- path_in("outputs", "prediction-history", "pre-format-v2-20261128")
marker <- path_in("outputs", "prediction-history", "schema-v2-complete.yml")
if (file.exists(marker)) stop("Migration already completed. Do not replace live forecasts with the frozen generation.")
manifest <- utils::read.csv(file.path(root, "manifest.csv"), colClasses = "character")
processed <- load_processed()
for (mf in list.files(file.path(root, "predictions"), pattern = "meta.yml$", recursive = TRUE, full.names = TRUE)) {
  old_dir <- dirname(mf)
  card_id <- basename(dirname(old_dir)); version <- basename(old_dir)
  cards <- list.files(file.path(root, "cards"), pattern = paste0("^", card_id, "\\.yml$"), recursive = TRUE, full.names = TRUE)
  if (length(cards) != 1) stop("Expected exactly one original card for ", card_id)
  card <- read_card(cards[1])
  out <- path_in("outputs", "predictions", card_id, version)
  race <- read_prediction_csv(file.path(old_dir, "race.csv"), "race")
  hfile <- file.path(old_dir, "h2h.csv")
  h <- if (file.exists(hfile)) read_prediction_csv(hfile, "h2h") else NULL
  original_meta <- yaml::read_yaml(mf)
  if (is.null(original_meta$startlist) && grepl("@previous$", version)) {
    original_meta$startlist <- "previous"
    original_meta$field_source_basis <- "Preserved original directory suffix @previous; source race id not recorded"
  }
  meta <- enrich_prediction_meta(original_meta, card, processed, historical = TRUE)
  meta$original_path <- paste0("outputs/predictions/", card_id, "/", version)
  meta$converted_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")
  ensure_dir(out)
  write_prediction_csv(race, file.path(out, "race.csv"), "race")
  if (!is.null(h)) write_prediction_csv(h, file.path(out, "h2h.csv"), "h2h")
  yaml::write_yaml(meta, file.path(out, "meta.yml"))
  write_summary_md(card, race, h, meta, file.path(out, "summary.md"))
  stopifnot(identical(race, read_prediction_csv(file.path(out, "race.csv"), "race")))
  if (!is.null(h)) stopifnot(identical(h, read_prediction_csv(file.path(out, "h2h.csv"), "h2h")))
}
# Verify byte-for-byte preservation of every snapshot file.
for (i in seq_len(nrow(manifest))) {
  rel <- manifest$original_path[i]
  snap <- if (startsWith(rel, "outputs/predictions/")) sub("outputs/predictions/", "predictions/", rel, fixed = TRUE) else sub("races/", "cards/", rel, fixed = TRUE)
  stopifnot(toupper(digest::digest(file = file.path(root, snap), algo = "sha256")) == manifest$sha256[i])
}
yaml::write_yaml(list(schema_version = 2L, completed_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
                      snapshot = basename(root)), marker)
cat("Converted forecasts: original values and frozen snapshot checksums verified.\n")
