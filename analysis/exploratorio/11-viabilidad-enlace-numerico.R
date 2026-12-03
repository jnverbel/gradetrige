# Exploratorio (2-dic-2026): ¿cuántas frases «efecto + certeza» de los resúmenes de Cochrane se pueden
# enlazar con un metanálisis de la base de Schwab et al. (2019) recalculando el efecto agrupado?
suppressPackageStartupMessages(library(metafor))
args <- commandArgs(TRUE); cdsr_path <- args[1]
set.seed(20261202)
fr <- read.csv("analysis/data/cochrane/certezas-resumenes.csv", stringsAsFactors = FALSE)
fr <- fr[substr(fr$fecha, 1, 4) <= "2019" & toupper(fr$medida) %in% c("RR", "RISK RATIO", "OR", "ODDS RATIO"), ]
fr$m <- ifelse(toupper(fr$medida) %in% c("RR", "RISK RATIO"), "RR", "OR")
# Última versión de cada revisión hasta 2019: la que refleja la base de 2019
ult <- aggregate(version ~ review_id, fr, max)
fr <- merge(fr, ult)
e <- new.env(); load(cdsr_path, envir = e); d <- as.data.frame(e$data)
revs <- sample(intersect(unique(fr$review_id), unique(d$id)), 150)
writeLines(sort(revs), "analysis/exploratorio/muestra-viabilidad-150-revisiones.txt")
d <- d[d$id %in% revs & !is.na(d$events1) & !is.na(d$total1), ]
d$ma <- paste(d$id, d$comparison.nr, d$outcome.nr, sep = "|")
res <- list()
for (k in unique(d$ma)) {
  x <- d[d$ma == k, ]
  if (nrow(x) < 1) next
  for (m in c("RR", "OR")) {
    for (mod in c("MH", "DL")) {
      f <- tryCatch(if (mod == "MH") rma.mh(ai = events1, n1i = total1, ci = events2, n2i = total2, data = x, measure = m)
                    else rma(ai = events1, n1i = total1, ci = events2, n2i = total2, data = x, measure = m, method = "DL"),
                    error = function(e) NULL, warning = function(w) NULL)
      if (is.null(f)) next
      res[[length(res) + 1]] <- data.frame(ma = k, id = x$id[1], m = m, mod = mod, k = nrow(x),
        est = round(exp(f$b[1]), 2), lo = round(exp(f$ci.lb), 2), hi = round(exp(f$ci.ub), 2))
    }
  }
}
res <- do.call(rbind, res)
cand <- fr[fr$review_id %in% revs, ]
cand$enlazado <- mapply(function(r, m, est, lo, hi) {
  y <- res[res$id == r & res$m == m, ]
  isTRUE(any(abs(y$est - est) <= 0.011 & abs(y$lo - lo) <= 0.011 & abs(y$hi - hi) <= 0.011, na.rm = TRUE))
}, cand$review_id, cand$m, cand$est, cand$lo, cand$hi)
cat("revisiones de muestra:", length(revs), "\n")
cat("frases binarias en su última versión <= 2019:", nrow(cand), "\n")
cat("enlazadas a un metanálisis por efecto e IC (tolerancia 0,01):", sum(cand$enlazado),
    sprintf("(%.0f %%)\n", 100 * mean(cand$enlazado)))
cat("revisiones con al menos una frase enlazada:", length(unique(cand$review_id[cand$enlazado])), "\n")
print(table(cand$certeza[cand$enlazado]))
