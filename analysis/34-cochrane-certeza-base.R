# Baseline certainty as a single-variable comparator in the Cochrane sets.
#
# Post hoc: added on 7 December 2026, after the confirmatory results were known.
# The direction is not estimated from these data. It is fixed from Djulbegovic et al.
# (J Eval Clin Pract 2022;28:353-362): the lower the baseline certainty, the more
# likely a change. No model is fitted and no other coding is tried.
#
# Usage, from the repository root, after 22-cochrane-motor.R:
#   Rscript analysis/34-cochrane-certeza-base.R

suppressPackageStartupMessages(library(digest))
source("analysis/lib-metricas.R")
B <- 2000L
NIVELES <- c("very_low", "low", "moderate", "high")

analizar <- function(conjunto) {
  set.seed(20261202)
  dir_c <- file.path("analysis", "data", "cochrane", paste0(conjunto, "-tabla"))
  archivos <- file.path(dir_c, c("predicciones.rds", "certeza-base.rds", "etiquetas-selladas.rds"))
  pred <- readRDS(archivos[1])
  d <- merge(merge(pred[pred$motivo == "ok", ], readRDS(archivos[2])), readRDS(archivos[3]))
  stopifnot(nrow(d) > 0, !anyDuplicated(d$case_id), all(d$certeza_base %in% NIVELES))
  d$y <- d$certeza_resultado != d$certeza_base
  d$grupo <- d$review_id
  d$baja_certeza <- -match(d$certeza_base, NIVELES)

  f <- function(z) c(
    auc_motor = auc(z$p_cambio_certeza, z$y),
    auc_certeza_base = auc(z$baja_certeza, z$y),
    dif_auc_motor_vs_certeza_base = auc(z$p_cambio_certeza, z$y) - auc(z$baja_certeza, z$y)
  )
  t <- ic_cluster(d[c("grupo", "y", "p_cambio_certeza", "baja_certeza")], f)
  por_nivel <- do.call(rbind, lapply(NIVELES, function(n) {
    x <- d$y[d$certeza_base == n]
    data.frame(metrica = paste0(c("n_", "cambios_"), n), estimacion = c(length(x), sum(x)), ic_inf = NA, ic_sup = NA)
  }))
  list(
    tabla = cbind(conjunto = conjunto, rbind(
      data.frame(metrica = c("n", "eventos"), estimacion = c(nrow(d), sum(d$y)), ic_inf = NA, ic_sup = NA), t, por_nivel)),
    huellas = sprintf("sha256_%s_%s: %s", conjunto, basename(archivos),
                      vapply(archivos, function(a) digest(file = a, algo = "sha256"), ""))
  )
}

r <- lapply(c("desarrollo", "confirmatorio"), analizar)
tab <- do.call(rbind, lapply(r, `[[`, "tabla"))
utils::write.csv(tab, "analysis/resultados/cochrane-certeza-base.csv", row.names = FALSE)
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", system2("git", c("rev-parse", "HEAD"), stdout = TRUE)),
  "analisis: posterior a los resultados (no prefijado)",
  unlist(lapply(r, `[[`, "huellas"))
), "analysis/resultados/cochrane-certeza-base-registro.txt")
print(tab, digits = 3, row.names = FALSE)
