# scripts/diagnostics_battery.R — Tier-1 diagnostic battery (offline, 2026-11-28 session).
#
# Runs D1-D5 on scratch/diagnostics/frame.rds (built + sanity-gated by
# scripts/diagnostics_frame.R) and the saved per-gender jump rows. Every
# aggregate reports the dev/confirmation split and both genders; uncertainty is
# a paired/race-clustered SE over races (equal race weight, the repo's backtest
# convention) — never athlete pairs.
#
# D1 cutoff & weekend info value: Sunday races with a Saturday WC race —
#   production (Saturday jumps in) vs a Friday-only state (hook at Saturday:
#   mu/hill/n exact, form decayed one day early, negligible at 60 d half-life);
#   same-weekend qualification value via a replay with those qual rounds
#   removed (control: races whose own weekend had no qual); field provenance
#   (qual-field vs finisher-field overlap, DSQ/DNS leak size).
# D2 component disagreement: does z_prod - z_jump predict the next-race
#   outcome-z residual beyond both components (cluster-robust regression)?
# D3 response to change: current-race residual after 3 consecutive strong/
#   weak jumps, after a missed final (beyond the jumps that caused it), after
#   absences 8-30/31-60/61-90/91-180/>180 d.
# D4 hill transfer: athlete x venue residuals after mu+form+hill-class,
#   count-shrunk (k0 = 5), split-half stability, dev-fit -> confirmation check.
# D5 history & uncertainty: |residual| by n_mu bucket and sigma bucket
#   (calibration ratio), rated/unrated winner share vs predicted mass.
#
# Outputs: outputs/diagnostics/d1..d5 CSVs (small aggregates, tracked) and
# scratch/diagnostics/battery_rows/ (row-level intermediates, ignored).
#
# Usage: Rscript scripts/diagnostics_battery.R   (from the repo root)

source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config()
p <- load_processed(); res <- p$results; races <- p$races

fr_path <- path_in("scratch", "diagnostics", "frame.rds")
if (!file.exists(fr_path)) stop("run scripts/diagnostics_frame.R first", call. = FALSE)
frame <- readRDS(fr_path)
jr <- readRDS(path_in("scratch", "diagnostics", "jump_rows.rds"))
rows_dir <- path_in("scratch", "diagnostics", "battery_rows")
ensure_dir(rows_dir)
bcfg <- cfg$predict$blend

frame$cur_resid <- frame$outcome_z1 - frame$z_jump
frame$next_resid <- frame$next_z1 - frame$z_jump
frame$disagree <- frame$z_prod - frame$z_jump

# ---- helpers ---------------------------------------------------------------
race_mean <- function(d, col) {
  k <- is.finite(d[[col]])
  if (!any(k)) return(c(mean = NA_real_, se = NA_real_, n_races = 0L))
  m <- tapply(d[[col]][k], d$race_id[k], mean)
  c(mean = mean(m), se = stats::sd(m) / sqrt(length(m)), n_races = length(m))
}
paired_diff <- function(d, cond_col, val_col) {
  tc <- d[[cond_col]]; v <- d[[val_col]]
  ok <- is.finite(v) & !is.na(tc)
  mt <- tapply(v[ok & tc], d$race_id[ok & tc], mean)
  mf <- tapply(v[ok & !tc], d$race_id[ok & !tc], mean)
  common <- intersect(names(mt), names(mf))
  mt <- mt[common]; mf <- mf[common]
  dd <- mt[is.finite(mt) & is.finite(mf)] - mf[is.finite(mt) & is.finite(mf)]
  if (!length(dd)) return(c(mean = NA_real_, se = NA_real_, n_races = 0L))
  c(mean = mean(dd), se = stats::sd(dd) / sqrt(length(dd)), n_races = length(dd))
}
crse <- function(fit, cl) {
  cf <- stats::coef(fit)
  if (any(!is.finite(cf))) return(setNames(rep(NA_real_, length(cf)), names(cf)))
  X <- stats::model.matrix(fit); u <- stats::residuals(fit)
  keep <- stats::complete.cases(X, u, cl)
  X <- X[keep, , drop = FALSE]; u <- u[keep]; cl <- cl[keep]
  XtXi <- solve(t(X) %*% X)
  meat <- matrix(0, ncol(X), ncol(X))
  for (k in unique(cl)) {
    ik <- cl == k
    s <- as.vector(colSums(X[ik, , drop = FALSE] * u[ik]))
    meat <- meat + outer(s, s)
  }
  sqrt(diag(XtXi %*% meat %*% XtXi))
}
report <- function(tab, file) {
  if (is.null(tab) || !nrow(tab)) { cat("\n==", file, ": no rows\n"); return(invisible(NULL)) }
  utils::write.csv(tab, path_in("outputs", "diagnostics", file), row.names = FALSE)
  cat("\n==", file, "\n"); print(tab, row.names = FALSE)
}
grid <- expand.grid(split = c("dev", "confirmation"), gender = c("M", "W"),
                    stringsAsFactors = FALSE)
is_sunday <- function(d) format(as.Date(d), "%u") == "7"   # locale-independent

# ===========================================================================
# D1 — cutoff & weekend info value
# ===========================================================================
race_ids <- unique(frame$race_id)
race_date <- as.Date(frame$date[match(race_ids, frame$race_id)])
race_gender <- frame$gender[match(race_ids, frame$race_id)]
race_venue <- frame$venue[match(race_ids, frame$race_id)]
sat_partner <- vapply(seq_along(race_ids), function(i) {
  if (!is_sunday(race_date[i])) return(FALSE)
  d <- race_date[i]; g <- race_gender[i]; v <- race_venue[i]
  any(races$category == "World Cup" & !races$is_qual & races$has_results &
        races$gender == g & races$venue == v & races$date == d - 1)
}, logical(1))
sun_set <- race_ids[sat_partner]
cat(sprintf("D1: %d Sunday races with a Saturday WC race (of %d races)\n",
            length(sun_set), length(race_ids)))

ll_variant <- function(rows, jm, a, bw, bh) {
  bf <- blend_field(rows[[rows$prod_col[1]]], jm, a)
  sb <- a * bf$z_prod + (1 - a) * bf$z_jump
  mm <- race_metrics(sb, rows$rank, bw, bh, n_sims = 0)
  c(win_ll = unname(mm["win_ll"]), h2h_ll = unname(mm["h2h_ll"]))
}

# Variant B: Friday-only state for the Sunday set (hook at the Saturday date).
d1_rows <- list()
for (g in c("M", "W")) {
  jcfg <- jump_config(cfg$jump, gender = g)
  sun_g <- sun_set[race_gender[match(sun_set, race_ids)] == g]
  if (!length(sun_g)) next
  sun_dates <- as.Date(frame$date[match(sun_g, frame$race_id)])
  names(sun_dates) <- sun_g
  got <- list()
  hook <- function(d, tab) {
    for (rid in names(sun_dates)[sun_dates == as.Date(d) + 1]) {
      i <- frame$race_id == rid
      got[[rid]] <<- jump_params(tab, frame$fis_code[i], frame$hill_type[i][1])$mean
    }
  }
  run_jump_model(jr[[g]], jcfg, hook = hook, hook_dates = sort(unique(sun_dates - 1)))
  a <- per_gender(bcfg$a, g); bw <- per_gender(bcfg$beta_win, g); bh <- per_gender(bcfg$beta_h2h, g)
  for (rid in sun_g) {
    rows <- frame[frame$race_id == rid, , drop = FALSE]
    llb <- ll_variant(rows, got[[rid]], a, bw, bh)
    d1_rows[[length(d1_rows) + 1]] <- data.frame(
      race_id = rid, date = rows$date[1], season = rows$season[1], gender = g,
      split = rows$split[1], venue = rows$venue[1],
      win_ll_prod = rows$win_ll[1], h2h_ll_prod = rows$h2h_ll[1],
      win_ll_fri = llb["win_ll"], h2h_ll_fri = llb["h2h_ll"],
      d_win = llb["win_ll"] - rows$win_ll[1], d_h2h = llb["h2h_ll"] - rows$h2h_ll[1])
  }
}
d1_sat <- do.call(rbind, d1_rows)
saveRDS(d1_sat, file.path(rows_dir, "d1_saturday.rds"))
d1_sat_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- d1_sat[d1_sat$split == grid$split[i] & d1_sat$gender == grid$gender[i], , drop = FALSE]
  if (!nrow(d)) return(NULL)
  data.frame(split = grid$split[i], gender = grid$gender[i], n_races = nrow(d),
             mean_d_win = mean(d$d_win), se_d_win = stats::sd(d$d_win) / sqrt(nrow(d)),
             mean_d_h2h = mean(d$d_h2h), se_d_h2h = stats::sd(d$d_h2h) / sqrt(nrow(d)))
}))
report(as.data.frame(d1_sat_tab), "d1_saturday_info_value.csv")

# Variant C: replay with same-weekend qualification rounds removed.
qual_ids <- unique(frame$weekend_qual_race_id[!is.na(frame$weekend_qual_race_id)])
cat(sprintf("D1: %d same-weekend qualification races identified\n", length(qual_ids)))
d1q_rows <- list()
for (g in c("M", "W")) {
  jcfg <- jump_config(cfg$jump, gender = g)
  jn <- jr[[g]][!(jr[[g]]$race_id %in% qual_ids), , drop = FALSE]
  fr_g <- unique(frame$race_id[frame$gender == g])
  fr_dates <- as.Date(frame$date[match(fr_g, frame$race_id)])
  names(fr_dates) <- fr_g
  got <- list()
  hook <- function(d, tab) {
    for (rid in names(fr_dates)[fr_dates == as.Date(d)]) {
      i <- frame$race_id == rid
      got[[rid]] <<- jump_params(tab, frame$fis_code[i], frame$hill_type[i][1])$mean
    }
  }
  run_jump_model(jn, jcfg, hook = hook, hook_dates = sort(unique(fr_dates)))
  a <- per_gender(bcfg$a, g); bw <- per_gender(bcfg$beta_win, g); bh <- per_gender(bcfg$beta_h2h, g)
  for (rid in fr_g) {
    rows <- frame[frame$race_id == rid, , drop = FALSE]
    llc <- ll_variant(rows, got[[rid]], a, bw, bh)
    d1q_rows[[length(d1q_rows) + 1]] <- data.frame(
      race_id = rid, season = rows$season[1], gender = g, split = rows$split[1],
      has_own_qual = !is.na(rows$weekend_qual_race_id[1]),
      d_win = llc["win_ll"] - rows$win_ll[1], d_h2h = llc["h2h_ll"] - rows$h2h_ll[1])
  }
}
d1q <- do.call(rbind, d1q_rows)
saveRDS(d1q, file.path(rows_dir, "d1_qual.rds"))
d1q_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  do.call(rbind, lapply(c(TRUE, FALSE), function(own) {
    d <- d1q[d1q$split == grid$split[i] & d1q$gender == grid$gender[i] & d1q$has_own_qual == own, , drop = FALSE]
    if (nrow(d) < 5) return(NULL)
    data.frame(split = grid$split[i], gender = grid$gender[i], own_qual = own, n_races = nrow(d),
               mean_d_win = mean(d$d_win), se_d_win = stats::sd(d$d_win) / sqrt(nrow(d)),
               mean_d_h2h = mean(d$d_h2h), se_d_h2h = stats::sd(d$d_h2h) / sqrt(nrow(d)))
  }))
}))
report(as.data.frame(d1q_tab), "d1_qual_info_value.csv")

# Field provenance: qual-field vs finisher-field overlap + DSQ/DNS leak size.
qual_res <- res[res$race_id %in% qual_ids, , drop = FALSE]
qual_field <- split(qual_res$fis_code[!is.na(qual_res$pts1)], qual_res$race_id[!is.na(qual_res$pts1)])
prov <- do.call(rbind, lapply(race_ids, function(rid) {
  rows <- frame[frame$race_id == rid, , drop = FALSE]
  qid <- rows$weekend_qual_race_id[1]
  if (is.na(qid)) return(NULL)
  qf <- qual_field[[qid]]
  if (is.null(qf)) return(NULL)
  inter <- length(intersect(qf, rows$fis_code))
  rr <- res[res$race_id == rid, , drop = FALSE]
  data.frame(race_id = rid, season = rows$season[1], gender = rows$gender[1], split = rows$split[1],
             qual_n = length(qf), fin_n = nrow(rows), overlap = inter,
             share_fin_in_qual = inter / nrow(rows),
             n_unranked = sum(is.na(rr$rank) & rr$status %in% c("DSQ", "DNS", "DNF", "DNQ")))
}))
saveRDS(prov, file.path(rows_dir, "d1_provenance.rds"))
prov_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- prov[prov$split == grid$split[i] & prov$gender == grid$gender[i], , drop = FALSE]
  if (!nrow(d)) return(NULL)
  data.frame(split = grid$split[i], gender = grid$gender[i], n_races = nrow(d),
             mean_qual_n = mean(d$qual_n), mean_fin_n = mean(d$fin_n),
             mean_overlap_share = mean(d$share_fin_in_qual),
             races_with_missing_fin = mean(d$share_fin_in_qual < 1),
             mean_dsq_dns = mean(d$n_unranked))
}))
report(as.data.frame(prov_tab), "d1_field_provenance.csv")

# ===========================================================================
# D2 — component disagreement
# ===========================================================================
d2_base <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i] &
               !is.na(frame$next_z1) & !is.na(frame$disagree), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  m_bin <- cut(abs(d$disagree), c(-1, 0.5, 1, 1.5, Inf),
               labels = c("|d|<=.5", ".5-1", "1-1.5", ">1.5"))
  out <- do.call(rbind, lapply(levels(m_bin), function(L) {
    k <- m_bin == L
    if (!any(k)) return(NULL)
    st <- race_mean(d[k, , drop = FALSE], "next_resid")
    data.frame(split = grid$split[i], gender = grid$gender[i], bucket = L,
               mean_next_resid = st["mean"], se = st["se"], n_races = st["n_races"])
  }))
  # sign-stratified: prod below jump vs prod above jump are different stories
  s_bin <- cut(d$disagree, c(-Inf, -1, 0, 1, Inf),
               labels = c("d<-1", "-1..0", "0..1", "d>1"))
  out <- rbind(out, do.call(rbind, lapply(levels(s_bin), function(L) {
    k <- s_bin == L
    if (!any(k)) return(NULL)
    st <- race_mean(d[k, , drop = FALSE], "next_resid")
    data.frame(split = grid$split[i], gender = grid$gender[i], bucket = paste0("sign ", L),
               mean_next_resid = st["mean"], se = st["se"], n_races = st["n_races"])
  })))
  rbind(out, data.frame(split = grid$split[i], gender = grid$gender[i],
                        bucket = "corr(next_resid, disagree)",
                        mean_next_resid = stats::cor(d$next_resid, d$disagree),
                        se = NA_real_, n_races = NA_integer_))
}))
report(as.data.frame(d2_base), "d2_disagreement_buckets.csv")

d2_reg <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i], , drop = FALSE]
  ok <- is.finite(d$next_z1) & is.finite(d$z_prod) & is.finite(d$z_jump) &
    !is.na(d$next_race_id)
  d <- d[ok, , drop = FALSE]
  if (nrow(d) < 50) return(NULL)
  out <- NULL
  # m2 reparameterizes m1 (disagree = z_prod - z_jump is in the span of both,
  # so ~ z_prod + z_jump + disagree would be singular); the coefficient on
  # `disagree` below is exactly z_prod's incremental effect beyond z_jump.
  for (spec in list(m1 = next_z1 ~ z_prod + z_jump,
                    m2 = next_z1 ~ z_jump + disagree)) {
    fit <- stats::lm(spec, data = d)
    se <- crse(fit, d$next_race_id)
    out <- rbind(out, data.frame(split = grid$split[i], gender = grid$gender[i],
                                 model = as.character(spec)[2], term = names(stats::coef(fit)),
                                 coef = unname(stats::coef(fit)), se = unname(se)))
  }
  out
}))
report(as.data.frame(d2_reg), "d2_disagreement_regression.csv")

# ===========================================================================
# D3 — response to change
# ===========================================================================
frame$strong3 <- NA; frame$weak3 <- NA
for (g in c("M", "W")) {
  j <- jr[[g]]
  ad <- split(j$date, j$fis_code); az <- split(j$z, j$fis_code)
  idx <- which(frame$gender == g)
  for (i in idx) {
    A <- frame$fis_code[i]; d <- as.Date(frame$date[i])
    dv <- ad[[A]]; zv <- az[[A]]
    if (is.null(dv) || !length(dv)) next
    k <- findInterval(d, dv)
    while (k > 0 && dv[k] == d) k <- k - 1L
    if (k < 3) next
    last3 <- utils::tail(zv[seq_len(k)], 3)
    if (any(is.na(last3))) next
    frame$strong3[i] <- all(last3 > 0.5)
    frame$weak3[i] <- all(last3 < -0.5)
  }
}
frame$abs_bucket <- cut(frame$days_since_last_jump, c(-1, 7, 30, 60, 90, 180, Inf),
                        labels = c("<=7d", "8-30d", "31-60d", "61-90d", "91-180d", ">180d"))
d3_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i], , drop = FALSE]
  if (!nrow(d)) return(NULL)
  out <- NULL
  for (nm in c("strong3", "weak3")) {
    pd <- paired_diff(d, nm, "cur_resid")
    if (is.finite(pd["mean"]))
      out <- rbind(out, data.frame(split = grid$split[i], gender = grid$gender[i], group = nm,
                                   mean_cur_resid = pd["mean"], se = pd["se"], n_races = pd["n_races"],
                                   mean_abs_resid = NA_real_))
  }
  for (L in levels(d$abs_bucket)) {
    k <- d$abs_bucket == L & !is.na(d$abs_bucket)
    if (sum(k) < 20) next
    st <- race_mean(d[k, , drop = FALSE], "cur_resid")
    ab <- tapply(abs(d$cur_resid[k]), d$race_id[k], mean, na.rm = TRUE)
    out <- rbind(out, data.frame(split = grid$split[i], gender = grid$gender[i],
                                 group = paste0("absence ", L),
                                 mean_cur_resid = st["mean"], se = st["se"], n_races = st["n_races"],
                                 mean_abs_resid = mean(ab[is.finite(ab)])))
  }
  out
}))
report(as.data.frame(d3_tab), "d3_change_response.csv")

d3_mf <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i] &
               !is.na(frame$prev_missed_final), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  pd <- paired_diff(d, "prev_missed_final", "cur_resid")
  out <- data.frame(split = grid$split[i], gender = grid$gender[i],
                   mean_cur_resid = pd["mean"], se = pd["se"], n_races = pd["n_races"],
                   coef_missed_beyond_prevz1 = NA_real_, se_missed_beyond_prevz1 = NA_real_)
  ok <- is.finite(d$cur_resid) & is.finite(d$prev_z1) & !is.na(d$prev_missed_final)
  dd <- d[ok, , drop = FALSE]
  if (nrow(dd) > 50 && sum(dd$prev_missed_final) > 20) {
    fit <- stats::lm(cur_resid ~ prev_z1 + prev_missed_final, data = dd)
    se <- crse(fit, dd$race_id)
    out$coef_missed_beyond_prevz1 <- unname(stats::coef(fit)["prev_missed_finalTRUE"])
    out$se_missed_beyond_prevz1 <- unname(se["prev_missed_finalTRUE"])
  }
  out
}))
report(as.data.frame(d3_mf), "d3_missed_final.csv")

# ===========================================================================
# D4 — hill transfer (athlete x venue beyond mu+form+hill-class)
# ===========================================================================
d <- frame[!is.na(frame$cur_resid) & frame$jump_rated, , drop = FALSE]
key_av <- paste(d$fis_code, d$venue)
visits <- tapply(d$cur_resid, key_av, function(v) sum(is.finite(v)))
mean_av <- tapply(d$cur_resid, key_av, function(v) mean(v[is.finite(v)]))
dev_mean_av <- tapply(d$cur_resid[d$split == "dev"], key_av[d$split == "dev"],
                      function(v) mean(v[is.finite(v)]))
conf_mean_av <- tapply(d$cur_resid[d$split == "confirmation"], key_av[d$split == "confirmation"],
                       function(v) mean(v[is.finite(v)]))
shrunk <- mean_av * visits / (visits + 5)
keys <- names(visits)
d4 <- data.frame(fis_code = sub(" .*", "", keys), venue = sub("^\\S+ ", "", keys),
                 n = as.integer(visits), mean_resid = as.vector(mean_av), shrunk = as.vector(shrunk),
                 dev_mean = as.vector(dev_mean_av[keys]), conf_mean = as.vector(conf_mean_av[keys]))
d4 <- d4[order(d4$n, decreasing = TRUE), , drop = FALSE]
utils::write.csv(d4[d4$n >= 3, , drop = FALSE],
                 path_in("outputs", "diagnostics", "d4_venue_effects.csv"), row.names = FALSE)
cat(sprintf("\n== d4_venue_effects.csv: %d athlete-venue pairs with n>=3 of %d pairs\n",
            sum(d4$n >= 3), nrow(d4)))
# split-half stability among pairs with >=4 visits, chronological halves
sh <- do.call(rbind, lapply(split(seq_len(nrow(d)), key_av), function(ii) {
  ii <- ii[order(d$date[ii])]
  if (length(ii) < 4) return(NULL)
  h <- length(ii) %/% 2
  f1 <- mean(d$cur_resid[ii[seq_len(h)]], na.rm = TRUE)
  f2 <- mean(d$cur_resid[ii[-seq_len(h)]], na.rm = TRUE)
  if (!is.finite(f1) || !is.finite(f2)) return(NULL)
  data.frame(key = key_av[ii[1]], first = f1, second = f2)
}))
if (!is.null(sh)) {
  cat(sprintf("d4 split-half (pairs with >=4 visits): r(first, second) = %.3f over %d pairs\n",
              stats::cor(sh$first, sh$second), nrow(sh)))
  utils::write.csv(sh, file.path(rows_dir, "d4_splithalf.csv"), row.names = FALSE)
}
pairs <- d4[!is.na(d4$dev_mean) & !is.na(d4$conf_mean) & d4$n >= 3, , drop = FALSE]
cat(sprintf("d4 dev->confirmation pairs: %d; corr(dev_mean, conf_mean) = %.3f\n",
            nrow(pairs), if (nrow(pairs) > 2) stats::cor(pairs$dev_mean, pairs$conf_mean) else NA))
for (nm in c("dev_weak", "dev_strong")) {
  k <- if (nm == "dev_weak") pairs$dev_mean < -0.3 else pairs$dev_mean > 0.3
  cm <- pairs$conf_mean[k]
  lab <- if (nm == "dev_weak") "dev-weak (dev_mean<-0.3)" else "dev-strong (dev_mean> 0.3)"
  cat(sprintf("d4 %s: n=%d, confirmation mean resid %.3f (SE %.3f)\n", lab, sum(k),
              mean(cm), if (sum(k) > 1) stats::sd(cm) / sqrt(sum(k)) else NA))
}
saveRDS(pairs, file.path(rows_dir, "d4_pairs.rds"))

# ===========================================================================
# D5 — history & uncertainty
# ===========================================================================
frame$nmu_bucket <- cut(frame$n_mu, c(-1, 0, 10, 30, Inf), labels = c("0", "1-10", "11-30", ">30"))
d5_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i] & frame$jump_rated, , drop = FALSE]
  if (!nrow(d)) return(NULL)
  do.call(rbind, lapply(levels(d$nmu_bucket), function(L) {
    k <- d$nmu_bucket == L & !is.na(d$nmu_bucket)
    if (sum(k) < 20) return(NULL)
    st <- race_mean(d[k, , drop = FALSE], "cur_resid")
    ab <- tapply(abs(d$cur_resid[k]), d$race_id[k], mean, na.rm = TRUE)
    data.frame(split = grid$split[i], gender = grid$gender[i], nmu_bucket = L,
               mean_resid = st["mean"], se = st["se"], n_races = st["n_races"],
               mean_abs_resid = mean(ab[is.finite(ab)]))
  }))
}))
report(as.data.frame(d5_tab), "d5_history_buckets.csv")

frame$sig_bucket <- cut(frame$jump_sigma, c(-1, 0.7, 1.0, 1.4, Inf),
                        labels = c("sigma<0.7", "0.7-1", "1-1.4", ">1.4"))
d5_cal <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  d <- frame[frame$split == grid$split[i] & frame$gender == grid$gender[i] & frame$jump_rated, , drop = FALSE]
  if (!nrow(d)) return(NULL)
  do.call(rbind, lapply(levels(d$sig_bucket), function(L) {
    k <- d$sig_bucket == L & !is.na(d$sig_bucket)
    if (sum(k) < 20) return(NULL)
    ar <- tapply(abs(d$cur_resid[k]), d$race_id[k], mean, na.rm = TRUE)
    sg <- tapply(d$jump_sigma[k], d$race_id[k], mean, na.rm = TRUE)
    kk <- is.finite(ar) & is.finite(sg)
    if (!any(kk)) return(NULL)
    data.frame(split = grid$split[i], gender = grid$gender[i], sig_bucket = L,
               mean_abs_resid = mean(ar[kk]), mean_sigma = mean(sg[kk]),
               ratio = mean(ar[kk]) / mean(sg[kk]), n_races = sum(kk))
  }))
}))
report(as.data.frame(d5_cal), "d5_sigma_calibration.csv")

# Elo-rated vs unrated: predicted win mass vs realized winner share
win_rated <- do.call(rbind, lapply(race_ids, function(rid) {
  d <- frame[frame$race_id == rid, , drop = FALSE]
  w <- which.min(d$rank)
  data.frame(race_id = rid, gender = d$gender[1], season = d$season[1], split = d$split[1],
             winner_rated = d$rated[w], n_unrated = sum(!d$rated),
             pred_mass_unrated = sum(pl_win_prob(d$beta_win[1] * d$s_blend)[!d$rated]))
}))
saveRDS(win_rated, file.path(rows_dir, "d5_win_rated.rds"))
d5_un_tab <- do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
  w <- win_rated[win_rated$split == grid$split[i] & win_rated$gender == grid$gender[i], , drop = FALSE]
  k <- w$n_unrated > 0
  if (!any(k)) return(NULL)
  data.frame(split = grid$split[i], gender = grid$gender[i], races_with_unrated = sum(k),
             pred_mass_unrated = mean(w$pred_mass_unrated[k]),
             realized_winner_unrated_share = mean(!w$winner_rated[k]),
             se_share = stats::sd(!w$winner_rated[k]) / sqrt(sum(k)))
}))
report(as.data.frame(d5_un_tab), "d5_unrated_winners.csv")

cat("\nTier-1 battery done. CSVs in outputs/diagnostics/, row-level intermediates in scratch/diagnostics/battery_rows/.\n")
