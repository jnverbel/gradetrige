# Cochrane human-truth set: the only script that opens the sealed labels
# (protocol section 7). Descriptive: no hypothesis is tested.
#
# Usage, from the repository root:
#   Rscript analysis/23-cochrane-metricas.R --conjunto desarrollo|confirmatorio [--fuente resumen|tabla]
# With --fuente tabla two more outcomes come from the authors' footnotes:
#   y_dos: the levels the authors downgrade for imprecision plus inconsistency
#          change between versions (the part of certainty the engine judges);
#   agreement, per domain, between the engine and the authors (0, 1, 2 levels
#   down), in the earlier version and in the later one.

suppressPackageStartupMessages(library(digest))
source("analysis/lib-metricas.R")
set.seed(20261202)
B <- 2000L

a <- commandArgs(TRUE); i <- match("--conjunto", a)
CONJUNTO <- if (is.na(i)) NA else a[i + 1L]
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
j <- match("--fuente", a); FUENTE <- if (is.na(j)) "resumen" else a[j + 1L]
if (!FUENTE %in% c("resumen", "tabla")) stop("--fuente resumen|tabla", call. = FALSE)
SUFIJO <- if (FUENTE == "tabla") "-tabla" else ""
dir_c <- file.path("analysis", "data", "cochrane", paste0(CONJUNTO, SUFIJO))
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
                     instantanea = d$origen == "instantanea", pares_2019 = d$origen == "pares_2019",
                     reconstruida = d$origen == "reconstruida", pdf = d$origen == "pdf")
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
if (FUENTE == "tabla") {
  kap <- function(a, b) {   # linear-weighted kappa on 0, 1, 2 levels down
    ok <- !is.na(a) & !is.na(b); a <- pmin(2, a[ok]); b <- pmin(2, b[ok])
    if (length(a) < 5) return(NA_real_)
    w <- 1 - abs(outer(0:2, 0:2, "-")) / 2
    o <- table(factor(a, 0:2), factor(b, 0:2)) / length(a); e <- outer(rowSums(o), colSums(o))
    if (sum(w * e) == 1) return(NA_real_)
    (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
  }
  d$dos_base <- d$base_imprecision + d$base_inconsistencia
  d$dos_res <- d$resultado_imprecision + d$resultado_inconsistencia
  d$y_dos <- d$dos_res != d$dos_base
  x <- d[!is.na(d$y_dos), ]
  g <- function(z) c(
    auc_dos_dominios = auc(z$p_cambio_certeza, z$y_dos),
    auc_dos_cambio_ic = auc(z$p_cambio_ic, z$y_dos),
    auc_dos_razon_participantes = auc(z$razon_participantes, z$y_dos),
    dif_auc_dos_vs_razon_participantes = auc(z$p_cambio_certeza, z$y_dos) - auc(z$razon_participantes, z$y_dos),
    dif_auc_dos_vs_cambio_ic = auc(z$p_cambio_certeza, z$y_dos) - auc(z$p_cambio_ic, z$y_dos),
    auc_dos_cambio_motor_observado = auc(as.numeric((z$imp_motor_posterior + z$inc_motor_posterior) !=
                                                      (z$imp_motor_base + z$inc_motor_base)), z$y_dos),
    kappa_imprecision_base = kap(-z$imp_motor_base, z$base_imprecision),
    kappa_inconsistencia_base = kap(-z$inc_motor_base, z$base_inconsistencia),
    kappa_imprecision_posterior = kap(-z$imp_motor_posterior, z$resultado_imprecision),
    kappa_inconsistencia_posterior = kap(-z$inc_motor_posterior, z$resultado_inconsistencia),
    acuerdo_imprecision_base = mean(pmin(2, -z$imp_motor_base) == pmin(2, z$base_imprecision), na.rm = TRUE),
    acuerdo_inconsistencia_base = mean(pmin(2, -z$inc_motor_base) == pmin(2, z$base_inconsistencia), na.rm = TRUE)
  )
  t2 <- ic_cluster(x[c("grupo", "y_dos", "p_cambio_certeza", "p_cambio_ic", "razon_participantes", "imp_motor_base",
                       "inc_motor_base", "imp_motor_posterior", "inc_motor_posterior", "base_imprecision",
                       "base_inconsistencia", "resultado_imprecision", "resultado_inconsistencia")], g)
  t2$subconjunto <- "dominios"
  tab <- rbind(tab, t2[, names(tab)],
               data.frame(subconjunto = "dominios", metrica = c("n_dominios", "eventos_dos_dominios"),
                          estimacion = c(nrow(x), sum(x$y_dos)), ic_inf = NA, ic_sup = NA))
}
f_gem1 <- file.path(dir_c, "gemini-corrida1.rds")
f_gem2 <- file.path(dir_c, "gemini-corrida2.rds")
if (file.exists(f_gem1)) {
  g1 <- readRDS(f_gem1)
  d$p_gemini <- g1$p_gemini[match(d$case_id, g1$case_id)]
  xg <- d[!is.na(d$p_gemini), ]
  if (nrow(xg) >= 5 && length(unique(xg$y)) >= 2) {
    fg <- function(z) c(
      metricas(z$p_gemini, z$y),
      dif_auc_motor_vs_gemini = auc(z$p_cambio_certeza, z$y) - auc(z$p_gemini, z$y)
    )
    tg <- ic_cluster(xg[c("grupo", "y", "p_cambio_certeza", "p_gemini")], fg)
    tg$subconjunto <- "gemini"
    tab <- rbind(tab, tg[, names(tab)])
  }
  if (FUENTE == "tabla") {
    xgd <- d[!is.na(d$p_gemini) & !is.na(d$y_dos), ]
    if (nrow(xgd) >= 5 && length(unique(xgd$y_dos)) >= 2) {
      fgd <- function(z) c(
        auc_dos_gemini = auc(z$p_gemini, z$y_dos),
        dif_auc_dos_motor_vs_gemini = auc(z$p_cambio_certeza, z$y_dos) - auc(z$p_gemini, z$y_dos)
      )
      tgd <- ic_cluster(xgd[c("grupo", "y_dos", "p_cambio_certeza", "p_gemini")], fgd)
      tgd$subconjunto <- "gemini_dominios"
      tab <- rbind(tab, tgd[, names(tab)])
    }
  }
  if (file.exists(f_gem2)) {
    g2 <- readRDS(f_gem2)
    m <- merge(g1[c("case_id", "p_gemini")], g2[c("case_id", "p_gemini")], by = "case_id", suffixes = c("1", "2"))
    m <- m[!is.na(m$p_gemini1) & !is.na(m$p_gemini2), ]
    if (nrow(m) >= 2) {
      dif_rep <- abs(m$p_gemini1 - m$p_gemini2)
      tab <- rbind(tab, data.frame(
        subconjunto = "gemini_repetibilidad",
        metrica = c("n_pares", "cor_pearson", "dif_abs_media", "dif_abs_max"),
        estimacion = c(nrow(m), stats::cor(m$p_gemini1, m$p_gemini2), mean(dif_rep), max(dif_rep)),
        ic_inf = NA, ic_sup = NA
      ))
    }
  }
}
dir.create("analysis/resultados", showWarnings = FALSE)
ruta <- file.path("analysis", "resultados", sprintf("cochrane-%s%s-metricas.csv", CONJUNTO, SUFIJO))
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
), file.path("analysis", "resultados", sprintf("cochrane-metricas-%s%s-registro.txt", CONJUNTO, SUFIJO)))
print(tab, digits = 3, row.names = FALSE)
