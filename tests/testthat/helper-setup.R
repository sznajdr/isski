# Loaded automatically by testthat before tests. Sources the package code from R/.
root <- normalizePath(file.path(testthat::test_path(), "..", ".."), winslash = "/")
Sys.setenv(ISSKI_ROOT = root)
for (f in list.files(file.path(root, "R"), pattern = "\\.R$", full.names = TRUE)) source(f)
fixture <- function(...) file.path(root, "tests", "fixtures", ...)
read_fixture_html <- function(id) paste(readLines(fixture(sprintf("race_%s.html", id)), warn = FALSE, encoding = "UTF-8"), collapse = "\n")

# http_get_text is a global function sourced from R/; replace it in the global env
# for the duration of each test so any network attempt is counted (and fails).
with_fake_http <- function(fake, code) {
  real <- get("http_get_text", envir = globalenv())
  assign("http_get_text", fake, envir = globalenv())
  on.exit(assign("http_get_text", real, envir = globalenv()))
  force(code)
}

with_tmp_root <- function(code) {
  tmp <- tempfile("isski"); dir.create(file.path(tmp, "data", "raw", "races"), recursive = TRUE)
  old <- Sys.getenv("ISSKI_ROOT"); on.exit(Sys.setenv(ISSKI_ROOT = old))
  Sys.setenv(ISSKI_ROOT = tmp)
  force(code)
}

