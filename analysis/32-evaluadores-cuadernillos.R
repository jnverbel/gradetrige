# Blinded rater study: booklets (protocol sections 3 and 4).
# One PDF per rater and session, packets in an order of their own:
#   session 1: baseline evidence, plus the number and sizes of the new studies
#   session 2: updated evidence (baseline plus new studies)
# Calibration booklets (C01-C10) are shared by all raters.
# Repeats: in session 2, ten packets per panel show their baseline evidence
# again, in place of the update, so no booklet
# holds two versions of one meta-analysis. They measure how often a rating moves
# between sessions with no new evidence, and leave the session-2 analyses.
# The key stays in clave-repetidos.csv.
# Masking: COVID-NMA drug names are replaced by "Drug (masked)", so the trials
# cannot be recognised from the comparison.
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

N_REPETIDOS <- 10L
comparacion_visible <- function(p) if (p$medida == "RR") "Drug (masked) vs control, 28-day mortality" else p$comparacion

# `contenido`: "base" or "actualizado"; `sesion`: the session printed; `id`: the identifier printed.
pagina <- function(p, contenido, sesion, id = p$paquete) {
  filas <- if (contenido == "base") p$base else rbind(p$base, p$nuevos)
  r <- if (contenido == "base") p$resumen_base else p$resumen_actualizado
  med <- p$medida
  op <- graphics::par(mar = c(4, 1, 3, 1), cex = 1.05)
  on.exit(graphics::par(op))
  layout(matrix(1:2, 2), heights = c(0.56, 0.44))
  rob <- ifelse(is.na(filas$alto_riesgo), "unclear", ifelse(filas$alto_riesgo, "high", "not high"))
  etiquetas <- sprintf("%s (%s), n = %s, RoB %s", filas$rotulo, round(filas$fecha), round(filas$ni), rob)
  k <- nrow(filas)
  metafor::forest(filas$yi, sei = filas$sei, slab = etiquetas, ylim = c(-2, k + 3), rows = k:1,
                  header = c("Study (year), size, risk of bias", if (med == "RR") "RR [95% CI]" else "SMD [95% CI]"),
                  atransf = if (med == "RR") exp else NULL, refline = 0, xlab = if (med == "RR") "Risk ratio (log scale)" else "Standardised mean difference",
                  main = sprintf("Packet %s, session %d", id, sesion))
  # Pooled diamond and prediction interval from the same summary printed below.
  metafor::addpoly(x = r$estimacion, ci.lb = r$ic_inf, ci.ub = r$ic_sup, pi.lb = r$ip_inf, pi.ub = r$ip_sup,
                   rows = -1, mlab = "Pooled, random effects (bar: prediction interval)",
                   atransf = if (med == "RR") exp else FALSE)
  graphics::plot.new()
  linea <- function(y, txt) graphics::text(0, y, txt, adj = 0, cex = 1.05)
  linea(0.96, sprintf("Comparison: %s", comparacion_visible(p)))
  linea(0.85, sprintf("Pooled %s (random effects): %s [95%% CI %s to %s]; prediction interval %s to %s",
                      med, fmt(escala(med, r$estimacion)), fmt(escala(med, r$ic_inf)), fmt(escala(med, r$ic_sup)),
                      fmt(escala(med, r$ip_inf)), fmt(escala(med, r$ip_sup))))
  linea(0.74, sprintf("k = %d studies; %s participants; I2 = %s%%; tau2 = %s", r$k, format(round(r$participantes), big.mark = ","),
                      fmt(100 * r$i2, 0), fmt(r$tau2, 3)))
  linea(0.63, "(I2 comes from Cochran's Q and tau2 from REML; with few studies they can disagree.)")
  linea(0.52, if (med == "RR") sprintf("Decision threshold: risk difference of %s (2 per 100) at a baseline risk of %s per 1,000",
                                       fmt(p$umbral), round(1000 * p$riesgo_basal))
              else sprintf("Decision threshold: SMD of %s in either direction", fmt(p$umbral)))
  linea(0.41, sprintf("Context only, not rated: risk of bias high in %d, not high in %d, not reported in %d of %d studies.",
                      sum(filas$alto_riesgo %in% TRUE), sum(filas$alto_riesgo %in% FALSE), sum(is.na(filas$alto_riesgo)), nrow(filas)))
  if (sesion == 1L) linea(0.30, sprintf("New studies about to be added: %d, with %s participants.",
                                        length(p$nuevos_tamanos), paste(round(p$nuevos_tamanos), collapse = ", ")))
  linea(0.17, "Rate imprecision and inconsistency against the threshold above: 0, -1 or -2 each, with a one-line reason.")
  if (sesion == 1L) linea(0.05, "Forecast (0-100): chance that the two-domain certainty (high minus both) changes once the new studies are added.")
}

# `filas`: data frame with columns mostrado (identifier printed), paquete (source) and contenido.
cuadernillo <- function(filas, sesion, ruta) {
  grDevices::pdf(ruta, width = 11.7, height = 8.3)
  for (i in seq_len(nrow(filas))) pagina(lee(filas$paquete[i]), filas$contenido[i], sesion, filas$mostrado[i])
  grDevices::dev.off()
  digest(file = ruta, algo = "sha256")
}

huellas <- character(0); ordenes <- list()
cal <- sort(clave$paquete[clave$uso == "calibracion"])
for (s in 1:2) huellas[sprintf("calibracion-sesion%d", s)] <-
  cuadernillo(data.frame(mostrado = cal, paquete = cal, contenido = c("base", "actualizado")[s]), s,
              file.path(dir_s, sprintf("calibracion-sesion%d.pdf", s)))
repetidos <- list()
for (panel in c("A", "B")) {
  ids <- clave$paquete[clave$uso == "estudio" & clave$panel == panel]
  rep_ids <- sort(sample(ids, N_REPETIDOS))
  repetidos[[panel]] <- data.frame(panel = panel, paquete = rep_ids)
  # Session 2 shows every packet under a new random code, shared by the panel,
  # so no session-2 page can be matched to a session-1 answer by its identifier.
  codigo_s2 <- stats::setNames(sprintf("%s-%03d", if (panel == "A") "R" else "T", sample(100:999, length(ids))), ids)
  for (ev in 1:3) for (s in 1:2) {
    nombre <- sprintf("panel%s-evaluador%d-sesion%d", panel, ev, s)
    filas <- data.frame(mostrado = if (s == 1L) ids else unname(codigo_s2[ids]), paquete = ids,
                        contenido = c("base", "actualizado")[s])
    if (s == 2L) filas$contenido[filas$paquete %in% rep_ids] <- "base"
    filas <- filas[sample.int(nrow(filas)), ]
    ordenes[[nombre]] <- data.frame(cuadernillo = nombre, posicion = seq_len(nrow(filas)), filas)
    huellas[nombre] <- cuadernillo(filas, s, file.path(dir_s, paste0(nombre, ".pdf")))
  }
}
utils::write.csv(do.call(rbind, ordenes), file.path(dir_s, "ordenes.csv"), row.names = FALSE)
utils::write.csv(do.call(rbind, repetidos), file.path(dir_p, "clave-repetidos.csv"), row.names = FALSE)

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
