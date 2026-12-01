# Export the production research reference; no model fit, fetch, or card writes.
args <- commandArgs(TRUE); stopifnot(length(args)==1L, !dir.exists(args[1]))
out <- args[1]; dir.create(out, recursive=TRUE)
source('R/utils.R'); for(f in list.files('R',full.names=TRUE)) source(f)
cfg <- load_config(); p <- load_processed(); bc <- blend_config(cfg$predict$blend)
s <- readRDS('scratch/experiments/elo_scores_11a3629e0dd6.rds'); stopifnot(setequal(unique(s$season),c(2020:2022,2025,2026)),!anyDuplicated(s[c('race_id','fis_code')]))
write.csv(s[s$gender=='W',],file.path(out,'fields_W.csv'),row.names=FALSE)
g <- 'M'; j <- jump_config(cfg$jump,gender=g); stopifnot(isTRUE(j$intraday_cutoff)); a <- per_gender(bc$a,g); bw <- per_gender(bc$beta_win,g); bh <- per_gender(bc$beta_h2h,g)
pc <- c(composite='s_composite',pred_rating='s_legacy',elo_race='s_elo_race')[[per_gender(cfg$predict$coherent$score,g)]]
t <- system.time(m <- blend_scores(p,cfg,s,g,pc,a,bc,j)); stopifnot(nrow(m)==sum(s$gender==g),!anyDuplicated(m[c('race_id','fis_code')]))
r <- evaluate_scores(m,'s_blend',bw,bh); ref <- read.csv('outputs/experiments/intraday-131a623a-20261129-023134/per_race_I.csv'); ref <- subset(ref,gender=='M'); idx <- match(r$race_id,ref$race_id); stopifnot(setequal(r$race_id,ref$race_id)); d <- max(abs(r$win_ll-ref$win_ll[idx]),abs(r$h2h_ll-ref$h2h_ll[idx])); write.csv(data.frame(elapsed=t[['elapsed']],max_ll_difference=d,a=a,bw=bw,bh=bh,prod_col=pc),file.path(out,'parity.csv'),row.names=FALSE); stopifnot(d<1e-8)
for(rid in unique(m$race_id)){ v <- m[m$race_id==rid,]; write.csv(v,file.path(out,paste0('field_',rid,'.csv')),row.names=FALSE) }
write.csv(r,file.path(out,'reference_metrics.csv'),row.names=FALSE)
