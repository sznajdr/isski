# Turn cached FIS calendar + race pages into tidy processed tables:
#   data/processed/races.rds     one row per individual race (incl. qualifications)
#   data/processed/results.rds   one row per athlete x race (ranked and DSQ/DNS rows)
#   data/processed/athletes.rds  one row per fis_code (latest name/nation, gender)

CATEGORY_LABELS <- c(
  WC = "World Cup", WSC = "World Championships", SFWC = "FIS Ski-Flying World Championships",
  OWG = "Olympic Winter Games", GP = "Grand Prix", COC = "Continental Cup", FC = "FIS Cup",
  # Women's second tier became the Intercontinental Cup; same level as men's COC.
  ICOC = "Continental Cup",
  FESA = "Alpen Cup", WJC = "FIS Junior World Ski Championships"
)
QUAL_CODES <- c("QUA", "WQUA", "WCQ", "WSCQUA", "FQUA", "EQUA")

# ---------------------------------------------------------------------------
# Venues and hills
# ---------------------------------------------------------------------------

load_venue_aliases <- function(file = path_in("config", "venues.csv")) {
  if (!file.exists(file)) return(data.frame(pattern = character(), venue = character()))
  utils::read.csv(file, stringsAsFactors = FALSE, comment.char = "#", strip.white = TRUE)
}

# Canonical venue name: alias table (regex on normalised place) first, else the
# first word of the place, title-cased ("Garmisch-Partenkirschen" -> "Garmisch").
venue_key <- function(place, aliases = load_venue_aliases()) {
  p <- normalize_place(place)
  out <- rep(NA_character_, length(p))
  for (i in seq_len(nrow(aliases))) {
    hit <- is.na(out) & grepl(aliases$pattern[i], p, perl = TRUE)
    out[hit] <- aliases$venue[i]
  }
  first <- sub(" .*$", "", p)
  first <- paste0(toupper(substr(first, 1, 1)), substr(first, 2, nchar(first)))
  out[is.na(out)] <- first[is.na(out)]
  out[!nzchar(p)] <- NA_character_
  out
}

hill_type_of <- function(text) {
  t <- tolower(text %||% "")
  ifelse(grepl("flying", t), "Flying",
    ifelse(grepl("large", t), "Large",
      ifelse(grepl("normal", t), "Normal",
        ifelse(grepl("medium|small", t), "Other", NA_character_))))
}

load_hills <- function(file = path_in("config", "hills.csv")) {
  if (!file.exists(file)) return(data.frame(venue = character(), hill_type = character(), hill_size = integer()))
  utils::read.csv(file, stringsAsFactors = FALSE, comment.char = "#", strip.white = TRUE)
}

lookup_hill_size <- function(venue, hill_type, hills = load_hills()) {
  key <- paste(venue, hill_type)
  hk <- paste(hills$venue, hills$hill_type)
  as.integer(hills$hill_size[match(key, hk)])
}

# ---------------------------------------------------------------------------
# Build processed tables
# ---------------------------------------------------------------------------

build_races_table <- function(calendar) {
  cal <- calendar
  cal$date <- as.Date(cal$date)
  ind <- is_individual_competition(cal$competition) & cal$gender %in% c("M", "W")
  cal <- cal[ind, , drop = FALSE]
  is_qual <- grepl("qualification", tolower(cal$competition)) | cal$category %in% QUAL_CODES
  series <- ifelse(cal$category %in% QUAL_CODES, cal$event_category, cal$category)
  label <- unname(CATEGORY_LABELS[series])
  label[is.na(label)] <- series[is.na(label)]
  hills <- load_hills()
  aliases <- load_venue_aliases()
  venue <- venue_key(cal$place, aliases)
  ht <- hill_type_of(cal$competition)
  data.frame(
    race_id = as.character(cal$race_id),
    season = as.integer(cal$season),
    date = cal$date,
    time = cal$time %||% NA_character_,
    place = cal$place,
    venue = venue,
    gender = cal$gender,
    series = series,
    is_qual = is_qual,
    category = ifelse(is_qual, "Qualification", label),
    competition = cal$competition,
    hill_type = ht,
    hill_size = lookup_hill_size(venue, ht, hills),
    cancelled = cal$cancelled %in% TRUE,
    event_id = cal$event_id,
    stringsAsFactors = FALSE
  )
}

load_cached_races <- function(race_ids) {
  out <- vector("list", length(race_ids))
  metas <- vector("list", length(race_ids))
  for (i in seq_along(race_ids)) {
    obj <- read_rds_or(race_cache_path(race_ids[i]))
    if (is.null(obj)) next
    # classify again: caches written before page_type existed may hold a start list
    r <- classify_startlist(obj$results, obj$meta$page_type %||% NA_character_)
    if (!"start_order" %in% names(r)) r$start_order <- rep(NA_integer_, nrow(r))
    out[[i]] <- r
    metas[[i]] <- data.frame(race_id = race_ids[i], page_kind = obj$meta$kind %||% NA_character_,
                             page_date = as.Date(obj$meta$date %||% NA), stringsAsFactors = FALSE)
  }
  list(results = do.call(rbind, out[!vapply(out, is.null, TRUE)]),
       meta = do.call(rbind, metas[!vapply(metas, is.null, TRUE)]))
}

build_processed <- function(cfg, offline = TRUE, save = TRUE) {
  calendar <- fetch_calendar(cfg, offline = offline)
  if (is.null(calendar)) stop("No cached calendar. Run `Rscript isski.R fetch` first.", call. = FALSE)
  races <- build_races_table(calendar)
  cached <- load_cached_races(races$race_id)
  res <- cached$results
  if (is.null(res) || !nrow(res)) stop("No cached race results. Run `Rscript isski.R fetch`.", call. = FALSE)

  # HS from page header when present (older pages), else hills.csv
  if (!is.null(cached$meta)) {
    m <- cached$meta
    hs_page <- suppressWarnings(as.integer(sub(".*HS ?([0-9]{2,3}).*", "\\1", m$page_kind)))
    hs_page[!grepl("HS ?[0-9]", m$page_kind)] <- NA
    idx <- match(races$race_id, m$race_id)
    from_page <- hs_page[idx]
    races$hill_size <- ifelse(!is.na(from_page), from_page, races$hill_size)
  }
  n_ranked <- tapply(!is.na(res$rank), res$race_id, sum)
  races$n_ranked <- as.integer(n_ranked[races$race_id])
  races$n_ranked[is.na(races$n_ranked)] <- 0L
  # has_results = at least one ranked row. Start-list rows (status START, rank NA)
  # are kept in results (names/codes of the field) but never count as results.
  races$has_results <- races$n_ranked > 0
  n_start <- tapply(res$status %in% "START", res$race_id, sum)
  races$n_start <- as.integer(n_start[races$race_id])
  races$n_start[is.na(races$n_start)] <- 0L

  res <- res[res$race_id %in% races$race_id, , drop = FALSE]
  res$fis_code <- as.character(res$fis_code)
  res <- res[!is.na(res$fis_code) & nzchar(res$fis_code), , drop = FALSE]
  res <- merge(res, races[, c("race_id", "date", "gender")], by = "race_id", all.x = TRUE, sort = FALSE)
  res <- res[order(res$date, res$race_id, res$rank, method = "radix"), , drop = FALSE]
  rownames(res) <- NULL

  ath <- res[order(res$date, method = "radix", decreasing = TRUE), , drop = FALSE]
  ath <- ath[!duplicated(ath$fis_code), c("fis_code", "name", "nation", "birth_year", "gender", "competitor_id")]
  cnt <- table(res$fis_code[!is.na(res$rank)])
  ath$n_ranked <- as.integer(cnt[ath$fis_code]); ath$n_ranked[is.na(ath$n_ranked)] <- 0L
  last <- tapply(res$date, res$fis_code, max)
  ath$last_date <- as.Date(last[ath$fis_code], origin = "1970-01-01")
  ath$name_norm <- normalize_name(ath$name)
  rownames(ath) <- NULL

  miss_hs <- races$has_results & is.na(races$hill_size) & races$hill_type %in% c("Normal", "Large", "Flying")
  if (any(miss_hs)) {
    u <- unique(races[miss_hs, c("venue", "hill_type")])
    log_msg(sprintf("hill_size missing for %d races (%d venue/hill pairs). Add to config/hills.csv: %s",
                    sum(miss_hs), nrow(u), paste(u$venue, u$hill_type, collapse = "; ")), .level = "WARN")
  }
  miss_ht <- races$has_results & is.na(races$hill_type)
  if (any(miss_ht)) log_msg(sprintf("hill_type unknown for %d races", sum(miss_ht)), .level = "WARN")

  out <- list(races = races, results = res, athletes = ath)
  if (save) {
    for (n in names(out)) atomic_save_rds(out[[n]], path_in("data", "processed", paste0(n, ".rds")))
    log_msg(sprintf("processed: %d races (%d with results), %d result rows, %d athletes",
                    nrow(races), sum(races$has_results), nrow(res), nrow(ath)))
  }
  invisible(out)
}

load_processed <- function() {
  f <- function(n) {
    p <- path_in("data", "processed", paste0(n, ".rds"))
    if (!file.exists(p)) stop("Missing ", p, ". Run `Rscript isski.R build`.", call. = FALSE)
    readRDS(p)
  }
  list(races = f("races"), results = f("results"), athletes = f("athletes"))
}

# Rows the rating engine consumes: ranked results of individual, non-cancelled races
# for one gender, with category/qual/hill attributes attached.
elo_input <- function(processed, gender) {
  r <- processed$races
  r <- r[r$gender == gender & !r$cancelled & r$has_results, , drop = FALSE]
  x <- processed$results
  x <- x[x$race_id %in% r$race_id & !is.na(x$rank), c("race_id", "fis_code", "name", "rank", "dist2"), drop = FALSE]
  # A race "has a final" when anyone jumped a 2nd round; then a ranked athlete
  # without a real 2nd-round jump did not qualify for the final (nq). A real jump
  # means round-2 POINTS: old pages write dist2 = 0.0 (not NA) for athletes who
  # never jumped round 2 (measured 2026-11-27 in seasons 2019-2022), so dist2
  # presence alone would misclassify them. In 480 of 481 such 2023+ races the
  # finalists are exactly ranks 1..k.
  has_final <- tapply(x$dist2 > 0, x$race_id, any)
  has_final[is.na(has_final)] <- FALSE
  x$has_final <- unname(has_final[x$race_id])
  x$nq <- x$has_final & !(x$dist2 > 0)
  x$nq[is.na(x$nq)] <- FALSE
  x$dist2 <- NULL
  x <- merge(x, r[, c("race_id", "date", "venue", "category", "is_qual", "hill_type")], by = "race_id", sort = FALSE)
  x$has_final[x$is_qual] <- FALSE
  x$nq[x$is_qual] <- FALSE
  x$hill_type[is.na(x$hill_type)] <- "Other"
  x[order(x$date, x$race_id, x$rank, method = "radix"), , drop = FALSE]
}
