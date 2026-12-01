# Offline tests for the OR PDF pilot R layer (freeze + reference export).
# The numeric extractor / resolver are Python (scripts/or_pdf, covered by pytest).
# Synthetic fixtures only; no network, no reads of the live manifest.

test_that("pilot picks are bounded and label mapping is correct", {
  p <- or_pdf_pilot_picks()
  expect_equal(nrow(p), 12)
  expect_equal(sum(p$session_type == "qualification"), 1)
  expect_equal(sum(p$session_type == "competition"), 11)
  expect_equal(anyDuplicated(p$race_id), 0)
  expect_identical(or_pdf_label_for(c("competition", "qualification")),
                   c("Official Results", "Qualification Results"))
})

# Build a synthetic manifest/races fixture in a temp dir and freeze against it.
or_pdf_test_fixture <- function() {
  tmp <- tempfile("orpdf"); dir.create(tmp, recursive = TRUE)
  pdf <- file.path(tmp, "valid.pdf"); writeBin(charToRaw("%PDF-1.4 test body"), pdf)
  md5 <- unname(tools::md5sum(pdf))
  mkdoc <- function(key, path, status = "downloaded", checksum = md5) list(
    document_id = key, url = paste0("https://example.test/", key, ".pdf"), path = path,
    status = status, checksum = checksum, bytes = file.info(path)$size %||% 10,
    downloaded_at = as.POSIXct("2026-11-28", tz = "UTC"))
  m <- list(schema = 1L, documents = list(), associations = list(), observations = list())
  add <- function(id, key, doc, label = "Official Results", current = TRUE) {
    m$documents[[key]] <<- doc
    m$associations[[paste(id, key, label, sep = "|")]] <<-
      list(race_id = id, document_id = key, label = label, current = current)
  }
  add("5229", "k_valid", mkdoc("k_valid", pdf))                       # freezable
  add("5573", "k_part", mkdoc("k_part", paste0(pdf, ".part")))        # .part -> excluded
  add("5254", "k_drift", mkdoc("k_drift", pdf, checksum = "deadbeef"))# checksum drift
  add("5184", "k_missing", mkdoc("k_missing", file.path(tmp, "nope.pdf"))) # missing file
  saveRDS(m, file.path(tmp, "manifest.rds"))
  r <- data.frame(race_id = c("5229", "5573", "5254", "5184"),
                  season = 2019L, gender = "M", hill_type = "Large", is_qual = FALSE,
                  date = as.Date("2018-11-18"), place = "Wisla", stringsAsFactors = FALSE)
  saveRDS(r, file.path(tmp, "races.rds"))
  list(tmp = tmp, manifest = file.path(tmp, "manifest.rds"), races = file.path(tmp, "races.rds"),
       md5 = md5)
}

test_that("freeze keeps only verified downloaded PDFs and reports the rest", {
  f <- or_pdf_test_fixture()
  picks <- data.frame(race_id = c("5229", "5573", "5254", "5184"),
                      session_type = "competition", stringsAsFactors = FALSE)
  x <- or_pdf_freeze_input(picks, f$manifest, f$races)
  expect_equal(nrow(x), 1)
  expect_identical(x$race_id, "5229")
  expect_identical(x$checksum, f$md5)
  expect_identical(x$source, "manifest")
  probs <- attr(x, "problems")
  expect_equal(length(probs), 3)
  expect_true(any(grepl("5573", probs)))
  expect_true(any(grepl("5254", probs)))
  expect_true(any(grepl("5184", probs)))
})

test_that("freeze stops when nothing is freezable", {
  f <- or_pdf_test_fixture()
  picks <- data.frame(race_id = "5573", session_type = "competition", stringsAsFactors = FALSE)
  expect_error(or_pdf_freeze_input(picks, f$manifest, f$races), "No freezable OR documents")
})

test_that("reference export writes one CSV per race with the cross-check columns", {
  with_tmp_root({
    res <- data.frame(bib = c(8L, 35L), fis_code = c("6645", "5262"),
                      name = c("KLIMOV Evgeniy", "LEYHE Stephan"), nation = c("RUS", "GER"),
                      pts1 = c(130.0, 123.4), pts2 = c(133.4, NA_real_),
                      status = c("OK", "OK"), stringsAsFactors = FALSE)
    atomic_save_rds(list(results = res), race_cache_path("5229"))
    input <- data.frame(race_id = "5229", stringsAsFactors = FALSE)
    ref_dir <- or_pdf_export_reference(input)
    out <- utils::read.csv(file.path(ref_dir, "5229.csv"), stringsAsFactors = FALSE)
    expect_equal(nrow(out), 2)
    expect_true(all(c("bib", "fis_code", "name", "nation", "pts1", "pts2", "status", "race_id") %in% names(out)))
    expect_equal(out$pts1[1], 130.0)
  })
})