# Shared helpers: config, paths, logging, name normalisation.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

isski_root <- function() {
  root <- Sys.getenv("ISSKI_ROOT", "")
  if (nzchar(root)) return(normalizePath(root, winslash = "/", mustWork = TRUE))
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}

path_in <- function(...) file.path(isski_root(), ...)

load_config <- function(file = path_in("config", "settings.yml")) {
  if (!file.exists(file)) stop("Config not found: ", file, call. = FALSE)
  yaml::read_yaml(file)
}

log_msg <- function(..., .level = "INFO") {
  msg <- paste0(...)
  cat(sprintf("[%s] %s %s\n", format(Sys.time(), "%H:%M:%S"), .level, msg))
  invisible(msg)
}

ensure_dir <- function(path) {
  if (!dir.exists(path)) dir.create(path, recursive = TRUE, showWarnings = FALSE)
  invisible(path)
}

# ASCII-fold, upper-case, strip punctuation. "Hörl Jan" -> "HOERL JAN" is NOT done
# (umlauts become single letters: "HORL JAN"); FIS itself writes HOERL, so we also
# map common German/Nordic digraphs before folding.
normalize_name <- function(x) {
  x <- as.character(x)
  x <- gsub("[\u00e4\u00c4]", "AE", x)
  x <- gsub("[\u00f6\u00d6\u00f8\u00d8]", "OE", x)
  x <- gsub("[\u00fc\u00dc]", "UE", x)
  x <- gsub("[\u00e5\u00c5]", "AA", x)
  x <- gsub("\u00df", "SS", x)
  x <- stringi::stri_trans_general(x, "Latin-ASCII")
  x <- toupper(x)
  x <- gsub("[^A-Z ]", " ", x)
  x <- gsub("\\s+", " ", trimws(x))
  x
}

name_tokens <- function(x) {
  lapply(strsplit(normalize_name(x), " ", fixed = TRUE), function(t) sort(unique(t[nzchar(t)])))
}

normalize_place <- function(x) {
  x <- stringi::stri_trans_general(as.character(x), "Latin-ASCII")
  x <- tolower(x)
  x <- gsub("\\(.*?\\)", " ", x)
  x <- gsub("[^a-z]+", " ", x)
  gsub("\\s+", " ", trimws(x))
}

# Season code = calendar year in which the season ends (FIS convention):
# 2026-11-24 -> 2027.
season_of <- function(date) {
  date <- as.Date(date)
  y <- as.integer(format(date, "%Y"))
  m <- as.integer(format(date, "%m"))
  ifelse(m >= 7, y + 1L, y)
}

gender_label <- function(g) c(M = "men", W = "women")[g]

read_rds_or <- function(path, default = NULL) {
  if (file.exists(path)) readRDS(path) else default
}

atomic_save_rds <- function(obj, path) {
  ensure_dir(dirname(path))
  tmp <- paste0(path, ".tmp")
  saveRDS(obj, tmp)
  if (file.exists(path)) file.remove(path)
  file.rename(tmp, path)
  invisible(path)
}

# Short stable hash of a config list, used to label backtest/prediction runs.
config_hash <- function(x) {
  tmp <- tempfile()
  on.exit(unlink(tmp))
  writeLines(yaml::as.yaml(x), tmp)
  substr(unname(tools::md5sum(tmp)), 1, 10)
}
