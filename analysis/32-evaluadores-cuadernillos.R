# Blinded rater study: booklets (protocol sections 3 and 4).
# One PDF per rater and session, packets in an order of their own:
#   session 1: baseline evidence, plus the number and sizes of the new studies
#   session 2: updated evidence (baseline plus new studies)
# Calibration booklets (C01-C10) are shared by all raters.
# Nothing from the engine appears in a booklet.
#
# Usage, from the repository root: Rscript analysis/32-evaluadores-cuadernillos.R

suppressPackageStartupMessages({
  library(metafor)
  library(digest)
})
set.seed(20261204L)
dir_p <- file.path("analysis", "data", "evaluadores")
dir_s <- file.path(dir_p, "cuadernillos")
dir.create(dir_s, recursive = TRUE, showWarnings = FALSE)
clave <- utils::read.csv(file.path(dir_p, "clave-paquetes.csv"), stringsAsFactors = FALSE)
lee <- function(id) readRDS(file.path(dir_p, "paquetes", paste0(id, ".rds")))

fmt <- function(x, d = 2) formatC(x, format = "f", digits = d)
escala <- function(med, x) if (med == "RR") exp(x) else x

pagina <- function(p, sesion) {
  filas <- if (sesion == 1L) p$base else rbind(p$base, p$nuevos)
  r <- if (sesion == 1L) p$resumen_base else p$resumen_actualizado
  med <- p$medida
  op <- graphics::par(mar = c(4, 1, 3, 1), cex = 1.05)
  on.exit(graphics::par(op))
  layout(matrix(1:2, 2), heights = c(0.62, 0.38))
  rob <- ifelse(is.na(filas$alto_riesgo), "unclear", ifelse(filas$alto_riesgo, "high", "not high"))
  etiquetas <- sprintf("%s (%s), n = %s, RoB %s", filas$rotulo, round(filas$fecha), round(filas$ni), rob)
  k <- nrow(filas)
  metafor::forest(filas$yi, sei = filas$sei, slab = etiquetas, ylim = c(-2, k + 3), rows = k:1,
                  header = c("Study (year), size, risk of bias", if (med == "RR") "RR [95% CI]" else "SMD [95% CI]"),
                  atransf = if (med == "RR") exp else NULL, refline = 0, xlab = if (med == "RR") "Risk ratio (log scale)" else "Standardised mean difference",
                  main = sprintf("Packet %s, session %d", p$paquete, sesion))
  # Pooled diamond and prediction interval from the same summary printed below.
  metafor::addpoly(x = r$estimacion, ci.lb = r$ic_inf, ci.ub = r$ic_sup, pi.lb = r$ip_inf, pi.ub = r$ip_sup,
                   rows = -1, mlab = "Pooled, random effects (bar: prediction interval)",
                   atransf = if (med == "RR") exp else FALSE)
  graphics::plot.new()
  linea <- function(y, txt) graphics::text(0, y, txt, adj = 0, cex = 1.05)
  linea(0.95, sprintf("Comparison: %s", p$comparacion))
  linea(0.80, sprintf("Pooled %s (random effects): %s [95%% CI %s to %s]; prediction interval %s to %s",
                      med, fmt(escala(med, r$estimacion)), fmt(escala(med, r$ic_inf)), fmt(escala(med, r$ic_sup)),
                      fmt(escala(med, r$ip_inf)), fmt(escala(med, r$ip_sup))))
  linea(0.66, sprintf("k = %d studies; %s participants; I2 = %s%%; tau2 = %s", r$k, format(round(r$participantes), big.mark = ","),
                      fmt(r$i2, 0), fmt(r$tau2, 3)))
  linea(0.52, if (med == "RR") sprintf("Decision threshold: risk difference of %s (2 per 100) at a baseline risk of %s per 1,000",
                                       fmt(p$umbral), round(1000 * p$riesgo_basal))
              else sprintf("Decision threshold: SMD of %s in either direction", fmt(p$umbral)))
  linea(0.38, sprintf("Context only, not rated: risk of bias high in %d, not high in %d, not reported in %d of %d studies.",
                      sum(filas$alto_riesgo %in% TRUE), sum(filas$alto_riesgo %in% FALSE), sum(is.na(filas$alto_riesgo)), nrow(filas)))
  if (sesion == 1L) linea(0.20, sprintf("New studies about to be added: %d, with %s participants.",
                                        length(p$nuevos_tamanos), paste(round(p$nuevos_tamanos), collapse = ", ")))
  linea(0.05, sprintf("Rate imprecision and inconsistency against the threshold above: 0, -1 or -2 each, with a one-line reason.%s",
                      if (sesion == 1L) " Then the forecast (0-100)." else ""))
}

cuadernillo <- function(ids, sesion, ruta) {
  grDevices::pdf(ruta, width = 11.7, height = 8.3)
  for (id in ids) pagina(lee(id), sesion)
  grDevices::dev.off()
  digest(file = ruta, algo = "sha256")
}

huellas <- character(0); ordenes <- list()
cal <- sort(clave$paquete[clave$uso == "calibracion"])
for (s in 1:2) huellas[sprintf("calibracion-sesion%d", s)] <- cuadernillo(cal, s, file.path(dir_s, sprintf("calibracion-sesion%d.pdf", s)))
for (panel in c("A", "B")) {
  ids <- clave$paquete[clave$uso == "estudio" & clave$panel == panel]
  for (ev in 1:3) for (s in 1:2) {
    nombre <- sprintf("panel%s-evaluador%d-sesion%d", panel, ev, s)
    orden <- sample(ids)
    ordenes[[nombre]] <- data.frame(cuadernillo = nombre, posicion = seq_along(orden), paquete = orden)
    huellas[nombre] <- cuadernillo(orden, s, file.path(dir_s, paste0(nombre, ".pdf")))
  }
}
utils::write.csv(do.call(rbind, ordenes), file.path(dir_s, "ordenes.csv"), row.names = FALSE)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
registro <- c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s",
          length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  "semilla: 20261204",
  sprintf("sha256_clave_leida: %s", digest(file = file.path(dir_p, "clave-paquetes.csv"), algo = "sha256")),
  sprintf("sha256_ordenes: %s", digest(file = file.path(dir_s, "ordenes.csv"), algo = "sha256")),
  sprintf("sha256 %s %s", names(huellas), huellas)
)
writeLines(registro, file.path("analysis", "resultados", "evaluadores-cuadernillos-registro.txt"))
cat(registro[1:6], sep = "\n")
