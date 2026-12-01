# Is a single missed final noise or signal? For athletes who made >= 4 of their last 5
# finals and then missed one (WC races, both genders, all cached seasons), compare their
# next WC race with their average over the 5 races before the miss.
# Usage: Rscript scripts/analysis_nq_next_race.R
source("R/utils.R"); for (f in list.files("R", full.names = TRUE)) source(f)
p <- load_processed()
out <- list()
for (g in c("M", "W")) {
  x <- elo_input(p, g)
  x <- x[x$category == "World Cup" & !x$is_qual & x$has_final, ]
  x <- x[order(x$fis_code, x$date, x$race_id, method = "radix"), ]
  for (a in split(x, x$fis_code)) {
    if (nrow(a) < 7) next
    for (i in 6:(nrow(a) - 1)) {
      prev <- a[(i - 5):(i - 1), ]
      if (sum(!prev$nq) < 4 || !a$nq[i]) next
      out[[length(out) + 1]] <- data.frame(gender = g, fis_code = a$fis_code[i], name = a$name[i], date = a$date[i],
        prev_avg = mean(prev$rank), miss_rank = a$rank[i], next_rank = a$rank[i + 1], next_nq = a$nq[i + 1],
        prev_nq_rate = mean(prev$nq))
    }
  }
}
d <- do.call(rbind, out)
cat("cases:", nrow(d), "(M", sum(d$gender == "M"), "/ W", sum(d$gender == "W"), ")\n")
for (g in c("M", "W")) {
  e <- d[d$gender == g, ]
  cat(sprintf("\n%s: prev-5 avg rank %.1f | miss rank %.1f | NEXT rank %.1f (mean change vs prev %+.1f, SE %.1f) | next race also missed final: %.0f%% (vs prev-5 miss rate %.0f%%)\n",
              g, mean(e$prev_avg), mean(e$miss_rank), mean(e$next_rank), mean(e$next_rank - e$prev_avg),
              sd(e$next_rank - e$prev_avg) / sqrt(nrow(e)), 100 * mean(e$next_nq), 100 * mean(e$prev_nq_rate)))
}
# top athletes only (prev avg <= 10)
t <- d[d$prev_avg <= 10, ]
cat(sprintf("\nTop athletes (prev avg <= 10): %d cases, prev %.1f -> next %.1f, next miss %.0f%%\n",
            nrow(t), mean(t$prev_avg), mean(t$next_rank), 100 * mean(t$next_nq)))
print(utils::head(t[order(t$date, decreasing = TRUE), c("gender", "name", "date", "prev_avg", "miss_rank", "next_rank")], 15), row.names = FALSE)
