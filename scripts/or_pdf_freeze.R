# Freeze the bounded OR PDF pilot input list (read-only on data/). No network.
source('R/utils.R')
for (f in list.files('R', pattern = '\\.R$', full.names = TRUE)) source(f)
ensure_dir(path_in('outputs', 'pdf_pilot'))
x <- or_pdf_freeze_input()
probs <- attr(x, 'problems')
if (length(probs)) { cat('FREEZE PROBLEMS:\n'); cat(paste(' -', probs), sep = '\n') }
utils::write.csv(x, path_in('outputs', 'pdf_pilot', 'input_manifest.csv'), row.names = FALSE)
cat(sprintf('Frozen %d OR documents -> outputs/pdf_pilot/input_manifest.csv\n', nrow(x)))
print(x[, c('race_id', 'session_type', 'season', 'gender', 'hill_type', 'place', 'checksum')], row.names = FALSE)