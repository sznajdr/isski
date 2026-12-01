# scripts/probe_attachments.R — live PDF attachment probe (2026-11-28 session).
#
# Purpose: what do Official Results / Speed Analysis / Equipment Control PDFs on
# FIS race pages actually contain, for which eras/genders/hills — and what would
# a full crawl cost? The only network of the diagnostic session lives here:
# hard cap MAX_REQ total requests, every call through with_network (1.5 s delay)
# and logged to data/raw/fetch_log.csv, abort on repeated consecutive failures.
# One polite live fetch per selected race page (the parsed cache never stored
# the raw HTML, and we need the downloads section), then 2-3 PDF downloads per
# race into data/raw/attachments/<race_id>/ (ignored).
#
# Selection (deterministic, from the processed calendar): ~12 WC races
# stratified over gender x Normal/Large x seasons 2020/2022/2025/2027, plus
# M Flying season 2026, plus one Ruka and one Hinzenbach race (season 2026).
# Official Results + Speed Analysis for every selected race; Equipment Control
# for the first 3 races that list it.
#
# Parseability (offline): text extraction via pypdf in the bundled Python (py).
# If pypdf is missing, ONE pure-Python `py -m pip install pypdf` is the stated
# fallback (logged). Extracted text goes to scratch/diagnostics/pdf_text/ for
# manual reading; keyword hits are summarized in the verdict CSVs.
#
# Outputs:
#   data/raw/attachments/<race_id>/*.pdf      downloaded PDFs (ignored)
#   scratch/diagnostics/pdf_text/*.txt        extracted text (ignored)
#   scratch/diagnostics/probe_fetch_log.csv   per-request log (ignored)
#   outputs/diagnostics/pdf_probe_verdict.csv  per-race coverage (tracked)
#   outputs/diagnostics/pdf_probe_files.csv    per-PDF extraction stats (tracked)
#
# Usage: Rscript scripts/probe_attachments.R   (from the repo root)

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config()
p <- load_processed()
races <- p$races

MAX_REQ <- 40
n_req <- 0L
consec_fail <- 0L
probe_log <- path_in("scratch", "diagnostics", "probe_fetch_log.csv")
ensure_dir(dirname(probe_log))
log_probe <- function(kind, id, status, note = "") {
  append_fetch_log(kind, id, status, note = note)
  utils::write.table(data.frame(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
                                kind = kind, id = as.character(id), status = status, note = note),
                     probe_log, sep = ",", row.names = FALSE,
                     col.names = !file.exists(probe_log), append = file.exists(probe_log))
}
budget <- function(what) {
  if (n_req >= MAX_REQ) stop("probe budget reached (", MAX_REQ, " requests) before ", what, call. = FALSE)
}

# ---------------------------------------------------------------------------
# 1. Deterministic race selection
# ---------------------------------------------------------------------------
r <- races[races$category == "World Cup" & !races$is_qual & races$has_results &
             !races$cancelled & races$gender %in% c("M", "W"),
           c("race_id", "date", "season", "gender", "venue", "hill_type"), drop = FALSE]
pick_cell <- function(g, hill, season) {
  k <- r$gender == g & r$hill_type == hill & r$season == season
  if (!any(k)) return(NULL)
  cc <- r[k, , drop = FALSE]; cc[order(cc$date), , drop = FALSE][1, , drop = FALSE]
}
sel <- list()
grid <- expand.grid(gender = c("M", "W"), hill = c("Normal", "Large"),
                    season = c(2020, 2022, 2025, 2027), stringsAsFactors = FALSE)
grid <- grid[order(grid$season, grid$gender, grid$hill), , drop = FALSE]
for (i in seq_len(nrow(grid))) {
  if (length(sel) >= 9) break
  cc <- pick_cell(grid$gender[i], grid$hill[i], grid$season[i])
  if (!is.null(cc) && !(cc$race_id %in% vapply(sel, function(x) x$race_id, character(1)))) sel[[length(sel) + 1]] <- cc
}
fly <- pick_cell("M", "Flying", 2026)
if (!is.null(fly)) sel[[length(sel) + 1]] <- fly
for (vn in c("Ruka", "Hinzenbach")) {
  k <- grepl(vn, r$venue, fixed = TRUE) & r$season == 2026
  if (any(k)) {
    cc <- r[k, , drop = FALSE]
    cc <- cc[order(cc$date, cc$gender), , drop = FALSE]
    if (!(cc$race_id[1] %in% vapply(sel, function(x) x$race_id, character(1))))
      sel[[length(sel) + 1]] <- cc[1, , drop = FALSE]
  }
}
sel <- do.call(rbind, sel)
sel <- sel[!duplicated(sel$race_id), , drop = FALSE]
cat(sprintf("probe: %d races selected\n", nrow(sel)))
print(sel[, c("race_id", "date", "season", "gender", "venue", "hill_type")], row.names = FALSE)

# ---------------------------------------------------------------------------
# 2. Fetch each race page once, extract attachment label/link pairs
# ---------------------------------------------------------------------------
attach_dir <- path_in("data", "raw", "attachments")
ensure_dir(attach_dir)
pdf_hits <- list()
page_rows <- list()
for (i in seq_len(nrow(sel))) {
  rid <- as.character(sel$race_id[i])
  budget(sprintf("page %s", rid))
  n_req <- n_req + 1L
  html <- tryCatch(http_get_text(sprintf(FIS_RESULTS_URL, rid), cfg), error = function(e) e)
  if (inherits(html, "error")) {
    consec_fail <- consec_fail + 1L
    log_probe("probe_page", rid, "error", conditionMessage(html))
    cat(sprintf("page %s (%s %s %s): FETCH ERROR: %s\n", rid, sel$date[i], sel$gender[i], sel$venue[i],
                conditionMessage(html)))
    if (consec_fail >= 3L) stop("probe aborting: 3 consecutive fetch failures", call. = FALSE)
    page_rows[[rid]] <- data.frame(race_id = rid, date = sel$date[i], season = sel$season[i],
                                   gender = sel$gender[i], venue = sel$venue[i], hill_type = sel$hill_type[i],
                                   n_attachments = 0L, has_official = FALSE, has_speed = FALSE,
                                   has_equip = FALSE, other_labels = "", stringsAsFactors = FALSE)
    next
  }
  consec_fail <- 0L
  doc <- rvest::read_html(html)
  els <- rvest::html_elements(doc, "[data-ga-download]")
  labs <- trimws(rvest::html_attr(els, "data-ga-download"))
  links <- trimws(rvest::html_attr(els, "data-link"))
  ok <- !is.na(labs) & nzchar(labs) & !is.na(links) & grepl("^https://", links)
  labs <- labs[ok]; links <- links[ok]
  cat(sprintf("page %s (%s %s %s S%s %s): %d attachments: %s\n", rid, sel$date[i], sel$gender[i],
              sel$venue[i], sel$season[i], sel$hill_type[i], length(labs),
              if (length(labs)) paste(labs, collapse = " | ") else "(none)"))
  log_probe("probe_page", rid, "ok", sprintf("%d attachments", length(labs)))
  page_rows[[rid]] <- data.frame(race_id = rid, date = sel$date[i], season = sel$season[i],
                                gender = sel$gender[i], venue = sel$venue[i], hill_type = sel$hill_type[i],
                                n_attachments = length(labs),
                                has_official = any(grepl("official results", labs, ignore.case = TRUE)),
                                has_speed = any(grepl("speed analysis", labs, ignore.case = TRUE)),
                                has_equip = any(grepl("equipment", labs, ignore.case = TRUE)),
                                other_labels = paste(setdiff(labs, c("Official Results", "Speed Analysis",
                                                                     "Equipment Control Report")), collapse = " | "),
                                stringsAsFactors = FALSE)
  pdf_hits[[rid]] <- data.frame(label = labs, url = links, stringsAsFactors = FALSE)
}

# ---------------------------------------------------------------------------
# 3. Download Official Results + Speed Analysis everywhere, Equipment Control
#    for the first 3 races that list it
# ---------------------------------------------------------------------------
download_pdf <- function(url, dest, cfg) {
  with_network(function() {
    rr <- httr::GET(url, httr::user_agent(FIS_UA),
                    httr::timeout(cfg$fetch$timeout_seconds %||% 60),
                    httr::write_disk(dest, overwrite = TRUE))
    httr::stop_for_status(rr)
    invisible(NULL)
  }, cfg, what = url)
}
downloaded <- list()
n_equip <- 0L
for (rid in names(pdf_hits)) {
  labs <- pdf_hits[[rid]]
  want <- c("Official Results", "Speed Analysis")
  ec <- labs[grepl("equipment", labs$label, ignore.case = TRUE), , drop = FALSE]
  if (nrow(ec) && n_equip < 3L) { want <- c(want, ec$label[1]); n_equip <- n_equip + 1L }
  for (wl in want) {
    k <- which(tolower(labs$label) == tolower(wl))[1]
    if (is.na(k)) next
    fn <- gsub("[^A-Za-z0-9]+", "_", wl)
    dest_dir <- file.path(attach_dir, rid)
    ensure_dir(dest_dir)
    dest <- file.path(dest_dir, paste0(fn, ".pdf"))
    budget(sprintf("pdf %s %s", rid, wl))
    n_req <- n_req + 1L
    res <- tryCatch(download_pdf(labs$url[k], dest, cfg), error = function(e) e)
    if (inherits(res, "error")) {
      consec_fail <- consec_fail + 1L
      log_probe("probe_pdf", rid, "error", sprintf("%s: %s", wl, conditionMessage(res)))
      cat(sprintf("  pdf %s %s: ERROR %s\n", rid, wl, conditionMessage(res)))
      if (consec_fail >= 3L) stop("probe aborting: 3 consecutive failures", call. = FALSE)
      next
    }
    consec_fail <- 0L
    sz <- file.size(dest)
    log_probe("probe_pdf", rid, "ok", sprintf("%s (%.1f KB)", wl, sz / 1024))
    cat(sprintf("  pdf %s %s: %.1f KB\n", rid, wl, sz / 1024))
    downloaded[[length(downloaded) + 1]] <- data.frame(race_id = rid, label = wl, path = dest,
                                                      stringsAsFactors = FALSE)
  }
}
dl <- do.call(rbind, downloaded)
cat(sprintf("probe: %d/%d requests used; %d PDFs downloaded\n", n_req, MAX_REQ, nrow(dl)))

# ---------------------------------------------------------------------------
# 4. Offline parseability: pypdf text extraction
# ---------------------------------------------------------------------------
txt_dir <- path_in("scratch", "diagnostics", "pdf_text")
ensure_dir(txt_dir)
py_exe <- "py"
has_pypdf <- suppressWarnings(system2(py_exe, c("-c", "import pypdf; print(pypdf.__version__)"),
                                       stdout = TRUE, stderr = FALSE))
if (length(has_pypdf) == 1 && grepl("^[0-9]", has_pypdf)) {
  cat(sprintf("parseability: pypdf %s available\n", has_pypdf))
} else {
  cat("parseability: pypdf missing — installing (pure Python, stated fallback)...\n")
  inst <- suppressWarnings(system2(py_exe, c("-m", "pip", "install", "--quiet", "pypdf")))
  ver <- suppressWarnings(system2(py_exe, c("-c", "import pypdf; print(pypdf.__version__)"),
                                 stdout = TRUE, stderr = FALSE))
  if (length(ver) != 1 || !grepl("^[0-9]", ver)) {
    cat("parseability: pypdf install FAILED; extraction step skipped, verdict limited to availability\n")
    dl$pages <- NA_integer_; dl$chars <- NA_integer_; dl$keywords <- NA_character_; dl$text_file <- NA_character_
  } else {
    cat(sprintf("parseability: pypdf %s installed\n", ver))
  }
}
extract_py <- path_in("scratch", "diagnostics", "extract_pdf.py")
writeLines(c(
  "import sys",
  "from pypdf import PdfReader",
  "path, out = sys.argv[1], sys.argv[2]",
  "r = PdfReader(path)",
  "parts = []",
  "for pg in r.pages:",
  "    try: parts.append(pg.extract_text() or '')",
  "    except Exception: parts.append('')",
  "txt = chr(10).join(parts)",
  "open(out, 'w', encoding='utf-8').write(txt)",
  "print(len(r.pages), len(txt))"
), extract_py)
kw_all <- c("Gate", "Wind", "Judge", "Compensation", "Speed", "km/h", "Inrun", "Round", "Distance",
            "Points", "Suit", "Binding", "Ski length", "Body", "Control", "Bib", "Athlete")
if (!"pages" %in% names(dl)) {
  dl$pages <- NA_integer_; dl$chars <- NA_integer_; dl$keywords <- NA_character_; dl$text_file <- NA_character_
  for (i in seq_len(nrow(dl))) {
    tf <- file.path(txt_dir, sprintf("%s__%s.txt", dl$race_id[i], gsub("[^A-Za-z0-9]+", "_", dl$label[i])))
    out <- suppressWarnings(system2(py_exe, c(shQuote(extract_py), shQuote(dl$path[i]), shQuote(tf)),
                                     stdout = TRUE, stderr = FALSE))
    vals <- suppressWarnings(as.numeric(strsplit(trimws(paste(out, collapse = " ")), " ")[[1]]))
    if (length(vals) >= 2 && all(is.finite(vals[1:2]))) {
      dl$pages[i] <- as.integer(vals[1]); dl$chars[i] <- as.integer(vals[2]); dl$text_file[i] <- tf
      txtv <- paste(readLines(tf, warn = FALSE), collapse = " ")
      hits <- kw_all[vapply(kw_all, function(k) grepl(k, txtv, ignore.case = TRUE), logical(1))]
      dl$keywords[i] <- paste(hits, collapse = "|")
    }
  }
}
print(dl[, c("race_id", "label", "pages", "chars", "keywords")], row.names = FALSE)

# ---------------------------------------------------------------------------
# 5. Verdict tables
# ---------------------------------------------------------------------------
verdict <- do.call(rbind, page_rows)
attach_counts <- vapply(pdf_hits, nrow, integer(1))
verdict$n_attachments <- ifelse(is.na(attach_counts[verdict$race_id]), 0L, attach_counts[verdict$race_id])
# full-crawl cost estimate: pages for every cached WC non-qual race with results
crawl <- table(r$season)
cat("\n== attachment availability by selected race\n")
print(verdict[, c("race_id", "date", "season", "gender", "venue", "hill_type", "n_attachments",
                  "has_official", "has_speed", "has_equip")], row.names = FALSE)
cat(sprintf("\nfull-crawl cost (measured): %d WC non-qual race pages cached with results; per season: %s\n",
            sum(crawl), paste(sprintf("%d:%d", as.integer(names(crawl)), as.vector(crawl)), collapse = " ")))
cat(sprintf("full-crawl estimate: %d pages + ~%.0f PDFs = ~%d requests (this probe used %d for %d races)\n",
            sum(crawl), 2.5 * sum(crawl), round(sum(crawl) * 3.5), n_req, nrow(sel)))
cat("targeted alternative: attachment-rich recent seasons only, or retain links during the\n")
cat("existing fetch pass (separate proposal, decided later — not part of this session).\n")

utils::write.csv(verdict, path_in("outputs", "diagnostics", "pdf_probe_verdict.csv"), row.names = FALSE)
utils::write.csv(dl[, c("race_id", "label", "pages", "chars", "keywords")],
                 path_in("outputs", "diagnostics", "pdf_probe_files.csv"), row.names = FALSE)
log_msg(sprintf("probe done: %d races, %d requests, %d PDFs; verdict in outputs/diagnostics/pdf_probe_verdict.csv",
                 nrow(sel), n_req, nrow(dl)))
