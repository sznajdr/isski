# scripts/experiment_runner.R — thin bounded experiment runner (batch 1, 2026-11-29).
#
# Usage (repo root):
#   Rscript scripts/experiment_runner.R experiments/batch1.yml
#       fit (2025) + dev (2020-2022, 2026). Confirmation seasons are NOT scored.
#   Rscript scripts/experiment_runner.R experiments/batch1.yml --look confirmation --frozen experiments/batch1_frozen.yml
#       one logged look: frozen variants/params/betas scored on 2023/24 (+ dev for reference).
#
# Protocol: per gender, each variant's grid point is chosen on fit season 2025
# (min fit win_ll + h2h_ll; beta_win / beta_h2h refitted per point on the
# production fit_beta_grid, like blend_backtest). Baseline B0 must reproduce
# outputs/backtest/20261127-1431 blend rows (1e-4) with the config betas, or the
# run stops. Analytic metrics only (race_metrics, n_sims = 0).
# Artifacts go to outputs/experiments/<run_id>.partial/, promoted on success.

args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) stop("usage: experiment_runner.R <spec.yml> [--look confirmation --frozen <file>]", call. = FALSE)
spec_file <- args[1]
look <- if ("--look" %in% args) args[match("--look", args) + 1] else NULL
frozen_file <- if ("--frozen" %in% args) args[match("--frozen", args) + 1] else NULL
if (!is.null(look) && (look != "confirmation" || is.null(frozen_file)))
  stop("--look confirmation requires --frozen <file>", call. = FALSE)

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
t_start <- Sys.time()
cfg <- load_config()
p <- load_processed()
spec <- validate_exp_spec(yaml::read_yaml(spec_file))
vids <- vapply(spec$variants, `[[`, "", "id")
V <- stats::setNames(spec$variants, vids)

ref_dir <- path_in("outputs", "backtest", "20261127-1431")
fit_s <- cfg$backtest$fit_season
dev_seasons <- setdiff(unlist(cfg$backtest$seasons), fit_s)
conf_seasons <- c(2023, 2024)
score_seasons <- sort(c(fit_s, dev_seasons, if (!is.null(look)) conf_seasons))
genders <- unlist(cfg$backtest$genders)
bcfg <- blend_config(cfg$predict$blend)
beta_grid <- bcfg$fit_beta_grid
split_of <- function(s) ifelse(s == fit_s, "fit", ifelse(s %in% conf_seasons, "confirmation", "dev"))

frozen <- NULL
if (!is.null(look)) {
  frozen <- yaml::read_yaml(frozen_file)
  frozen_hash <- unname(tools::md5sum(frozen_file))
  looks_md <- path_in("outputs", "experiments", "LOOKS.md")
  if (file.exists(looks_md) && any(grepl(frozen_hash, readLines(looks_md, warn = FALSE), fixed = TRUE)))
    stop("this frozen set has already had its confirmation look (", frozen_hash, ")", call. = FALSE)
}

# ---------------------------------------------------------------------------
# Provenance
# ---------------------------------------------------------------------------
proc_md5 <- md5_files(list.files(path_in("data", "processed"), pattern = "\\.rds$", full.names = TRUE))
code_md5 <- md5_files(c(list.files("R", pattern = "\\.R$", full.names = TRUE), "scripts/experiment_runner.R"))
spec_md5 <- unname(tools::md5sum(spec_file))
git_head <- tryCatch(system2("git", c("rev-parse", "HEAD"), stdout = TRUE), error = function(e) NA)
git_dirty <- tryCatch(system2("git", c("status", "--porcelain", "--", "R", "scripts/experiment_runner.R", "experiments", "config"),
                              stdout = TRUE), error = function(e) NA)
run_id <- sprintf("%s-%s-%s%s", spec$id, substr(spec_md5, 1, 8), format(t_start, "%Y%m%d-%H%M%S"),
                  if (!is.null(look)) "-look" else "")
dirs <- exp_run_dirs(path_in("outputs", "experiments"), run_id)
log_msg("run ", run_id, " -> ", dirs$partial)
failures <- list()

# ---------------------------------------------------------------------------
# Elo side (shared by every variant), cached on exact hash
# ---------------------------------------------------------------------------
elo_key <- substr(unname(tools::md5sum({
  tf <- tempfile(); writeLines(c(config_hash(cfg[c("elo", "predict", "backtest")]), proc_md5,
                                 code_md5[c("elo.R", "backtest.R", "predict.R", "ratings.R")],
                                 score_seasons), tf); tf })), 1, 12)
elo_cache <- path_in("scratch", "experiments", sprintf("elo_scores_%s.rds", elo_key))
t0 <- Sys.time()
if (file.exists(elo_cache)) {
  scores <- readRDS(elo_cache); log_msg("Elo scores from cache ", basename(elo_cache))
} else {
  scores <- collect_all_scores(p, cfg, seasons = score_seasons)
  ensure_dir(dirname(elo_cache)); saveRDS(scores, elo_cache)
}
t_elo <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
scores$split <- split_of(scores$season)

# ---------------------------------------------------------------------------
# Building blocks
# ---------------------------------------------------------------------------
session_docs <- load_session_docs()
intraday_plan_for <- function(sc, jcfg) {
  jump_intraday_plan(unique(sc[, c("race_id", "date")]), p, jcfg,
                     docs = if (isTRUE(jcfg$intraday_pdf_times %||% TRUE)) session_docs else NULL)
}
replay_means <- function(j, jcfg, sc) {
  dates <- sort(unique(sc$date))
  rows <- list()
  if (isTRUE(jcfg$intraday_cutoff)) {
    plan <- intraday_plan_for(sc, jcfg)
    hook <- function(d, tab, rid) {
      i <- sc$race_id == rid
      par <- jump_params(tab, sc$fis_code[i], sc$hill_type[i][1])
      rows[[length(rows) + 1]] <<- data.frame(race_id = rid, fis_code = sc$fis_code[i],
                                              jump_mean = par$mean, stringsAsFactors = FALSE)
    }
    st <- run_jump_model(j, jcfg, hook = hook, intraday = plan)
    return(list(means = do.call(rbind, rows), run_hits = st$run_hits, intraday = plan))
  }
  hook <- function(d, tab) {
    tr <- sc[sc$date == d, , drop = FALSE]
    for (rid in unique(tr$race_id)) {
      i <- tr$race_id == rid
      par <- jump_params(tab, tr$fis_code[i], tr$hill_type[i][1])
      rows[[length(rows) + 1]] <<- data.frame(race_id = rid, fis_code = tr$fis_code[i],
                                              jump_mean = par$mean, stringsAsFactors = FALSE)
    }
  }
  st <- run_jump_model(j, jcfg, hook = hook, hook_dates = dates)
  m <- do.call(rbind, rows)
  list(means = m, run_hits = st$run_hits)
}

# Per-race blend score vector list + fitted betas + per-race metrics.
score_point <- function(sc, means, prod_col, a, g, perm_seed = NULL, betas = NULL) {
  m <- merge(sc, means, by = c("race_id", "fis_code"), sort = FALSE)
  if (nrow(m) != nrow(sc)) stop("jump-mean merge lost rows", call. = FALSE)
  by <- split(m, m$race_id)
  races <- lapply(names(by), function(rid) {
    d <- by[[rid]]
    ps <- if (is.null(perm_seed)) NULL else perm_seed * 100003 + as.integer(rid)
    bf <- blend_field(d[[prod_col]], d$jump_mean, a, g, ps)
    list(race_id = rid, s = bf$s_blend, rank = d$rank, season = d$season[1], date = d$date[1],
         venue = d$venue[1], n = nrow(d))
  })
  fit <- Filter(function(r) r$season == fit_s, races)
  if (is.null(betas)) {
    ll <- t(vapply(beta_grid, function(b) {
      mm <- vapply(fit, function(r) race_metrics(r$s, r$rank, b, b)[c("win_ll", "h2h_ll")], numeric(2))
      rowMeans(mm)
    }, numeric(2)))
    betas <- c(beta_win = beta_grid[which.min(ll[, 1])], beta_h2h = beta_grid[which.min(ll[, 2])])
  }
  per <- do.call(rbind, lapply(races, function(r) {
    mm <- race_metrics(r$s, r$rank, betas[["beta_win"]], betas[["beta_h2h"]])
    data.frame(race_id = r$race_id, season = r$season, date = r$date, venue = r$venue, n = r$n,
               n_pairs = r$n * (r$n - 1) / 2, win_ll = unname(mm["win_ll"]), h2h_ll = unname(mm["h2h_ll"]),
               stringsAsFactors = FALSE)
  }))
  fitm <- per[per$season == fit_s, ]
  list(per = per, betas = betas, fit_win = mean(fitm$win_ll), fit_h2h = mean(fitm$h2h_ll))
}

# ---------------------------------------------------------------------------
# Main loop: gender x variant x grid point
# ---------------------------------------------------------------------------
chosen <- list(); fit_rows <- list(); per_race <- list(); trig <- list(); timing <- list()
intraday_reports <- list(); intraday_sessions <- list()
for (g in genders) {
  sc <- scores[scores$gender == g, , drop = FALSE]
  prod_col <- c(pred_rating = "s_legacy", composite = "s_composite",
                elo_race = "s_elo_race")[[per_gender(cfg$predict$coherent$score, g)]]
  a0 <- per_gender(bcfg$a, g)
  jcfg0 <- jump_config(cfg$jump, gender = g)
  # B0 = production as judged in the gate reference (20261127-1431): batch-1
  # mechanisms off, whatever the current config says. Variants add them back.
  jcfg0$run_gamma <- 1; jcfg0$cat_offset <- NULL; jcfg0$intraday_cutoff <- FALSE
  dates <- sort(unique(sc$date))
  j <- jump_rows_for(p, g, jcfg0, as_of = max(dates) + 1, start = jump_window_start(min(dates), jcfg0))
  j <- jump_flag_missed_finals(j)
  log_msg(sprintf("%s: %d jump rows, %d flagged missed finals", g, nrow(j), sum(j$mf_flag)))
  # affected = race has any same-day session of an intraday type (whatever the
  # rule then does with it); per-rule inclusion counts go to intraday_rules.csv
  for (pdf in c(TRUE, FALSE)) {
    pl <- intraday_plan_for(sc, utils::modifyList(jcfg0, list(intraday_pdf_times = pdf)))
    rp <- pl$report; rp$gender <- g; rp$rule <- if (pdf) "html_then_pdf" else "html_only"
    intraday_reports[[paste(g, pdf)]] <- rp
    ss <- pl$sessions
    if (nrow(ss)) { ss$gender <- g; ss$rule <- rp$rule[1]; intraday_sessions[[paste(g, pdf)]] <- ss }
  }
  base_means <- NULL

  run_ids <- if (is.null(frozen)) vids else unique(c("B0", vapply(Filter(function(x) x$gender == g, frozen$variants), `[[`, "", "id")))
  for (vid in run_ids) {
    v <- V[[vid]]
    tv <- Sys.time()
    res <- tryCatch({
      if (!is.null(frozen) && vid != "B0") {
        fz <- Filter(function(x) x$gender == g && x$id == vid, frozen$variants)[[1]]
        pts <- as.data.frame(fz$point %||% list(), stringsAsFactors = FALSE)
        if (!ncol(pts)) pts <- data.frame(row.names = 1L)
        fixed_betas <- c(beta_win = fz$beta_win, beta_h2h = fz$beta_h2h)
        nul <- fz$control
      } else {
        fixed_betas <- NULL
        nul <- v$control
        pts <- if (!is.null(nul)) {
          if (nul$kind == "run_random") as.data.frame(chosen[[paste(g, nul$of)]]$point)
          else exp_grid_points(V[[nul$of]]$grid, g)
        } else exp_grid_points(v$grid, g)
      }
      cand <- list()
      for (k in seq_len(max(1, nrow(pts)))) {
        point <- if (ncol(pts)) as.list(pts[k, , drop = FALSE]) else list()
        ap <- exp_apply_point(point, jcfg0, a0)
        perm <- NULL
        if (!is.null(nul) && nul$kind == "run_random") {
          rate <- chosen[[paste(g, nul$of)]]$trigger_rate %||% nul$rate
          ap$jcfg$run_null <- list(rate = rate, seed = nul$seed %||% 1)
        }
        if (!is.null(nul) && nul$kind == "perm_disagreement") perm <- nul$seed %||% 1
        hits <- NULL
        if (exp_needs_replay(point) || is.null(base_means)) {
          rp <- replay_means(j, ap$jcfg, sc)
          means <- rp$means; hits <- rp$run_hits
          if (!exp_needs_replay(point) && is.null(base_means)) base_means <- means
        } else means <- base_means
        sp <- score_point(sc, means, prod_col, ap$a, ap$g, perm, fixed_betas)
        cand[[k]] <- list(point = point, sp = sp, hits = hits)
        fit_rows[[length(fit_rows) + 1]] <- data.frame(gender = g, variant = vid,
          params = if (length(point)) paste(names(point), unlist(point), sep = "=", collapse = ";") else "",
          beta_win = sp$betas[["beta_win"]], beta_h2h = sp$betas[["beta_h2h"]],
          fit_win_ll = sp$fit_win, fit_h2h_ll = sp$fit_h2h, fit_total = sp$fit_win + sp$fit_h2h,
          trigger_rate = if (is.null(hits)) NA else hits[["hits"]] / hits[["rows"]], stringsAsFactors = FALSE)
      }
      best <- cand[[which.min(vapply(cand, function(c) c$sp$fit_win + c$sp$fit_h2h, 0))]]
      best
    }, error = function(e) e)
    if (inherits(res, "error")) {
      failures[[length(failures) + 1]] <- data.frame(gender = g, variant = vid, error = conditionMessage(res))
      log_msg(sprintf("%s %s FAILED: %s", g, vid, conditionMessage(res)), .level = "ERROR")
      if (vid == "B0") stop("baseline failed: ", conditionMessage(res), call. = FALSE)
      next
    }
    tr <- if (is.null(res$hits)) NA else res$hits[["hits"]] / res$hits[["rows"]]
    chosen[[paste(g, vid)]] <- list(point = res$point, betas = res$sp$betas, trigger_rate = tr)
    pr <- res$sp$per; pr$gender <- g; pr$variant <- vid
    per_race[[paste(g, vid)]] <- pr
    if (!is.na(tr)) trig[[length(trig) + 1]] <- data.frame(gender = g, variant = vid, trigger_rate = tr)
    timing[[paste(g, vid)]] <- as.numeric(difftime(Sys.time(), tv, units = "secs"))
    log_msg(sprintf("%s %-4s chosen %s betas %.2f/%.2f fit total %.4f (%.0fs)", g, vid,
                    if (length(res$point)) paste(names(res$point), unlist(res$point), sep = "=", collapse = ";") else "-",
                    res$sp$betas[["beta_win"]], res$sp$betas[["beta_h2h"]],
                    res$sp$fit_win + res$sp$fit_h2h, timing[[paste(g, vid)]]))

    # ---- baseline reproduction gate ----
    if (vid == "B0") {
      want <- c(beta_win = per_gender(bcfg$beta_win, g), beta_h2h = per_gender(bcfg$beta_h2h, g))
      if (any(abs(res$sp$betas - want) > 1e-9))
        stop(sprintf("GATE: %s refitted betas %s != config %s", g, paste(res$sp$betas, collapse = "/"),
                     paste(want, collapse = "/")), call. = FALSE)
      ref <- utils::read.csv(file.path(ref_dir, "summary.csv"), stringsAsFactors = FALSE)
      ref <- ref[ref$model == "blend" & ref$gender == g, ]
      for (s in ref$season) {
        x <- pr[pr$season == s, ]
        r <- ref[ref$season == s, ]
        if (nrow(x) != r$races || abs(mean(x$win_ll) - r$win_ll) > 1e-4 || abs(mean(x$h2h_ll) - r$h2h_ll) > 1e-4)
          stop(sprintf("GATE: %s %d baseline %.5f/%.5f (%d races) vs reference %.4f/%.4f (%d)", g, s,
                       mean(x$win_ll), mean(x$h2h_ll), nrow(x), r$win_ll, r$h2h_ll, r$races), call. = FALSE)
      }
      log_msg(sprintf("GATE passed for %s: baseline reproduces 20261127-1431 blend rows", g))
    }
  }
}

# ---------------------------------------------------------------------------
# Paired evidence vs B0
# ---------------------------------------------------------------------------
pr_all <- do.call(rbind, per_race)
pr_all$split <- split_of(pr_all$season)
pr_all$weekend <- weekend_key(pr_all$venue, pr_all$date)
base <- pr_all[pr_all$variant == "B0", c("gender", "race_id", "win_ll", "h2h_ll")]
names(base)[3:4] <- c("base_win_ll", "base_h2h_ll")
pr_all <- merge(pr_all, base, by = c("gender", "race_id"), sort = FALSE)
pr_all$d_win <- pr_all$win_ll - pr_all$base_win_ll
pr_all$d_h2h <- pr_all$h2h_ll - pr_all$base_h2h_ll
irep <- do.call(rbind, intraday_reports)
aff_key <- with(irep[irep$rule == "html_then_pdf" & irep$n_candidates > 0, ], paste(gender, race_id))
pr_all$affected <- paste(pr_all$gender, pr_all$race_id) %in% aff_key
inc_key <- with(irep[irep$rule == "html_then_pdf" & irep$n_included > 0, ], paste(gender, race_id))
pr_all$intraday_included <- paste(pr_all$gender, pr_all$race_id) %in% inc_key
pr_all <- pr_all[order(pr_all$variant, pr_all$gender, pr_all$date, pr_all$race_id), ]
for (vid in unique(pr_all$variant)) {
  x <- pr_all[pr_all$variant == vid, ]
  utils::write.csv(x, file.path(dirs$partial, sprintf("per_race_%s.csv", vid)), row.names = FALSE)
}

block <- function(x, prefix) {
  w <- paired_stats(x$d_win, x$weekend); h <- paired_stats(x$d_h2h, x$weekend)
  out <- data.frame(n_races = w[["n"]], n_weekends = w[["n_clusters"]], n_pairs = sum(x$n_pairs),
                    d_win = w[["mean"]], se_win = w[["se"]], se_win_cl = w[["se_cluster"]],
                    d_h2h = h[["mean"]], se_h2h = h[["se"]], se_h2h_cl = h[["se_cluster"]])
  names(out) <- paste0(prefix, "_", names(out))
  out
}
summ <- list()
for (g in genders) for (vid in unique(pr_all$variant[pr_all$gender == g])) {
  x <- pr_all[pr_all$variant == vid & pr_all$gender == g, ]
  ch <- chosen[[paste(g, vid)]]
  dv <- x[x$split == "dev", ]
  row <- data.frame(gender = g, variant = vid, family = V[[vid]]$family,
                    params = if (length(ch$point)) paste(names(ch$point), unlist(ch$point), sep = "=", collapse = ";") else "",
                    beta_win = ch$betas[["beta_win"]], beta_h2h = ch$betas[["beta_h2h"]],
                    trigger_rate = ch$trigger_rate, stringsAsFactors = FALSE)
  row <- cbind(row, block(x[x$split == "fit", ], "fit"), block(dv, "dev"),
               block(dv[dv$affected, ], "devaff"))
  for (s in dev_seasons) {
    xs <- dv[dv$season == s, ]
    row[[paste0("dev", s, "_d_win")]] <- mean(xs$d_win); row[[paste0("dev", s, "_d_h2h")]] <- mean(xs$d_h2h)
  }
  # dominance: largest single race / venue share of the summed dev total delta
  tot <- dv$d_win + dv$d_h2h
  row$dev_max_race_share <- if (sum(tot) != 0) max(abs(tot)) / abs(sum(tot)) else NA
  vt <- tapply(tot, dv$venue, sum)
  row$dev_top_venue <- if (length(vt)) names(vt)[which.max(abs(vt))] else NA
  row$dev_top_venue_share <- if (sum(tot) != 0) max(abs(vt)) / abs(sum(tot)) else NA
  sim <- V[[vid]]$simpler
  if (!is.null(sim) && sim %in% pr_all$variant) {
    y <- pr_all[pr_all$variant == sim & pr_all$gender == g & pr_all$split == "dev", ]
    y <- y[match(dv$race_id, y$race_id), ]
    row$vs_simpler <- sim
    row$vs_simpler_d_win <- mean(dv$win_ll - y$win_ll); row$vs_simpler_d_h2h <- mean(dv$h2h_ll - y$h2h_ll)
    # full paired evidence vs the simpler variant (overall dev, affected dev, per dev season)
    ys <- pr_all[pr_all$variant == sim & pr_all$gender == g, ]
    ys <- ys[match(x$race_id, ys$race_id), ]
    vs <- x; vs$d_win <- x$win_ll - ys$win_ll; vs$d_h2h <- x$h2h_ll - ys$h2h_ll
    vd <- vs[vs$split == "dev", ]
    row <- cbind(row, block(vd, "vsdev"), block(vd[vd$affected, ], "vsaff"),
                 block(vs[vs$split == "fit", ], "vsfit"))
    for (s in dev_seasons) {
      xs <- vd[vd$season == s, ]
      row[[paste0("vs", s, "_d_win")]] <- mean(xs$d_win); row[[paste0("vs", s, "_d_h2h")]] <- mean(xs$d_h2h)
      xa <- xs[xs$affected, ]
      row[[paste0("vsaff", s, "_n")]] <- nrow(xa)
      row[[paste0("vsaff", s, "_d_win")]] <- if (nrow(xa)) mean(xa$d_win) else NA
      row[[paste0("vsaff", s, "_d_h2h")]] <- if (nrow(xa)) mean(xa$d_h2h) else NA
    }
  }
  if (!is.null(look)) row <- cbind(row, block(x[x$split == "confirmation", ], "conf"))
  row$dev_survivor <- vid != "B0" && is.null(V[[vid]]$control) && is_dev_survivor(row$dev_d_win, row$dev_d_h2h)
  summ[[length(summ) + 1]] <- row
}
rbf <- rbind_fill(summ)
for (g in genders) {
  s <- rbf[rbf$gender == g, ]
  s <- s[order(s$dev_d_win + s$dev_d_h2h), ]
  num <- vapply(s, is.numeric, TRUE)
  s[num] <- lapply(s[num], round, 5)
  utils::write.csv(s, file.path(dirs$partial, sprintf("summary_%s.csv", g)), row.names = FALSE)
}
utils::write.csv(do.call(rbind, fit_rows), file.path(dirs$partial, "fit_grid.csv"), row.names = FALSE)
utils::write.csv(irep, file.path(dirs$partial, "intraday_targets.csv"), row.names = FALSE)
if (length(intraday_sessions)) {
  iss <- do.call(rbind, intraday_sessions)
  utils::write.csv(iss, file.path(dirs$partial, "intraday_sessions.csv"), row.names = FALSE)
  rules <- stats::aggregate(list(n = iss$reason), by = list(gender = iss$gender, rule = iss$rule, reason = iss$reason,
                                                             time_source = iss$time_source), FUN = length)
  utils::write.csv(rules, file.path(dirs$partial, "intraday_rules.csv"), row.names = FALSE)
}
if (length(trig)) utils::write.csv(do.call(rbind, trig), file.path(dirs$partial, "E1_trigger_rate.csv"), row.names = FALSE)
utils::write.csv(if (length(failures)) do.call(rbind, failures) else data.frame(gender = character(), variant = character(), error = character()),
                 file.path(dirs$partial, "failures.csv"), row.names = FALSE)
# exclusions: WC races in scored seasons not evaluated (field < min_field etc.)
allwc <- p$races[p$races$category == "World Cup" & !p$races$is_qual & p$races$season %in% score_seasons &
                   p$races$gender %in% genders, c("race_id", "gender", "season", "has_results", "cancelled", "n_ranked")]
allwc$reason <- ifelse(allwc$cancelled, "cancelled", ifelse(!allwc$has_results, "no results",
                  ifelse(allwc$n_ranked < (cfg$backtest$min_field %||% 20), "field < min_field", "")))
utils::write.csv(allwc[nzchar(allwc$reason), ], file.path(dirs$partial, "exclusions.csv"), row.names = FALSE)

file.copy(spec_file, file.path(dirs$partial, basename(spec_file)))
if (!is.null(frozen_file)) file.copy(frozen_file, file.path(dirs$partial, basename(frozen_file)))
chosen_out <- lapply(names(chosen), function(k) {
  kk <- strsplit(k, " ")[[1]]
  c(list(gender = kk[1], id = kk[2]), list(point = chosen[[k]]$point,
       beta_win = unname(chosen[[k]]$betas[["beta_win"]]), beta_h2h = unname(chosen[[k]]$betas[["beta_h2h"]])))
})
manifest <- list(run_id = run_id, mode = if (is.null(look)) "fit+dev" else "confirmation look",
                 created = format(t_start, "%Y-%m-%d %H:%M:%S %Z"),
                 finished = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
                 spec = spec_file, spec_md5 = spec_md5, frozen = frozen_file,
                 frozen_md5 = if (!is.null(frozen_file)) frozen_hash else NULL,
                 seasons = list(fit = fit_s, dev = dev_seasons, scored = score_seasons),
                 git_head = git_head, git_dirty_scoped = git_dirty,
                 config_hash = config_hash(cfg[c("elo", "predict", "backtest", "jump")]),
                 processed_md5 = as.list(proc_md5), code_md5 = as.list(code_md5),
                 elo_cache = basename(elo_cache), r_version = R.version.string,
                 platform = R.version$platform, seeds = "jump_sim unused; nulls use spec seeds",
                 timing_secs = c(list(elo = t_elo), timing), chosen = chosen_out,
                 screen = "dev survivor = pooled dev mean d_win < 0 AND d_h2h < 0 vs B0 (point estimates, pre-registered 2026-11-29)")
yaml::write_yaml(manifest, file.path(dirs$partial, "manifest.yml"))
final <- exp_promote(dirs)
if (!is.null(look)) {
  if (!file.exists(looks_md)) writeLines(c("# Confirmation looks (append-only)", "",
    "2023/24 were previously viewed in diagnostics (2026-11-28): a look is 'consistent/inconsistent', not confirmation.", "",
    "| date | git head | frozen file | frozen md5 | run |", "|---|---|---|---|---|"), looks_md)
  cat(sprintf("| %s | %s | %s | %s | %s |\n", format(Sys.time(), "%Y-%m-%d %H:%M"), substr(git_head, 1, 7),
              frozen_file, frozen_hash, run_id), file = looks_md, append = TRUE)
}
log_msg("done: ", final)
for (g in genders) {
  cat("\n==", g, "(dev deltas vs B0; negative = better)\n")
  s <- utils::read.csv(file.path(final, sprintf("summary_%s.csv", g)))
  print(s[, intersect(c("variant", "params", "dev_d_win", "dev_se_win", "dev_d_h2h", "dev_se_h2h",
                        "conf_d_win", "conf_d_h2h", "dev_survivor"), names(s))], row.names = FALSE)
  if ("vsdev_d_win" %in% names(s)) {
    cat("-- vs simpler (dev / affected dev)\n")
    print(s[!is.na(s$vs_simpler), intersect(c("variant", "vs_simpler", "vsdev_n_races", "vsdev_d_win", "vsdev_se_win_cl",
      "vsdev_d_h2h", "vsdev_se_h2h_cl", "vsaff_n_races", "vsaff_d_win", "vsaff_se_win_cl", "vsaff_d_h2h", "vsaff_se_h2h_cl"),
      names(s))], row.names = FALSE)
  }
}
