# Challenger model: RF + XGBoost rank regression (port of legacy MODELBUILD.R).
#
# Fixes vs legacy: no hard-coded "is_past" date, gender from data (not a default
# of "M"), DSQ/DNS rows excluded (not rank 99), and strict walk-forward training —
# for each evaluated season the models train only on rows dated before that season.
# Output score = -(predicted rank), so higher is better like the Elo scores.

CHALLENGER_FEATURES <- c("hill_size", "days_into_season", "recent_avg_rank", "recent_count",
                         "recent_consistency", "days_since_race", "hill_avg_rank", "hill_exp",
                         "venue_avg_rank", "venue_exp", "last_rank", "momentum",
                         "career_avg", "career_starts")

challenger_history <- function(processed, gender) {
  r <- processed$races
  r <- r[r$gender == gender & !r$is_qual & r$has_results & !r$cancelled, , drop = FALSE]
  x <- processed$results
  x <- x[x$race_id %in% r$race_id & !is.na(x$rank), c("race_id", "fis_code", "rank")]
  x <- merge(x, r[, c("race_id", "date", "venue", "hill_size", "category", "season")], by = "race_id")
  x$rank <- pmin(x$rank, 60)
  x[order(x$fis_code, x$date, method = "radix"), , drop = FALSE]
}

# Features for every row, using only that athlete's strictly earlier rows.
challenger_features <- function(h) {
  sm <- function(v, d = 50) if (!length(v) || all(is.na(v))) d else mean(v, na.rm = TRUE)
  ssd <- function(v) if (length(v) < 2) 10 else stats::sd(v)
  by_a <- split(seq_len(nrow(h)), h$fis_code)
  feats <- vector("list", length(by_a))
  for (k in seq_along(by_a)) {
    idx <- by_a[[k]]
    d <- h[idx, , drop = FALSE]
    n <- nrow(d)
    f <- matrix(NA_real_, n, length(CHALLENGER_FEATURES), dimnames = list(NULL, CHALLENGER_FEATURES))
    for (i in seq_len(n)) {
      past <- d[d$date < d$date[i], , drop = FALSE]
      if (nrow(past) < 3) next
      rec <- past$rank[past$date >= d$date[i] - 30]
      hs <- d$hill_size[i]
      hill <- if (is.na(hs)) numeric(0) else past$rank[!is.na(past$hill_size) & abs(past$hill_size - hs) <= 10]
      ven <- past$rank[past$venue == d$venue[i]]
      l5 <- utils::tail(past$rank, 5)
      season_start <- as.Date(sprintf("%d-07-01", d$season[i] - 1))
      f[i, ] <- c(ifelse(is.na(hs), 0, hs), as.numeric(d$date[i] - season_start), sm(rec), length(rec),
                  ssd(rec), as.numeric(d$date[i] - max(past$date)), sm(hill), length(hill),
                  sm(ven), length(ven), utils::tail(past$rank, 1),
                  if (length(l5) >= 2) mean(utils::head(l5, 2)) - mean(utils::tail(l5, 2)) else 0,
                  mean(past$rank), nrow(past))
    }
    feats[[k]] <- cbind(d[, c("race_id", "fis_code", "date", "season", "category", "rank")], as.data.frame(f))
  }
  out <- do.call(rbind, feats)
  out[stats::complete.cases(out[, CHALLENGER_FEATURES]), , drop = FALSE]
}

fit_challenger <- function(train) {
  X <- as.matrix(train[, CHALLENGER_FEATURES]); y <- train$rank
  set.seed(42)
  rf <- randomForest::randomForest(x = X, y = y, ntree = 200, nodesize = 5)
  xgb <- xgboost::xgb.train(params = list(objective = "reg:squarederror", eta = 0.05, max_depth = 6),
                            data = xgboost::xgb.DMatrix(X, label = y), nrounds = 200, verbose = 0)
  list(rf = rf, xgb = xgb)
}

predict_challenger <- function(models, newdata) {
  X <- as.matrix(newdata[, CHALLENGER_FEATURES])
  (stats::predict(models$rf, X) + stats::predict(models$xgb, X)) / 2
}

# Scores for exactly the (race_id, fis_code) rows in `scores` (backtest frame).
challenger_scores <- function(processed, cfg, scores) {
  out <- list()
  for (g in unique(scores$gender)) {
    h <- challenger_history(processed, g)
    feats <- challenger_features(h)
    train_cats <- c("World Cup", "Grand Prix", "World Championships", "Olympic Winter Games",
                    "FIS Ski-Flying World Championships")
    for (s in unique(scores$season[scores$gender == g])) {
      train <- feats[feats$season < s & feats$category %in% train_cats, , drop = FALSE]
      if (nrow(train) < 500) { log_msg(sprintf("challenger %s %d: only %d training rows, skipped", g, s, nrow(train)), .level = "WARN"); next }
      log_msg(sprintf("challenger %s season %d: training on %d rows", g, s, nrow(train)))
      m <- fit_challenger(train)
      tgt <- scores[scores$gender == g & scores$season == s, c("race_id", "fis_code")]
      nd <- merge(tgt, feats, by = c("race_id", "fis_code"))
      if (!nrow(nd)) next
      out[[paste(g, s)]] <- data.frame(race_id = nd$race_id, fis_code = nd$fis_code,
                                       s_challenger = -predict_challenger(m, nd))
    }
  }
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}
