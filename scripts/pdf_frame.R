# scripts/pdf_frame.R — card-faithful research fields for the PDF diagnostics (batch 3).
#
# One row per ranked finisher per WC race, both genders, seasons 2019-2027, with
# the jump state built by the PRODUCTION function jump_card_state for that race
# (not a multi-target replay). This is the baseline the PDF diagnostics measure
# against: scripts/batch2_live_reference.R proved the old multi-target replay
# differs from the live card by the jump-history window and same-day session
# order (docs/_20261201_speed.md section 1.2).
#
# Outputs (per-race CSVs: the Windows R bulk-rbind crash pattern is avoided):
#   <out>/field_<race_id>.csv    athletes, Elo, jump state, blend, ref metrics
#   <out>/jumps_z.csv            realized within-round z (the model's own z) for
#                                every race/round/athlete in the window
#   <out>/meta.csv               config hashes + the production constants used
#   <out>/timing.csv             measured cost
#   <out>/REFERENCE_COMPLETE
#
# No model, config or card is changed. Usage from the repo root:
#   Rscript scripts/pdf_frame.R <new-output-dir> M|W
source('R/utils.R'); for (f in list.files('R', full.names = TRUE)) source(f)

args <- commandArgs(TRUE)
stopifnot(length(args) >= 2L, !dir.exists(args[1]))          # never mix artifacts
out <- args[1]; gender <- args[2]
stopifnot(gender %in% c('M', 'W'))
# Optional third argument, smoke/parity runs only: a race count ("3") or an
# explicit comma-separated race list ("5550,7571"). Omitted -> every race.
only <- if (length(args) >= 3L) args[3] else NULL
dir.create(out, recursive = TRUE)

p <- load_processed(); cfg <- load_config()
jcfg <- jump_config(cfg$jump, gender = gender)
bc <- blend_config(cfg$predict$blend)
a <- per_gender(bc$a, gender); bw <- per_gender(bc$beta_win, gender); bh <- per_gender(bc$beta_h2h, gender)
prod_col <- c(pred_rating = 's_legacy', composite = 's_composite',
              elo_race = 's_elo_race')[[per_gender(cfg$predict$coherent$score, gender)]]
seasons <- sort(unique(p$races$season[p$races$gender == gender &
  p$races$category == 'World Cup' & p$races$has_results & !p$races$is_qual]))
seasons <- seasons[seasons >= 2019]

s <- collect_all_scores(p, cfg, genders = gender, seasons = seasons)
s <- s[order(s$date, s$race_id, method = 'radix'), , drop = FALSE]
ids <- unique(as.character(s$race_id))
if (!is.null(only)) ids <- if (grepl('^[0-9]+$', only)) head(ids, as.integer(only)) else
  intersect(strsplit(only, ',')[[1]], ids)
cat(sprintf('pdf_frame %s: %d races, %d athlete-race rows, seasons %s\n',
            gender, length(ids), nrow(s), paste(range(s$season), collapse = '-')))
write.csv(data.frame(season = seasons, n_races = table(s$season)[as.character(seasons)],
                     row.names = NULL), file.path(out, sprintf('scope_%s.csv', gender)), row.names = FALSE)

start <- proc.time()[3]
for (k in seq_along(ids)) {
  id <- ids[k]
  d <- s[s$race_id == id, , drop = FALSE]
  card <- list(race_id = id, gender = gender, date = as.Date(d$date[1]), hill_type = d$hill_type[1])
  # Production jump state for this card, same call the live card makes.
  cs <- jump_card_state(card, p, jcfg)
  par <- jump_params(cs$tab, d$fis_code, card$hill_type)
  d$jump_mu <- par$mu; d$jump_form <- par$form; d$jump_hill <- par$hill
  d$jump_mean <- par$mean; d$jump_sigma <- par$sigma; d$jump_rated <- par$rated
  mi <- match(d$fis_code, cs$tab$fis_code)
  d$n_mu <- ifelse(is.na(mi), 0L, cs$tab$n_mu[mi])
  d$n_sigma <- ifelse(is.na(mi), 0L, cs$tab$n_sigma[mi])
  b <- blend_field(d[[prod_col]], d$jump_mean, a)
  d$z_prod <- b$z_prod; d$z_jump <- b$z_jump; d$s_blend <- b$s_blend
  d$pwin <- pl_win_prob(bw * d$s_blend)
  info <- cs$info
  inc <- if (isTRUE(info$applied)) info$included else list()
  d$intraday_applied <- isTRUE(info$applied)
  d$qual_ids <- if (length(inc)) paste(vapply(inc, function(e) as.character(e$race_id), ''), collapse = ';') else ''
  mm <- race_metrics(d$s_blend, d$rank, bw, bh)
  d$ref_win_ll <- unname(mm['win_ll']); d$ref_h2h_ll <- unname(mm['h2h_ll'])
  d$a <- a; d$beta_win <- bw; d$beta_h2h <- bh; d$prod_col <- prod_col
  stopifnot(!anyDuplicated(d$fis_code))
  write.csv(d, file.path(out, paste0('field_', id, '.csv')), row.names = FALSE)
  rm(d, cs, par, b, mm); if (k %% 25L == 0L) { invisible(gc()); cat(sprintf('  %d/%d races, %.0f s\n', k, length(ids), proc.time()[3] - start)) }
}

# Realized within-round z: exactly what run_jump_model feeds the state.
j <- jump_rows_for(p, gender, jcfg, as_of = max(s$date) + 1,
                   start = jump_window_start(min(s$date), jcfg))
write.csv(j[, c('race_id', 'fis_code', 'round', 'date', 'venue', 'category', 'is_qual', 'hill_type', 'pts', 'z')],
          file.path(out, 'jumps_z.csv'), row.names = FALSE)

jump_hash <- paste(names(jcfg), vapply(jcfg, function(z) paste(format(z), collapse = ','), ''),
                   sep = '=', collapse = ';')
write.csv(data.frame(key = c('created', 'gender', 'seasons', 'a', 'beta_win', 'beta_h2h', 'prod_col',
                             'config_hash', 'intraday_cutoff', 'jump_config'),
                     value = c(format(Sys.time()), gender, paste(range(seasons), collapse = '-'),
                               a, bw, bh, prod_col,
                               config_hash(cfg[c('elo', 'predict', 'backtest', 'jump')]),
                               isTRUE(jcfg$intraday_cutoff), jump_hash)),
          file.path(out, 'meta.csv'), row.names = FALSE)
write.csv(data.frame(n_races = length(ids), elapsed_sec = proc.time()[3] - start),
          file.path(out, 'timing.csv'), row.names = FALSE)
writeLines(as.character(length(ids)), file.path(out, 'REFERENCE_COMPLETE'))
cat(sprintf('pdf_frame %s: done in %.0f s\n', gender, proc.time()[3] - start))
