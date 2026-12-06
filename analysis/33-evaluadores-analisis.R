# Blinded rater study: registered analysis (protocol section 5).
#
# Modes, from the repository root:
#   Rscript analysis/33-evaluadores-analisis.R --plantillas   response templates, one per booklet
#   Rscript analysis/33-evaluadores-analisis.R --ensayo       rehearsal on simulated responses (not data)
#   Rscript analysis/33-evaluadores-analisis.R --control      control: consensus equal to the engine; also
#                                                             checks the desirable direction does not matter;
#                                                             writes analysis/resultados/evaluadores-control.txt
#   Rscript analysis/33-evaluadores-analisis.R                the registered analysis on real responses
#
# Responses: analysis/data/evaluadores/respuestas/<booklet>.csv with columns
#   codigo (the identifier printed in that booklet), imprecision, inconsistencia
#   (0, -1, -2; empty if not rated), razon_imprecision, razon_inconsistencia
#   and, in session 1, pronostico (a number from 0 to 100).
#   Session-2 booklets print a new code per packet (R123 in panel A, T123 in panel B), so codes are mapped back
#   to packets through cuadernillos/ordenes.csv.
# Consensus: analysis/data/evaluadores/respuestas/consenso.csv with columns
#   paquete, sesion, imprecision, inconsistencia, one row per study packet and
#   session. The session-1 consensus is locked before any session-2 booklet is
#   sent; the session-2 consensus is formed with it in view.
# Two-domain certainty: high (4) plus both levels, floored at very low (1).
# Repeats (clave-repetidos.csv) show the baseline again in session 2: they
# measure repeatability and leave every session-2 analysis.
# Intervals are conditional on these raters: the bootstrap resamples
# meta-analyses; leaving one rater out at a time is a sensitivity analysis.

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-metricas.R")
a <- commandArgs(TRUE)
MODO <- if ("--plantillas" %in% a) "plantillas" else if ("--ensayo" %in% a) "ensayo" else
  if ("--control" %in% a) "control" else "registrado"
dir_p <- file.path("analysis", "data", "evaluadores")
clave <- utils::read.csv(file.path(dir_p, "clave-paquetes.csv"), stringsAsFactors = FALSE)
ordenes <- utils::read.csv(file.path(dir_p, "cuadernillos", "ordenes.csv"), stringsAsFactors = FALSE)
repetidos <- utils::read.csv(file.path(dir_p, "clave-repetidos.csv"), stringsAsFactors = FALSE)$paquete
estudio <- clave[clave$uso == "estudio", ]
estudio$base_datos <- sub(" \\|.*$", "", estudio$grupo)
sesion_de <- function(nm) as.integer(sub(".*sesion", "", nm))

if (MODO == "plantillas") {
  dir_r <- file.path(dir_p, "plantillas"); dir.create(dir_r, showWarnings = FALSE)
  plantilla <- function(ids, sesion, nombre) {
    x <- data.frame(posicion = seq_along(ids), codigo = ids, imprecision = "", inconsistencia = "",
                    razon_imprecision = "", razon_inconsistencia = "")
    if (sesion == 1L) x$pronostico <- ""
    utils::write.csv(x, file.path(dir_r, paste0(nombre, ".csv")), row.names = FALSE)
  }
  for (nm in unique(ordenes$cuadernillo)) plantilla(ordenes$mostrado[ordenes$cuadernillo == nm], sesion_de(nm), nm)
  cal <- sort(clave$paquete[clave$uso == "calibracion"])
  for (s in 1:2) plantilla(cal, s, sprintf("calibracion-sesion%d", s))
  cat(sprintf("plantillas: %d en %s\n", length(list.files(dir_r)), dir_r))
  quit(save = "no")
}

# ---- engine (identical in rehearsal and registered runs) -------------------------
reglas <- load_grade_rules("default")
perfil <- function(p) {
  if (p$medida == "RR") grade_profile("high", mid_lower = -p$umbral, mid_upper = p$umbral,
                                      baseline_risk = p$riesgo_basal, desirable_direction = "lower")
  else grade_profile("high", mid_lower = -p$umbral, mid_upper = p$umbral, desirable_direction = "higher")
}
motor <- do.call(rbind, lapply(estudio$paquete, function(id) {
  p <- readRDS(file.path(dir_p, "paquetes", paste0(id, ".rds")))
  m0 <- analyse_meta(p$base$yi, p$base$sei, ni = p$base$ni, measure = p$medida)
  todos <- rbind(p$base, p$nuevos)
  m1 <- analyse_meta(todos$yi, todos$sei, ni = todos$ni, measure = p$medida)
  pr <- perfil(p)
  r0 <- rate_grade_outcome(m0, pr, rules = reglas, target = "mid")
  r1 <- rate_grade_outcome(m1, pr, rules = reglas, target = "mid")
  s <- surveil_outcome(m0, n_new = p$nuevos_tamanos, profile = pr, rules = reglas, target = "mid", engine = "cpp")
  data.frame(paquete = id, imp_s1 = r0$domains$imprecision, inc_s1 = r0$domains$inconsistency,
             imp_s2 = r1$domains$imprecision, inc_s2 = r1$domains$inconsistency,
             p_motor = 1 - unname(s$prediction$p_certainty[r0$certainty]),
             p_cruce = s$prediction$p_statistical_ci_change,
             razon_participantes = sum(p$nuevos_tamanos) / sum(p$base$ni),
             razon_estudios = nrow(p$nuevos) / nrow(p$base))
}))
nivel <- function(imp, inc) pmax(1L, 4L + as.integer(imp) + as.integer(inc))

# ---- responses ----------------------------------------------------------------------
if (MODO %in% c("ensayo", "control")) {
  # Simulated raters: the engine's domain levels seen through noise, with a few
  # cells left empty. They exist only to exercise the code; nothing is a result.
  # In the control, the consensus equals the engine exactly.
  set.seed(1L)
  ruido <- function(x) pmin(0L, pmax(-2L, as.integer(x) + sample(c(-1L, 0L, 1L), length(x), TRUE, c(.15, .7, .15))))
  hueco <- function(x) { x[sample.int(length(x), 2L)] <- NA; x }
  verdad <- function(ids, s) {   # repeats show the baseline in session 2
    mo <- motor[match(ids, motor$paquete), ]; b <- s == 1 | ids %in% repetidos
    list(imp = ifelse(b, mo$imp_s1, mo$imp_s2), inc = ifelse(b, mo$inc_s1, mo$inc_s2))
  }
  resp <- list()
  for (nm in unique(ordenes$cuadernillo)) {
    ids <- ordenes$paquete[ordenes$cuadernillo == nm]; s <- sesion_de(nm); v <- verdad(ids, s)
    x <- data.frame(codigo = ordenes$mostrado[ordenes$cuadernillo == nm],
                    imprecision = hueco(ruido(v$imp)), inconsistencia = hueco(ruido(v$inc)))
    if (s == 1) x$pronostico <- hueco(round(100 * stats::plogis(stats::qlogis(pmin(pmax(motor$p_motor[match(ids, motor$paquete)], .02), .98)) +
                                                                   stats::rnorm(length(ids)))))
    resp[[nm]] <- x
  }
  cons <- do.call(rbind, lapply(1:2, function(s) { v <- verdad(motor$paquete, s)
    if (MODO == "control") data.frame(paquete = motor$paquete, sesion = s, imprecision = as.integer(v$imp), inconsistencia = as.integer(v$inc))
    else data.frame(paquete = motor$paquete, sesion = s, imprecision = ruido(v$imp), inconsistencia = ruido(v$inc)) }))
  salida <- file.path(dir_p, MODO)
} else {
  dir_r <- file.path(dir_p, "respuestas")
  resp <- lapply(stats::setNames(nm = unique(ordenes$cuadernillo)), function(nm)
    utils::read.csv(file.path(dir_r, paste0(nm, ".csv")), stringsAsFactors = FALSE))
  cons <- utils::read.csv(file.path(dir_r, "consenso.csv"), stringsAsFactors = FALSE)
  salida <- file.path("analysis", "resultados")
}
dir.create(salida, showWarnings = FALSE, recursive = TRUE)
valido <- function(x) all(is.na(x) | x %in% c(0, -1, -2))
falla <- function(...) stop(sprintf(...), call. = FALSE)
for (nm in names(resp)) {
  x <- resp[[nm]]; o <- ordenes[ordenes$cuadernillo == nm, ]
  necesarias <- c("codigo", "imprecision", "inconsistencia", if (sesion_de(nm) == 1L) "pronostico")
  if (length(setdiff(necesarias, names(x)))) falla("%s: missing columns: %s", nm, paste(setdiff(necesarias, names(x)), collapse = ", "))
  if (anyDuplicated(x$codigo)) falla("%s: duplicated codes", nm)
  if (!setequal(x$codigo, o$mostrado)) falla("%s: codes do not match the booklet", nm)
  if (!valido(x$imprecision) || !valido(x$inconsistencia)) falla("%s: levels must be 0, -1, -2 or empty", nm)
  if ("pronostico" %in% names(x)) {
    v <- suppressWarnings(as.numeric(x$pronostico))
    if (any(is.na(v) & !is.na(x$pronostico) & nzchar(as.character(x$pronostico))) || any(v < 0 | v > 100, na.rm = TRUE))
      falla("%s: forecasts must be numbers from 0 to 100", nm)
    x$pronostico <- v
  }
  x$paquete <- o$paquete[match(x$codigo, o$mostrado)]
  resp[[nm]] <- x
}
if (length(setdiff(c("paquete", "sesion", "imprecision", "inconsistencia"), names(cons)))) falla("consensus: missing columns")
if (!valido(cons$imprecision) || !valido(cons$inconsistencia)) falla("consensus: levels must be 0, -1, -2 or empty")
if (anyDuplicated(cons[c("paquete", "sesion")])) falla("consensus: duplicated rows")
falta <- setdiff(c(paste(estudio$paquete, 1), paste(estudio$paquete, 2)), paste(cons$paquete, cons$sesion))
if (length(falta)) falla("consensus: %d packet-session rows missing, e.g. %s", length(falta), falta[1])

# ---- Q-A: agreement -----------------------------------------------------------------
kappa_lineal <- function(a, b, niveles) {
  ok <- !is.na(a) & !is.na(b); a <- a[ok]; b <- b[ok]
  if (length(a) < 2) return(NA_real_)
  m <- length(niveles)
  w <- 1 - abs(outer(seq_len(m), seq_len(m), "-")) / (m - 1)
  o <- table(factor(a, niveles), factor(b, niveles)) / length(a)
  e <- outer(rowSums(o), colSums(o))
  if (1 - sum(w * e) == 0) return(NA_real_)
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}
# One row per packet and panel: the engine and the three raters on a scale.
# `que`: "certeza" (two-domain, 1-4), "imprecision" or "inconsistencia" (0, -1, -2).
ancho <- function(s, que = "certeza", tope_inc = FALSE) {
  do.call(rbind, lapply(c("A", "B"), function(panel) {
    ids <- estudio$paquete[estudio$panel == panel]
    if (s == 2) ids <- setdiff(ids, repetidos)
    mo <- motor[match(ids, motor$paquete), ]
    val <- function(imp, inc) {
      if (tope_inc) inc <- pmax(inc, -1L)
      switch(que, certeza = nivel(imp, inc), imprecision = imp, inconsistencia = inc)
    }
    ev <- sapply(1:3, function(j) {
      x <- resp[[sprintf("panel%s-evaluador%d-sesion%d", panel, j, s)]]
      x <- x[match(ids, x$paquete), ]
      val(x$imprecision, x$inconsistencia)
    })
    data.frame(paquete = ids, panel = panel, grupo = estudio$grupo[match(ids, estudio$paquete)],
               base_datos = estudio$base_datos[match(ids, estudio$paquete)],
               motor = val(mo[[paste0("imp_s", s)]], mo[[paste0("inc_s", s)]]), r1 = ev[, 1], r2 = ev[, 2], r3 = ev[, 3])
  }))
}
# `quitar`: c(panel, rater index) of one rater left out, for the sensitivity analysis.
acuerdo <- function(niveles, quitar = NULL) function(d) {
  por_panel <- sapply(split(d, d$panel), function(x) {
    r <- c("r1", "r2", "r3")
    if (!is.null(quitar) && x$panel[1] == quitar[1]) r <- setdiff(r, paste0("r", quitar[2]))
    pares <- utils::combn(r, 2, simplify = FALSE)
    c(er = mean(sapply(r, function(j) kappa_lineal(x$motor, x[[j]], niveles)), na.rm = TRUE),
      rr = mean(sapply(pares, function(pp) kappa_lineal(x[[pp[1]]], x[[pp[2]]], niveles)), na.rm = TRUE),
      n = nrow(x))
  })
  # A panel whose kappa cannot be computed in a replicate drops from that replicate's weights.
  pond <- function(v) { ok <- !is.na(v); if (!any(ok)) NA_real_ else sum(por_panel["n", ok] * v[ok]) / sum(por_panel["n", ok]) }
  er <- pond(por_panel["er", ]); rr <- pond(por_panel["rr", ])
  c(kappa_motor_evaluador = er, kappa_entre_evaluadores = rr, dif_kappa = er - rr)
}
por_evaluador <- function(d) {
  unlist(lapply(split(d, d$panel), function(x) sapply(c("r1", "r2", "r3"), function(j) kappa_lineal(x$motor, x[[j]], 1:4))))
}
B <- 2000L
qa_fila <- function(analisis, sesion, df, f, grupo = "grupo") {
  set.seed(20261203)
  df$grupo <- df[[grupo]]
  cbind(analisis = analisis, sesion = sesion, ic_cluster(df, f))
}
d2 <- ancho(2); d1 <- ancho(1)
qa <- rbind(
  qa_fila("principal", 2, d2, acuerdo(1:4)),
  qa_fila("principal", 1, d1, acuerdo(1:4)),
  qa_fila("imprecision", 2, ancho(2, "imprecision"), acuerdo(-2:0)),
  qa_fila("inconsistencia", 2, ancho(2, "inconsistencia"), acuerdo(-2:0)),
  qa_fila("inconsistencia_tope_-1", 2, ancho(2, tope_inc = TRUE), acuerdo(1:4)),
  qa_fila("sin_covid", 2, d2[d2$base_datos != "covid-nma", ], acuerdo(1:4)),
  qa_fila("remuestreo_por_base_de_datos", 2, d2, acuerdo(1:4), grupo = "base_datos"),
  qa_fila("por_evaluador", 2, d2, por_evaluador),
  do.call(rbind, lapply(c("A", "B"), function(pn) do.call(rbind, lapply(1:3, function(j)
    qa_fila(sprintf("sin_evaluador_%s%d", pn, j), 2, d2, acuerdo(1:4, quitar = c(pn, j)))))))
)

# ---- repeatability --------------------------------------------------------------------
repetib <- do.call(rbind, lapply(c("A", "B"), function(panel) do.call(rbind, lapply(1:3, function(j) {
  x1 <- resp[[sprintf("panel%s-evaluador%d-sesion1", panel, j)]]; x2 <- resp[[sprintf("panel%s-evaluador%d-sesion2", panel, j)]]
  ids <- intersect(repetidos, x1$paquete)
  c1 <- nivel(x1$imprecision, x1$inconsistencia)[match(ids, x1$paquete)]
  c2 <- nivel(x2$imprecision, x2$inconsistencia)[match(ids, x2$paquete)]
  data.frame(panel = panel, evaluador = j, n = sum(!is.na(c1) & !is.na(c2)), cambia = mean(c1 != c2, na.rm = TRUE))
}))))
cr1 <- cons[cons$sesion == 1 & cons$paquete %in% repetidos, ]; cr2 <- cons[cons$sesion == 2 & cons$paquete %in% repetidos, ]
cambio_consenso_repetidos <- mean(nivel(cr1$imprecision, cr1$inconsistencia) !=
                                    nivel(cr2$imprecision, cr2$inconsistencia)[match(cr1$paquete, cr2$paquete)], na.rm = TRUE)

# ---- Q-B: anticipation ----------------------------------------------------------------
aucn <- function(p, y) { ok <- !is.na(p) & !is.na(y); auc(p[ok], y[ok]) }
c1 <- cons[cons$sesion == 1, ]; c2 <- cons[cons$sesion == 2, ]
qb_d <- motor[!motor$paquete %in% repetidos, ]
qb_d$grupo <- estudio$grupo[match(qb_d$paquete, estudio$paquete)]
qb_d$base_datos <- estudio$base_datos[match(qb_d$paquete, estudio$paquete)]
qb_d$base_consenso <- nivel(c1$imprecision, c1$inconsistencia)[match(qb_d$paquete, c1$paquete)]
qb_d$y <- nivel(c2$imprecision, c2$inconsistencia)[match(qb_d$paquete, c2$paquete)] != qb_d$base_consenso
qb_d$base_motor <- nivel(qb_d$imp_s1, qb_d$inc_s1)
pron <- do.call(rbind, lapply(grep("sesion1$", names(resp), value = TRUE), function(nm) resp[[nm]][c("paquete", "pronostico")]))
qb_d$p_humanos <- as.numeric(tapply(pron$pronostico, pron$paquete, mean, na.rm = TRUE)[qb_d$paquete]) / 100
qb_d <- qb_d[!is.na(qb_d$y), ]
f_qb <- function(d) c(
  metricas(d$p_motor, d$y),
  auc_humanos = aucn(d$p_humanos, d$y),
  dif_auc_motor_menos_humanos = aucn(d$p_motor, d$y) - aucn(d$p_humanos, d$y),
  auc_cruce = aucn(d$p_cruce, d$y), auc_razon_participantes = aucn(d$razon_participantes, d$y),
  auc_razon_estudios = aucn(d$razon_estudios, d$y))
f_auc <- function(d) c(auc = aucn(d$p_motor, d$y), n = nrow(d), eventos = sum(d$y))
qb_fila <- function(analisis, df, f, grupo = "grupo") {
  set.seed(20261203); df$grupo <- df[[grupo]]
  cbind(analisis = analisis, ic_cluster(df, f))
}
qb <- rbind(
  qb_fila("principal", qb_d, f_qb),
  qb_fila("base_del_motor_igual_al_consenso", qb_d[qb_d$base_motor == qb_d$base_consenso, ], f_auc),
  qb_fila("sin_covid", qb_d[qb_d$base_datos != "covid-nma", ], f_auc),
  qb_fila("remuestreo_por_base_de_datos", qb_d, f_auc, grupo = "base_datos")
)

# ---- outputs ----------------------------------------------------------------------------
est <- function(t, an, met, ses = NULL) {
  r <- t[t$analisis == an & t$metrica == met & (if (is.null(ses)) TRUE else t$sesion == ses), ]
  sprintf("%.3f [%.3f, %.3f]", r$estimacion, r$ic_inf, r$ic_sup)
}
lb <- function(t, an, met, ses = NULL) t$ic_inf[t$analisis == an & t$metrica == met & (if (is.null(ses)) TRUE else t$sesion == ses)]
veredicto <- c(
  sprintf("Q-A (sesion 2): diferencia de kappa %s; no inferior (limite > -0.10): %s",
          est(qa, "principal", "dif_kappa", 2), lb(qa, "principal", "dif_kappa", 2) > -0.10),
  sprintf("Q-B: AUC del motor %s; sobre 0.60: %s; eventos %d de %d",
          est(qb, "principal", "auc"), lb(qb, "principal", "auc") > 0.60, sum(qb_d$y), nrow(qb_d)),
  sprintf("Repetibilidad: la certeza de un evaluador cambia sin evidencia nueva en %.3f de los repetidos (rango %.3f-%.3f); el consenso, en %.3f",
          stats::weighted.mean(repetib$cambia, repetib$n), min(repetib$cambia), max(repetib$cambia), cambio_consenso_repetidos))
pref <- if (MODO == "registrado") "" else paste0(toupper(MODO), "-")
utils::write.csv(qa, file.path(salida, paste0(pref, "evaluadores-acuerdo.csv")), row.names = FALSE)
utils::write.csv(qb, file.path(salida, paste0(pref, "evaluadores-anticipacion.csv")), row.names = FALSE)
utils::write.csv(repetib, file.path(salida, paste0(pref, "evaluadores-repetibilidad.csv")), row.names = FALSE)
writeLines(c(if (MODO != "registrado") "RESPUESTAS SIMULADAS: NO SON RESULTADOS", veredicto),
           file.path(salida, paste0(pref, "evaluadores-veredicto.txt")))
cat(veredicto, sep = "\n")

if (MODO == "control") {
  # The desirable direction must not change any two-domain certainty (Metapsy packets, baseline and update).
  mp <- estudio$paquete[estudio$base_datos != "covid-nma"]
  distinto <- sum(vapply(mp, function(id) {
    p <- readRDS(file.path(dir_p, "paquetes", paste0(id, ".rds")))
    todos <- rbind(p$base, p$nuevos)
    any(vapply(list(p$base, todos), function(x) {
      m <- analyse_meta(x$yi, x$sei, ni = x$ni, measure = "SMD")
      t <- vapply(c("higher", "lower"), function(dd) rate_grade_outcome(m, grade_profile("high", mid_lower = -p$umbral,
        mid_upper = p$umbral, desirable_direction = dd), rules = reglas, target = "mid")$tier_index, 0L)
      t[1] != t[2]
    }, logical(1)))
  }, logical(1)))
  git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
  writeLines(c(
    sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    sprintf("commit: %s", git("rev-parse", "HEAD")),
    sprintf("arbol_con_cambios: %s",
            length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
    "control: consenso igual al motor; evaluadores simulados con ruido (no son datos)",
    veredicto,
    sprintf("direccion_deseable: paquetes Metapsy %d, con certeza distinta entre higher y lower (base o actualizacion): %d",
            length(mp), distinto)
  ), file.path("analysis", "resultados", "evaluadores-control.txt"))
  cat(sprintf("direccion_deseable: %d de %d paquetes difieren\n", distinto, length(mp)))
}
