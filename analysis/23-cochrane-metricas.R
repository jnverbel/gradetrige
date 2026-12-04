# Cochrane human-truth set: the only script that opens the sealed labels
# (protocol section 7). Descriptive: no hypothesis is tested.
#
# Usage, from the repository root:
#   Rscript analysis/23-cochrane-metricas.R --conjunto desarrollo|confirmatorio

suppressPackageStartupMessages(library(digest))
source("analysis/lib-metricas.R")
set.seed(20261202)
B <- 2000L

a <- commandArgs(TRUE); i <- match("--conjunto", a)
CONJUNTO <- if (is.na(i)) NA else a[i + 1L]
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
dir_c <- file.path("analysis", "data", "cochrane", CONJUNTO)
NIVELES <- c("very_low", "low", "moderate", "high")

pred <- readRDS(file.path(dir_c, "predicciones.rds"))
base <- readRDS(file.path(dir_c, "certeza-base.rds"))
sello <- readRDS(file.path(dir_c, "etiquetas-selladas.rds"))
d <- merge(merge(pred[pred$motivo == "ok", ], base), sello)
d$y <- d$certeza_resultado != d$certeza_base
d$grupo <- d$review_id

kappa_lineal <- function(a, b) {
  a <- match(a, NIVELES); b <- match(b, NIVELES); ok <- !is.na(a) & !is.na(b); a <- a[ok]; b <- b[ok]
  if (!length(a)) return(NA_real_)
  w <- 1 - abs(outer(1:4, 1:4, "-")) / 3
  o <- table(factor(a, 1:4), factor(b, 1:4)) / length(a)
  e <- outer(rowSums(o), colSums(o))
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}

tablas <- list()
subconjuntos <- list(todos = rep(TRUE, nrow(d)), calibracion_exacta = d$calibracion == "exacta",
                     instantanea = d$origen == "instantanea", pares_2019 = d$origen == "pares_2019")
for (nm in names(subconjuntos)) {
  x <- d[subconjuntos[[nm]], ]
  if (nrow(x) < 5 || length(unique(x$y)) < 2) {
    tablas[[nm]] <- data.frame(subconjunto = nm, metrica = c("n", "eventos"), estimacion = c(nrow(x), sum(x$y)),
                               ic_inf = NA, ic_sup = NA)
    next
  }
  f <- function(z) c(
    metricas(z$p_cambio_certeza, z$y),
    auc_cambio_ic = auc(z$p_cambio_ic, z$y),
    auc_razon_participantes = auc(z$razon_participantes, z$y),
    auc_razon_estudios = auc(z$razon_estudios, z$y),
    auc_cambio_ic_observado = auc(z$cambio_ic_observado, z$y),
    dif_auc_vs_cambio_ic = auc(z$p_cambio_certeza, z$y) - auc(z$p_cambio_ic, z$y),
    dif_auc_vs_razon_participantes = auc(z$p_cambio_certeza, z$y) - auc(z$razon_participantes, z$y),
    dif_auc_vs_razon_estudios = auc(z$p_cambio_certeza, z$y) - auc(z$razon_estudios, z$y),
    acuerdo_exacto_motor_humano_posterior = mean(z$certeza_motor_posterior == z$certeza_resultado, na.rm = TRUE),
    kappa_lineal_motor_humano_posterior = kappa_lineal(z$certeza_motor_posterior, z$certeza_resultado)
  )
  t <- ic_cluster(x[c("grupo", "y", "p_cambio_certeza", "p_cambio_ic", "razon_participantes", "razon_estudios",
                      "cambio_ic_observado", "certeza_motor_posterior", "certeza_resultado")], f)
  t$subconjunto <- nm
  tablas[[nm]] <- t
}
tab <- do.call(rbind, tablas)[, c("subconjunto", "metrica", "estimacion", "ic_inf", "ic_sup")]
dir.create("analysis/resultados", showWarnings = FALSE)
ruta <- file.path("analysis", "resultados", sprintf("cochrane-%s-metricas.csv", CONJUNTO))
utils::write.csv(tab, ruta, row.names = FALSE)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s",
          length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  sprintf("conjunto: %s", CONJUNTO),
  sprintf("sha256_%s: %s", c("predicciones", "certeza-base", "etiquetas-selladas"),
          vapply(file.path(dir_c, c("predicciones.rds", "certeza-base.rds", "etiquetas-selladas.rds")),
                 function(f) digest(file = f, algo = "sha256"), "")),
  sprintf("desenlaces: %d; cambios de certeza: %d", nrow(d), sum(d$y))
), file.path("analysis", "resultados", sprintf("cochrane-metricas-%s-registro.txt", CONJUNTO)))
print(tab, digits = 3, row.names = FALSE)
