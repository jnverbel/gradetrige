# Cochrane human-truth set: engine predictions (protocol section 5).
# Reads the eligible cases and the baseline certainty (an input); never the
# sealed outcome labels.
#
# Usage, from the repository root:
#   Rscript analysis/22-cochrane-motor.R --conjunto desarrollo|confirmatorio [--fuente resumen|tabla]
# With --fuente tabla the profile takes the levels the authors' footnotes give
# for risk of bias, indirectness and publication bias in the earlier version
# (the domains the engine does not judge), and falls back to the calibration
# below when a footnote leaves a level unknown. The engine's own imprecision and
# inconsistency levels, before and after the update, are kept for the
# domain-level comparison with the authors.

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})

a <- commandArgs(TRUE); i <- match("--conjunto", a)
CONJUNTO <- if (is.na(i)) NA else a[i + 1L]
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
j <- match("--fuente", a); FUENTE <- if (is.na(j)) "resumen" else a[j + 1L]
if (!FUENTE %in% c("resumen", "tabla")) stop("--fuente resumen|tabla", call. = FALSE)
SUFIJO <- if (FUENTE == "tabla") "-tabla" else ""
dir_c <- file.path("analysis", "data", "cochrane", paste0(CONJUNTO, SUFIJO))
eleg <- readRDS(file.path(dir_c, "elegibles.rds"))
base_cert <- readRDS(file.path(dir_c, "certeza-base.rds"))
reglas <- load_grade_rules("default")
NIVELES <- c("very_low", "low", "moderate", "high")   # GRADE_TIERS order: index 1 to 4

efectos <- function(x, medida) {
  es <- metafor::escalc(measure = medida, ai = x$e1, n1i = x$n1, ci = x$e2, n2i = x$n2,
                        add = 0.5, to = "only0", drop00 = TRUE)
  ok <- is.finite(es$yi) & is.finite(es$vi) & es$vi > 0
  data.frame(yi = as.numeric(es$yi[ok]), sei = sqrt(as.numeric(es$vi[ok])), ni = (x$n1 + x$n2)[ok])
}
meta <- function(x, medida) { e <- efectos(x, medida); analyse_meta(e$yi, e$sei, ni = e$ni, measure = medida) }

# Profile whose engine baseline equals the stated certainty: the missing levels
# go to risk of bias (down to -2), then to indirectness (down to -2).
perfil_calibrado <- function(m0, riesgo, objetivo) {
  prof <- function(rob, ind) grade_profile("high", risk_of_bias = rob, indirectness = ind, baseline_risk = riesgo)
  nivel_motor <- function(p) rate_grade_outcome(m0, p, rules = reglas, target = "null")$tier_index
  p0 <- prof(0L, 0L)
  falta <- match(objetivo, NIVELES) - nivel_motor(p0)
  if (falta >= 0L) return(list(perfil = p0, calibracion = if (falta == 0L) "exacta" else "motor_por_debajo"))
  rob <- max(-2L, falta); ind <- max(-2L, falta - rob)
  p <- prof(as.integer(rob), as.integer(ind))
  list(perfil = p, calibracion = if (nivel_motor(p) == match(objetivo, NIVELES)) "exacta" else "no_alcanzada")
}

# Profile from the authors' footnotes for the domains the engine does not judge.
perfil_notas <- function(fila, riesgo) {
  v <- c(fila$base_riesgo_sesgo, fila$base_indirecto, fila$base_publicacion)
  if (is.null(v) || length(v) != 3L || anyNA(v)) return(NULL)
  v <- -pmin(2L, as.integer(v))
  grade_profile("high", risk_of_bias = v[1], indirectness = v[2], publication_bias = v[3], baseline_risk = riesgo)
}

filas <- lapply(names(eleg), function(id) {
  z <- eleg[[id]]
  fila_base <- base_cert[match(id, base_cert$case_id), ]
  objetivo <- fila_base$certeza_base
  m0 <- tryCatch(meta(z$base, z$medida), error = function(e) NULL)
  if (is.null(m0) || m0$k < 2) return(data.frame(case_id = id, motivo = "linea_base_no_analizable"))
  riesgo <- sum(z$base$e2) / sum(z$base$n2)
  if (!is.finite(riesgo) || riesgo <= 0 || riesgo >= 1) riesgo <- NULL
  pn <- if (FUENTE == "tabla") perfil_notas(fila_base, riesgo) else NULL
  cal <- if (!is.null(pn)) list(perfil = pn, calibracion = "notas") else perfil_calibrado(m0, riesgo, objetivo)
  r0 <- rate_grade_outcome(m0, cal$perfil, rules = reglas, target = "null")
  s <- surveil_outcome(m0, n_new = z$n_new, profile = cal$perfil, rules = reglas, target = "null", engine = "cpp")
  pc <- s$prediction$p_certainty
  base_motor <- s$prediction$certainty_baseline
  m1 <- tryCatch(meta(z$posterior, z$medida), error = function(e) NULL)
  au <- if (is.null(m1)) NULL else audit_grade_update(m0, m1, profile = cal$perfil, rules = reglas, target = "null")
  r1 <- if (is.null(m1)) NULL else rate_grade_outcome(m1, cal$perfil, rules = reglas, target = "null")
  data.frame(
    case_id = id, review_id = z$review_id, origen = z$origen, motivo = "ok",
    calibracion = cal$calibracion, certeza_base_motor = base_motor,
    p_cambio_certeza = 1 - unname(pc[base_motor]),
    p_cambio_ic = s$prediction$p_statistical_ci_change,
    razon_participantes = sum(z$n_new) / sum(z$base$n1 + z$base$n2),
    razon_estudios = z$k_new / z$k_prev,
    cambio_ic_observado = if (is.null(m1)) NA else as.numeric(m0$excludes_threshold != m1$excludes_threshold),
    certeza_motor_posterior = if (is.null(au)) NA else au$certainty_updated,
    imp_motor_base = r0$domains$imprecision, inc_motor_base = r0$domains$inconsistency,
    imp_motor_posterior = if (is.null(r1)) NA else r1$domains$imprecision,
    inc_motor_posterior = if (is.null(r1)) NA else r1$domains$inconsistency,
    stringsAsFactors = FALSE
  )
})
pred <- do.call(rbind, lapply(filas, function(f) { f[setdiff(c("case_id", "review_id", "origen", "motivo", "calibracion",
  "certeza_base_motor", "p_cambio_certeza", "p_cambio_ic", "razon_participantes", "razon_estudios",
  "cambio_ic_observado", "certeza_motor_posterior", "imp_motor_base", "inc_motor_base", "imp_motor_posterior",
  "inc_motor_posterior"), names(f))] <- NA; f }))
ruta <- file.path(dir_c, "predicciones.rds")
saveRDS(pred, ruta)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
registro <- c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s",
          length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  sprintf("conjunto: %s", CONJUNTO),
  sprintf("fuente: %s", FUENTE),
  sprintf("sha256_elegibles_leidos: %s", digest(file = file.path(dir_c, "elegibles.rds"), algo = "sha256")),
  sprintf("casos: %d; analizados: %d", nrow(pred), sum(pred$motivo == "ok")),
  sprintf("calibracion_%s: %d", names(table(pred$calibracion)), as.integer(table(pred$calibracion))),
  sprintf("sha256_predicciones: %s", digest(file = ruta, algo = "sha256"))
)
writeLines(registro, file.path("analysis", "resultados", sprintf("cochrane-motor-%s%s-registro.txt", CONJUNTO, SUFIJO)))
cat(registro, sep = "\n")
