# Offline Official Results (OR) PDF extraction pilot.
# Data + diagnostics only. Reads the attachment manifest / race caches READ-ONLY;
# never writes under data/, never invokes the collector or any network mode.
# The reusable numeric extractor lives in scripts/or_pdf/ (Python, pypdf layout mode);
# this module freezes the input, resolves identities, cross-checks the cached HTML and
# classifies rows. No model / config / default changes.

# The bounded pilot: 11 competitions + 1 qualification, all manifest-backed.
# session_type drives which attachment label identifies the OR document.
or_pdf_pilot_picks <- function() {
  # 11 competitions + 1 qualification. Mix of old (SJ...) and new (WC_...) layout
  # variants, M/W x Normal/Large/Flying, DSQ (5511), gate-change (6932), newest era
  # (7797/7800), new-layout flying total>400 (7581). All manifest-backed.
  data.frame(
    race_id = c("5229", "5573", "5254", "5184", "5511", "7581", "6500",
                "6261", "7797", "7800", "6932", "5227"),
    session_type = c(rep("competition", 11), "qualification"),
    stringsAsFactors = FALSE)
}

or_pdf_label_for <- function(session_type) {
  ifelse(session_type == "qualification", "Qualification Results", "Official Results")
}

# Freeze a small input list of completed OR PDFs with hashes. Excludes .part files
# and any document that is not a verified, downloaded, %PDF-signed body. A missing or
# changed document is reported, never re-fetched.
or_pdf_freeze_input <- function(picks = or_pdf_pilot_picks(),
                                manifest_path = path_in("data", "raw", "attachments", "manifest.rds"),
                                races_path = path_in("data", "processed", "races.rds")) {
  m <- readRDS(manifest_path)
  r <- readRDS(races_path)
  rows <- list(); problems <- character(0)
  for (i in seq_len(nrow(picks))) {
    id <- picks$race_id[i]; label <- or_pdf_label_for(picks$session_type[i])
    hits <- Filter(function(a) identical(a$race_id, id) && identical(a$label, label) &&
                     isTRUE(a$current), m$associations)
    if (!length(hits)) { problems <- c(problems, paste(id, "no current", label, "association")); next }
    if (length(hits) > 1) { problems <- c(problems, paste(id, "multiple current", label, "associations")); next }
    d <- m$documents[[hits[[1]]$document_id]]
    if (is.null(d) || !identical(d$status, "downloaded")) { problems <- c(problems, paste(id, "not downloaded")); next }
    p <- d$path
    if (grepl("\\.part$", p) || !file.exists(p)) { problems <- c(problems, paste(id, "missing/.part", p)); next }
    if (!attachment_pdf_valid(p)) { problems <- c(problems, paste(id, "invalid PDF signature", p)); next }
    md5 <- unname(tools::md5sum(p))
    if (!identical(md5, d$checksum)) { problems <- c(problems, paste(id, "checksum drift", md5, "!=", d$checksum)); next }
    meta <- r[r$race_id == id, , drop = FALSE]
    if (!nrow(meta)) { problems <- c(problems, paste(id, "not in processed races")); next }
    rows[[length(rows) + 1]] <- data.frame(
      race_id = id, document_id = d$document_id, source = "manifest",
      url = d$url %||% NA_character_, path = p, checksum = md5, bytes = d$bytes,
      session_type = picks$session_type[i], label = label,
      season = meta$season, gender = meta$gender, hill_type = meta$hill_type,
      is_qual = meta$is_qual, date = as.character(meta$date), place = meta$place,
      downloaded_at = format(d$downloaded_at, "%Y-%m-%dT%H:%M:%S"),
      stringsAsFactors = FALSE)
  }
  if (!length(rows)) stop("No freezable OR documents: ", paste(problems, collapse = "; "))
  out <- do.call(rbind, rows)
  attr(out, "problems") <- problems
  out
}

# Export the HTML reference (bib -> verified FIS code, name, nation, compensated round
# points, status) one race per file. A for-loop with rm()+gc() is used deliberately:
# R 4.3.3 on Windows segfaults on do.call(rbind, lapply(readRDS ...)) and on repeated
# merge loops; per-race reads/writes are reliable. The per-race CSVs are combined in
# Python (scripts/or_pdf/resolve.py). Read-only on data/.
or_pdf_export_reference <- function(input, ref_dir = path_in("scratch", "pdf_pilot", "ref")) {
  ensure_dir(ref_dir)
  ids <- unique(input$race_id)
  for (id in ids) {
    o <- readRDS(path_in("data", "raw", "races", paste0(id, ".rds")))
    r <- o$results[, c("bib", "fis_code", "name", "nation", "pts1", "pts2", "status")]
    r$race_id <- id
    utils::write.csv(r, file.path(ref_dir, paste0(id, ".csv")), row.names = FALSE)
    rm(o, r); invisible(gc())
  }
  invisible(ref_dir)
}

# Run a Python step with the bundled `py` launcher; fail loudly on non-zero exit.
or_pdf_run_py <- function(script, args) {
  py <- Sys.which("py")
  if (!nzchar(py)) py <- "py"
  status <- system2(py, c(shQuote(path_in("scripts", "or_pdf", script)), args))
  if (!identical(as.integer(status), 0L)) stop("Python step failed: ", script, " (exit ", status, ")")
  invisible(status)
}