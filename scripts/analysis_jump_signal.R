# Quick offline measurements to rank model ideas (2026-11-26).
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
p <- load_processed()
res <- p$results; races <- p$races
cat("points coverage: pts1 non-NA in", round(100 * mean(!is.na(res$pts1[!is.na(res$rank)])), 1), "% of ranked rows\n")

# Jump-level table: every round of every race (quals included), z-score of points within the round.
j <- rbind(
  data.frame(race_id = res$race_id, fis_code = res$fis_code, round = 1, pts = res$pts1),
  data.frame(race_id = res$race_id, fis_code = res$fis_code, round = 2, pts = res$pts2))
j <- j[!is.na(j$pts), ]
j <- merge(j, races[, c("race_id", "date", "gender", "category", "is_qual")], by = "race_id")
key <- paste(j$race_id, j$round)
mu <- tapply(j$pts, key, median); sdv <- tapply(j$pts, key, function(v) stats::mad(v) + 1e-6)
j$z <- (j$pts - mu[key]) / sdv[key]
j <- j[order(j$date, method = "radix"), ]

# Prevc's Lillehammer jump in context
pv <- j[j$fis_code == "7091" & j$date >= as.Date("2026-11-20"), ]
print(merge(pv, races[, c("race_id", "competition")]) [, c("date", "competition", "round", "pts", "z")])

# Compare predictive power on the held-out backtest races (season 2026 WC):
# Elo production score vs simple pre-race jump averages (mean / median / trimmed of last N z-scores, WC+QUA only).
bt <- tail(sort(list.dirs("outputs/backtest", recursive = FALSE)), 1)
s <- readRDS(file.path(bt, "scores.rds"))
s <- s[s$season == 2026, ]
jw <- j[j$category %in% c("World Cup", "Qualification", "World Championships", "Olympic Winter Games",
                          "FIS Ski-Flying World Championships"), ]
feat <- function(fc, d, n, fun) {
  z <- jw$z[jw$fis_code == fc & jw$date < d]
  if (!length(z)) return(NA_real_)
  fun(utils::tail(z, n))
}
s$z_mean20 <- mapply(feat, s$fis_code, s$date, MoreArgs = list(n = 20, fun = mean))
s$z_med20 <- mapply(feat, s$fis_code, s$date, MoreArgs = list(n = 20, fun = stats::median))
s$z_trim20 <- mapply(feat, s$fis_code, s$date, MoreArgs = list(n = 20, fun = function(v) mean(v, trim = 0.2)))
s$z_med40 <- mapply(feat, s$fis_code, s$date, MoreArgs = list(n = 40, fun = stats::median))
prod <- ifelse(s$gender == "M", s$s_composite, s$s_legacy)
s$s_prod <- prod
rho <- function(col) {
  sapply(c("M", "W"), function(g) {
    d <- s[s$gender == g, ]
    v <- sapply(split(d, d$race_id), function(r) {
      ok <- !is.na(r[[col]]); if (sum(ok) < 10) return(NA)
      suppressWarnings(stats::cor(r[[col]][ok], -r$rank[ok], method = "spearman")) })
    round(mean(v, na.rm = TRUE), 4)
  })
}
cat("\nMean per-race Spearman with finishing order, held-out 2026 WC (higher = better):\n")
for (c in c("s_prod", "s_elo_race", "z_mean20", "z_trim20", "z_med20", "z_med40")) cat(sprintf("  %-10s M %.4f  W %.4f\n", c, rho(c)["M"], rho(c)["W"]))
# Does a jump average add to Elo? partial check: Spearman of 0.5*rank(prod)+0.5*rank(z_med20)
s$blend <- NA
for (rid in unique(s$race_id)) { i <- s$race_id == rid; ok <- i & !is.na(s$z_med20)
  s$blend[ok] <- rank(s$s_prod[ok]) + rank(s$z_med20[ok]) }
cat(sprintf("  %-10s M %.4f  W %.4f   (rank-average of production + z_med20)\n", "blend", rho("blend")["M"], rho("blend")["W"]))

# Where would Prevc rank by each signal before Ruka (field = Lillehammer 7797)?
f <- res$fis_code[res$race_id == "7797" & !is.na(res$rank)]
d0 <- as.Date("2026-11-28")
z20 <- sapply(f, feat, d = d0, n = 20, fun = stats::median)
cat("\nPrevc rank in Ruka field by median z of last 20 jumps:", rank(-z20)[["7091"]], "of", length(f), "\n")
print(utils::head(sort(z20, decreasing = TRUE), 8))
nm <- p$athletes$name[match(names(utils::head(sort(z20, decreasing = TRUE), 8)), p$athletes$fis_code)]; print(nm)
