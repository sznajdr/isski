# Design-constraining measurements for the jump-level model (2026-11-26, offline).
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
p <- load_processed(); res <- p$results; races <- p$races

# 1. Are per-round points the actual scoring points (incl. wind/gate compensation)?
r2 <- res[!is.na(res$pts1) & !is.na(res$pts2) & !is.na(res$points), ]
diff <- abs(r2$points - (r2$pts1 + r2$pts2))
cat(sprintf("1. total == pts1+pts2 (tol 0.05): %.2f%% of %d two-round rows; max diff %.2f\n",
            100 * mean(diff < 0.05), nrow(r2), max(diff)))

# 2. Round-1 vs round-2 point scale within a race (MAD among that round's jumpers).
m1 <- tapply(res$pts1[!is.na(res$pts1)], res$race_id[!is.na(res$pts1)], stats::mad)
m2 <- tapply(res$pts2[!is.na(res$pts2)], res$race_id[!is.na(res$pts2)], stats::mad)
common <- intersect(names(m1), names(m2))
rat <- m2[common] / m1[common]
cat(sprintf("2. MAD round2/round1: median %.3f, q10 %.3f, q90 %.3f (%d races)\n",
            stats::median(rat), stats::quantile(rat, .1), stats::quantile(rat, .9), length(rat)))

# 3. Finalist-count k per non-qual race (is the cut always 30?).
fin <- tapply(!is.na(res$pts2), res$race_id, sum)
rk  <- tapply(!is.na(res$rank), res$race_id, sum)
ids <- names(fin)[names(fin) %in% races$race_id[!races$is_qual & races$has_results]]
k <- fin[ids]; n <- rk[ids]
cat("3. finalists k over ranked field n (non-qual races):\n")
print(table(k = k, useNA = "ifany"))
cat(sprintf("   races with k > 30: %d; k < 30 but n > k: %d\n", sum(k > 30), sum(k < 30 & n > k)))

# 4. Jump observations per athlete (quals + races, elo categories, 3-season window).
elo_cats <- c("World Cup", "Qualification", "World Championships",
              "FIS Ski-Flying World Championships", "Olympic Winter Games",
              "Grand Prix", "Continental Cup")
j <- rbind(data.frame(race_id = res$race_id, fis_code = res$fis_code, pts = res$pts1),
           data.frame(race_id = res$race_id, fis_code = res$fis_code, pts = res$pts2))
j <- j[!is.na(j$pts), ]
j <- merge(j, races[, c("race_id", "date", "category", "is_qual")], by = "race_id")
j <- j[j$date >= as.Date("2023-07-01") & j$category %in% elo_cats, ]
nj <- tapply(j$pts, j$fis_code, length)
cat(sprintf("4. jumps per athlete since 2023-07-01: median %d, q10 %d, q90 %d, athletes %d; quals share %.1f%%\n",
            stats::median(nj), stats::quantile(nj, .1), stats::quantile(nj, .9), length(nj),
            100 * mean(j$is_qual)))

# 5. DSQ/DNS/DNQ rows vs ranked rows (status mix).
tab <- table(res$status, useNA = "ifany")
cat("5. status mix:\n"); print(tab)

# 6. Tail behaviour of within-round z (is t-noise needed?): kurtosis of residuals
#    after removing a per-athlete EWMA is for later; here: kurtosis of raw within-round z.
kk <- paste(j$race_id)
mu <- tapply(j$pts, kk, stats::median); sdv <- tapply(j$pts, kk, function(v) stats::mad(v) + 1e-6)
z <- (j$pts - mu[kk]) / sdv[kk]
z2 <- z[is.finite(z) & !is.na(z)]
m <- mean(z2); s <- stats::sd(z2)
kurt <- mean((z2 - m)^4) / s^4
cat(sprintf("6. within-round z (quals+races): kurtosis %.1f (normal = 3); share z<-3: %.2f%%, z<-2: %.2f%%\n",
            kurt, 100 * mean(z2 < -3), 100 * mean(z2 < -2)))
# same for race round 1 only (the round the cut is applied to)
jw <- j[!j$is_qual, ]
muw <- tapply(jw$pts, jw$race_id, stats::median); sdw <- tapply(jw$pts, jw$race_id, function(v) stats::mad(v) + 1e-6)
zw <- (jw$pts - muw[jw$race_id]) / sdw[jw$race_id]
zw <- zw[is.finite(zw)]
mw <- mean(zw); sw <- stats::sd(zw)
cat(sprintf("   race rounds only: kurtosis %.1f; share z<-3: %.2f%%\n",
            mean((zw - mw)^4) / sw^4, 100 * mean(zw < -3)))
