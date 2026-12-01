# Offline, reproducible inventory for the approved option C. Never calls the collector's network modes.
source('R/utils.R')
for (f in list.files('R', pattern = '\\.R$', full.names = TRUE)) source(f)
scope <- attachment_scope(2019:2027)
inv <- attachment_inventory(scope, 'OR')
ensure_dir(path_in('outputs', 'diagnostics'))
utils::write.csv(inv, path_in('outputs', 'diagnostics', 'attachment_scope_C_20261128.csv'), row.names = FALSE)
x <- scope
x$era <- ifelse(x$season <= 2021, '2019-2021', '2022-2027')
x$kind <- ifelse(x$is_qual, 'qualification', 'competition')
coverage <- aggregate(race_id ~ era + gender + hill_type + kind, x, length)
names(coverage)[names(coverage) == 'race_id'] <- 'pages_with_results'
utils::write.csv(coverage, path_in('outputs', 'diagnostics', 'attachment_coverage_20261128.csv'), row.names = FALSE)
print(coverage, row.names = FALSE)
cat(sprintf('Option C: %d pages; %d discovery + up to %d PDF requests before retries. No network performed.\n',
  nrow(inv), sum(inv$discovery_requests), sum(inv$pdf_requests_ceiling)))
