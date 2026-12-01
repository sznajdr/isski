# Offline OR PDF extraction pilot — single command orchestrator.
# Data + diagnostics only; read-only on data/; no network; no collector invocation.
#   $R = (Join-Path $env:LOCALAPPDATA 'Programs\R\R-4.3.3\bin\Rscript.exe')
#   & $R scripts/or_pdf_pilot.R
source('R/utils.R')
for (f in list.files('R', pattern = '\\.R$', full.names = TRUE)) source(f)

ensure_dir(path_in('outputs', 'pdf_pilot'))
ensure_dir(path_in('scratch', 'pdf_pilot'))

# 1. Freeze the bounded input list with hashes (re-verified now; excludes .part).
input <- or_pdf_freeze_input()
probs <- attr(input, 'problems')
if (length(probs)) { cat('FREEZE PROBLEMS:\n'); cat(paste(' -', probs), sep = '\n') }
utils::write.csv(input, path_in('outputs', 'pdf_pilot', 'input_manifest.csv'), row.names = FALSE)
cat(sprintf('Frozen %d OR documents.\n', nrow(input)))

# 2. Export HTML reference per race (bib -> verified FIS code + round points).
or_pdf_export_reference(input)

# 3. Python: layout extraction + arithmetic validation -> raw CSVs.
or_pdf_run_py('parse.py', c('--input', shQuote(path_in('outputs', 'pdf_pilot', 'input_manifest.csv')),
                            '--out', shQuote(path_in('scratch', 'pdf_pilot', 'raw'))))

# 4. Python: identity resolution + HTML cross-check + classification + coverage.
or_pdf_run_py('resolve.py', c('--raw', shQuote(path_in('scratch', 'pdf_pilot', 'raw')),
                              '--ref', shQuote(path_in('scratch', 'pdf_pilot', 'ref')),
                              '--out', shQuote(path_in('outputs', 'pdf_pilot')),
                              '--aliases', shQuote(path_in('config', 'name_aliases.csv'))))

cat('Pilot outputs written to outputs/pdf_pilot/ (documents, jumps, judges, diagnostics, coverage).\n')