# Attachment-only companion. No model dependencies and no automatic network mode.
attachment_type <- function(label) {
  x <- tolower(trimws(label))
  # OR policy covers official competition AND qualification results.
  ifelse(x %in% c("official results", "qualification results"), "OR",
    ifelse(x == "speed analysis", "SA", "other"))
}
attachment_manifest_path <- function() path_in("data", "raw", "attachments", "manifest.rds")
attachment_manifest <- function() read_rds_or(attachment_manifest_path(), list(
  schema = 1L, documents = list(), associations = list(), observations = list()))
attachment_key <- function(url) {
  # Hash the URL bytes, not the label or local pathname.
  f <- tempfile(); on.exit(unlink(f)); writeBin(charToRaw(enc2utf8(url)), f)
  unname(tools::md5sum(f))
}
attachment_pdf_valid <- function(path) {
  if (!file.exists(path) || file.info(path)$size < 5) return(FALSE)
  con <- file(path, "rb"); on.exit(close(con))
  identical(readBin(con, "raw", 5), charToRaw("%PDF-"))
}
attachment_cached <- function(doc) {
  !is.null(doc) && identical(doc$status, "downloaded") && attachment_pdf_valid(doc$path) &&
    identical(unname(tools::md5sum(doc$path)), doc$checksum)
}

# Scope is frozen by a saved inventory, never by a network calendar refresh.
attachment_scope <- function(seasons = NULL) {
  r <- readRDS(path_in("data", "processed", "races.rds"))
  r <- r[r$series == "WC" & r$has_results & !r$cancelled &
           r$gender %in% c("M", "W"), , drop = FALSE]
  if (!is.null(seasons)) r <- r[r$season %in% seasons, , drop = FALSE]
  r[order(r$date, r$race_id), , drop = FALSE]
}
attachment_inventory <- function(scope, types = "OR") {
  m <- attachment_manifest()
  rows <- lapply(seq_len(nrow(scope)), function(i) {
    id <- as.character(scope$race_id[i]); obj <- read_rds_or(race_cache_path(id))
    inspected <- identical(obj$attachment_schema, 1L)
    fixture <- path_in("tests", "fixtures", paste0("race_", id, ".html"))
    links <- if (inspected) obj$attachments else if (file.exists(fixture))
      parse_attachment_links(xml2::read_html(fixture))$links else NULL
    known <- inspected || file.exists(fixture)
    wanted <- if (is.null(links)) character() else unique(links$url[attachment_type(links$label) %in% types])
    cached <- sum(vapply(wanted, function(u) attachment_cached(m$documents[[attachment_key(u)]]), logical(1)))
    data.frame(scope[i, c("race_id", "season", "gender", "hill_type", "is_qual")],
      links_known = known, discovery_requests = as.integer(!known),
      selected_urls = length(wanted), cached_pdfs = cached,
      pdf_requests_ceiling = if (known) length(wanted) - cached else length(types),
      stringsAsFactors = FALSE)
  })
  if (!length(rows)) stop("Empty attachment scope", call. = FALSE)
  do.call(rbind, rows)
}

attachment_http <- function(url, cfg, dest = NULL) {
  if (is.null(dest)) httr::GET(url, httr::user_agent(FIS_UA),
    httr::timeout(cfg$fetch$timeout_seconds %||% 60)) else
    httr::GET(url, httr::user_agent(FIS_UA),
      httr::timeout(cfg$fetch$timeout_seconds %||% 60), httr::write_disk(dest, overwrite = TRUE))
}

# Fetch log records every physical attempt, including failures inside retries.
# Terminal errors are remembered so with_network performs no further HTTP calls.
attachment_request <- function(url, cfg, state, id, kind, dest = NULL) {
  local_cfg <- cfg
  local_cfg$fetch$delay_seconds <- max(1.5, cfg$fetch$delay_seconds %||% 1.5)
  terminal <- NULL
  result <- tryCatch(with_network(function() {
    if (!is.null(terminal)) stop(terminal)
    if (state$attempts >= state$cap) {
      terminal <<- simpleError("attachment attempt cap exhausted")
      stop(terminal)
    }
    state$attempts <- state$attempts + 1L
    tryCatch({
      rr <- attachment_http(url, local_cfg, dest)
      code <- httr::status_code(rr)
      if (code %in% c(401L, 403L, 429L)) {
        terminal <<- simpleError(paste("attachment access/rate limit", code)); stop(terminal)
      }
      httr::stop_for_status(rr)
      if (!is.null(dest) && !attachment_pdf_valid(dest)) stop("Invalid PDF body")
      append_fetch_log(kind, id, "ok", note = paste("attempt", state$attempts, url))
      if (is.null(dest)) httr::content(rr, as = "text", encoding = "UTF-8") else dest
    }, error = function(e) {
      append_fetch_log(kind, id, "error", note = paste("attempt", state$attempts, conditionMessage(e)))
      stop(e)
    })
  }, local_cfg, what = url, abort_if = function(e) !is.null(terminal)), error = function(e) e)
  if (inherits(result, "error")) {
    state$consecutive <- state$consecutive + 1L
    if (!is.null(terminal) || state$consecutive >= 3L) stop(result)
    return(result)
  }
  state$consecutive <- 0L
  result
}

# Existing result rows and their metadata are never replaced by link discovery.
attachment_observe <- function(id, links, diagnostics, observed_at) {
  p <- race_cache_path(id); obj <- read_rds_or(p)
  if (is.null(obj)) stop("Attachment scope requires an existing individual cache: ", id)
  obj$attachment_schema <- 1L; obj$attachments <- links
  obj$attachment_diagnostics <- diagnostics; obj$attachments_observed_at <- observed_at
  atomic_save_rds(obj, p)
  obj
}

collect_attachments <- function(scope, cfg, mode = "dry-run", types = "OR", max_requests = 30L) {
  if (!mode %in% c("dry-run", "fetch", "backfill")) stop("Unknown attachment mode")
  if (!length(types) || any(!types %in% c("OR", "SA"))) stop("Types must be OR and/or SA")
  if (mode == "dry-run") return(attachment_inventory(scope, types))
  if (length(max_requests) != 1L || !is.finite(max_requests) || max_requests < 1 || max_requests != floor(max_requests))
    stop("Positive integer --max-requests required")
  root <- dirname(attachment_manifest_path()); ensure_dir(root)
  lock <- file.path(root, "collector.lock")
  if (!dir.create(lock, showWarnings = FALSE)) stop("Attachment collector locked; see for recovery")
  on.exit(unlink(lock, recursive = TRUE), add = TRUE)
  writeLines(paste(Sys.getpid(), Sys.time()), file.path(lock, "owner.txt"))
  state <- new.env(parent = emptyenv()); state$attempts <- 0L
  state$cap <- max_requests; state$consecutive <- 0L
  m <- attachment_manifest()
  checkpoint <- function() atomic_save_rds(m, attachment_manifest_path())
  for (id in as.character(scope$race_id)) {
    obj <- read_rds_or(race_cache_path(id))
    if (is.null(obj)) stop("Missing race cache: ", id)
    if (!identical(obj$attachment_schema, 1L)) {
      fixture <- path_in("tests", "fixtures", paste0("race_", id, ".html"))
      if (file.exists(fixture)) html <- xml2::read_html(fixture) else {
        if (mode != "backfill") next # Future pass never discovers links via network.
        html <- attachment_request(sprintf(FIS_RESULTS_URL, id), cfg, state, id, "attachment_page")
        if (inherits(html, "error")) next
      }
      a <- parse_attachment_links(if (inherits(html, "xml_document")) html else xml2::read_html(html))
      obj <- attachment_observe(id, a$links, a[c("rejected", "duplicates")], Sys.time())
    }
    links <- obj$attachments
    observed <- obj$attachments_observed_at %||% obj$fetched_at %||% Sys.time()
    # Full observed labels, including unsupported types, remain auditable.
    m$observations[[id]] <- list(links = links, observed_at = observed)
    # Prior associations/documents are retained, but not marked current.
    for (key in names(m$associations)) if (identical(m$associations[[key]]$race_id, id))
      m$associations[[key]]$current <- FALSE
    for (i in seq_len(nrow(links))) {
      url <- links$url[i]; key <- attachment_key(url)
      ak <- paste(id, key, links$label[i], sep = "|")
      m$associations[[ak]] <- list(race_id = id, document_id = key, label = links$label[i],
                                   observed_at = observed, current = TRUE)
    }
    checkpoint()
    wanted <- links[attachment_type(links$label) %in% types, , drop = FALSE]
    wanted <- wanted[!duplicated(wanted$url), , drop = FALSE]
    for (i in seq_len(nrow(wanted))) {
      url <- wanted$url[i]; key <- attachment_key(url)
      if (attachment_cached(m$documents[[key]])) next
      dir <- file.path(root, id); ensure_dir(dir)
      dest <- file.path(dir, paste0(key, ".pdf")); tmp <- paste0(dest, ".part")
      doc <- list(document_id = key, url = url, path = dest, status = "pending",
                  parser_status = "not_parsed", parser_version = NA_character_)
      m$documents[[key]] <- doc; checkpoint()
      got <- tryCatch(attachment_request(url, cfg, state, key, "attachment_pdf", tmp), error = function(e) e)
      if (inherits(got, "error")) {
        doc$status <- "error"; doc$error <- conditionMessage(got)
        m$documents[[key]] <- doc; checkpoint()
        if (file.exists(tmp)) unlink(tmp)
        if (state$attempts >= state$cap || state$consecutive >= 3L ||
            grepl("access/rate limit", doc$error, fixed = TRUE)) stop(got)
        next
      }
      # A pre-existing valid immutable target is reused; corrupt targets are quarantined.
      if (file.exists(dest)) {
        if (!attachment_pdf_valid(dest)) {
          quarantine <- paste0(dest, ".invalid-", format(Sys.time(), "%Y%m%d%H%M%S"))
          if (!file.rename(dest, quarantine)) stop("Cannot quarantine invalid PDF")
        } else {
          if (!identical(unname(tools::md5sum(dest)), unname(tools::md5sum(tmp))))
            stop("Same URL returned changed PDF; preserve .part and investigate: ", key)
          unlink(tmp)
        }
      }
      if (file.exists(tmp) && !file.rename(tmp, dest)) stop("Cannot promote PDF: ", dest)
      doc$status <- "downloaded"; doc$downloaded_at <- Sys.time()
      doc$bytes <- unname(file.info(dest)$size); doc$checksum <- unname(tools::md5sum(dest))
      m$documents[[key]] <- doc; checkpoint()
    }
  }
  invisible(list(attempts = state$attempts, manifest = attachment_manifest_path()))
}

attachments_cli <- function(args, cfg) {
  modes <- intersect(args, c("--dry-run", "--fetch", "--backfill"))
  if (length(modes) > 1L) stop("Choose only one attachment mode")
  mode <- if (length(modes)) substring(modes, 3) else "dry-run"
  value <- function(flag, default) {
    i <- match(flag, args)
    if (is.na(i)) return(default)
    if (i == length(args) || startsWith(args[i + 1], "--")) stop("Value required: ", flag)
    args[i + 1]
  }
  allowed <- c("--dry-run", "--fetch", "--backfill", "--seasons", "--types", "--max-requests", "--inventory")
  if (any(startsWith(args, "--") & !args %in% allowed)) stop("Unknown attachment option")
  seasons <- as.integer(strsplit(value("--seasons", if (mode == "fetch") as.character(current_season()) else
    paste(2019:current_season(), collapse = ",")), ",")[[1]])
  if (anyNA(seasons)) stop("Invalid seasons")
  types <- strsplit(value("--types", if (mode == "fetch") "OR,SA" else "OR"), ",")[[1]]
  cap <- as.numeric(value("--max-requests", "30"))
  scope <- attachment_scope(seasons)
  frozen <- value("--inventory", NULL)
  if (mode == "backfill" && is.null(frozen)) stop("Backfill requires --inventory with frozen offline scope")
  if (!is.null(frozen)) {
    inv <- utils::read.csv(frozen, colClasses = c(race_id = "character"))
    if (!"race_id" %in% names(inv) || anyDuplicated(inv$race_id) || !nrow(inv) ||
        any(!inv$race_id %in% scope$race_id)) stop("Invalid frozen inventory scope")
    scope <- scope[match(inv$race_id, scope$race_id), , drop = FALSE]
  }
  out <- collect_attachments(scope, cfg, mode, types, cap)
  if (mode == "dry-run") {
    print(out, row.names = FALSE)
    cat(sprintf("Pages: %d; discovery ceiling: %d; PDF ceiling: %d; before retries\n",
      nrow(out), sum(out$discovery_requests), sum(out$pdf_requests_ceiling)))
  } else print(out)
  invisible(out)
}


# ---------------------------------------------------------------------------
# Weekly PDF step (isski.R update --pdf)
#
# The result PDFs are the only source of per-jump speed, judges' marks and the
# distance/style/gate/wind split. Pricing never needs them; research and any
# future PDF-derived feature do, and a missing PDF must degrade to "no PDF
# evidence", never to a different model. So this step is bounded, optional and
# can never stop an update.
# ---------------------------------------------------------------------------

# Which completed WC sessions have a validated extraction, per season. Pure
# reporting: reads processed races + the frozen validated table, no network.
pdf_coverage_report <- function(validated_path = NULL, races = NULL, as_of = Sys.Date()) {
  if (is.null(validated_path)) validated_path <- path_in("outputs", "pdf_full", "jumps_validated.csv")
  if (is.null(races)) races <- read_rds_or(path_in("data", "processed", "races.rds"), NULL)
  if (is.null(races) || !nrow(races)) {
    log_msg("pdf coverage: processed races missing; run isski.R build", .level = "WARN")
    return(invisible(NULL))
  }
  scope <- races[races$series == "WC" & races$has_results & !races$cancelled, , drop = FALSE]
  have <- character(0)
  if (file.exists(validated_path)) {
    v <- utils::read.csv(validated_path, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
    if ("race_id" %in% names(v)) have <- unique(as.character(v$race_id))
  } else {
    log_msg("pdf coverage: validated extraction missing; run scripts/or_pdf_full.R", .level = "WARN")
  }
  scope$has_pdf <- as.character(scope$race_id) %in% have
  agg <- do.call(rbind, lapply(sort(unique(scope$season)), function(s) {
    x <- scope[scope$season == s, , drop = FALSE]
    data.frame(season = s, sessions = nrow(x), with_pdf = sum(x$has_pdf),
               share = if (nrow(x)) round(mean(x$has_pdf), 3) else NA_real_)
  }))
  recent <- scope[scope$date >= as_of - 14 & !scope$has_pdf, , drop = FALSE]
  attr(agg, "recent_missing") <- as.character(recent$race_id)
  attr(agg, "recent_from") <- as.character(as_of - 14)
  agg
}

# Download the current season's Official Results attachments for sessions whose
# links the normal fetch already recorded, then report coverage. Returns the
# coverage table (or NULL). Never throws: a PDF failure must not block pricing.
pdf_weekend_step <- function(cfg, cap = 30L, as_of = Sys.Date()) {
  got <- tryCatch({
    scope <- attachment_scope(current_season())
    collect_attachments(scope, cfg, "fetch", "OR", cap)
  }, error = function(e) {
    log_msg("pdf step skipped: ", conditionMessage(e), .level = "WARN")
    NULL
  })
  if (!is.null(got) && !is.null(got$attempts)) log_msg(sprintf("pdf step: %d request(s)", got$attempts))
  tab <- pdf_coverage_report(as_of = as_of)
  if (is.null(tab)) return(invisible(NULL))
  print(tab, row.names = FALSE)
  miss <- attr(tab, "recent_missing")
  if (length(miss))
    cat(sprintf("No validated PDF for %d session(s) since %s: %s\n", length(miss),
                attr(tab, "recent_from"), paste(miss, collapse = ", ")))
  cat("A session without a validated extraction contributes no PDF evidence; the model's default weighting applies.\n")
  invisible(tab)
}
