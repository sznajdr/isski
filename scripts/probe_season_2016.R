# One reasoned live probe for the backfill plan: does the FIS calendar cover
# season 2016 (2015-16), and how many WC events are there? Single request.
for (f in list.files("R", full.names = TRUE)) source(f)
cfg <- load_config()
ev <- with_network(function() suppressMessages(suppressWarnings(
  fisdata::query_events(sector = "JP", season = 2016, category = "WC"))), cfg,
  what = "events 2016 WC (backfill probe)")
ev <- as.data.frame(ev)
cat(sprintf("season 2016 WC events: %d\n", nrow(ev)))
print(utils::head(ev[, intersect(names(ev), c("event_id", "place", "date", "category", "cancelled"))], 10))
cat("date range:", min(as.Date(ev$date)), "to", max(as.Date(ev$date)), "\n")
