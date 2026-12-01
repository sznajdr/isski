# Offline full cached result-PDF parse; raw data and pilot artifacts remain read-only.
source('R/utils.R')
for (f in list.files('R', pattern = '\\.R$', full.names = TRUE)) source(f)
out <- path_in('outputs', 'pdf_full')
work <- path_in('scratch', 'pdf_full')
ensure_dir(out); ensure_dir(work)
r <- readRDS(path_in('data', 'processed', 'races.rds'))
r <- r[r$series == 'WC' & r$has_results & !r$cancelled, , drop = FALSE]
picks <- data.frame(race_id = r$race_id,
  session_type = ifelse(r$is_qual, 'qualification', 'competition'), stringsAsFactors = FALSE)
input <- or_pdf_freeze_input(picks)
problems <- attr(input, 'problems')
writeLines(problems, file.path(out, 'freeze_problems.txt'))
utils::write.csv(input, file.path(out, 'input_manifest.csv'), row.names = FALSE)
cat(sprintf('Frozen %d PDFs; %d unavailable/ambiguous inputs.\n', nrow(input), length(problems)))
or_pdf_export_reference(input, file.path(work, 'ref'))
or_pdf_run_py('parse.py', c('--input', shQuote(file.path(out, 'input_manifest.csv')),
                          '--out', shQuote(file.path(work, 'raw'))))
or_pdf_run_py('resolve.py', c('--raw', shQuote(file.path(work, 'raw')),
                            '--ref', shQuote(file.path(work, 'ref')),
                            '--out', shQuote(out),
                            '--aliases', shQuote(path_in('config', 'name_aliases.csv'))))
or_pdf_run_py('audit.py', c('--out', shQuote(out)))
cat('Full offline extraction finished. Validated rows only are eligible for later research.\n')
