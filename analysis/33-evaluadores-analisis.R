# Blinded rater study: registered analysis (protocol section 5).
#
# Modes, from the repository root:
#   Rscript analysis/33-evaluadores-analisis.R --plantillas   response templates, one per booklet
#   Rscript analysis/33-evaluadores-analisis.R --ensayo       rehearsal on simulated responses (not data)
#   Rscript analysis/33-evaluadores-analisis.R                the registered analysis on real responses
#
# Responses: analysis/data/evaluadores/respuestas/<booklet>.csv with columns
#   paquete, imprecision, inconsistencia (0, -1, -2), razon_imprecision,
#   razon_inconsistencia and, in session 1, pronostico (0-100).
# Consensus: analysis/data/evaluadores/respuestas/consenso.csv with columns
#   paquete, sesion, imprecision, inconsistencia.
# Certainty from two domains: high (4) plus both levels, floored at very low (1).

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-metricas.R")
a <- commandArgs(TRUE)
MODO <- if ("--plantillas" %in% a) "plantillas" else if ("--ensayo" %in% a) "ensayo" else "registrado"
dir_p <- file.path("analysis", "data", "evaluadores")
clave <- utils::read.csv(file.path(dir_p, "clave-paquetes.csv"), stringsAsFactors = FALSE)
ordenes <- utils::read.csv(file.path(dir_p, "cuadernillos", "ordenes.csv"), stringsAsFactors = FALSE)
estudio <- clave[clave$uso == "estudio", ]

if (MODO == "plantillas") {
  dir_r <- file.path(dir_p, "plantillas"); dir.create(dir_r, showWarnings = FALSE)
  plantilla <- function(ids, sesion, nombre) {
    x <- data.frame(posicion = seq_along(ids), paquete = ids, imprecision = "", inconsistencia = "",
                    razon_imprecision = "", razon_inconsistencia = "")
    if (sesion == 1L) x$pronostico <- ""
    utils::write.csv(x, file.path(dir_r, paste0(nombre, ".csv")), row.names = FALSE)
  }
  for (nm in unique(ordenes$cuadernillo)) plantilla(ordenes$paquete[ordenes$cuadernillo == nm], as.integer(sub(".*sesion", "", nm)), nm)
  cal <- sort(clave$paquete[clave$uso == "calibracion"])
  for (s in 1:2) plantilla(cal, s, sprintf("calibracion-sesion%d", s))
  cat(sprintf("plantillas: %d en %s\n", length(list.files(dir_r)), dir_r))
  quit(save = "no")
}

# ---- engine (identical in rehearsal and registered runs) -------------------------
NIVELES <- c("very_low", "low", "moderate", "high")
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
  data.frame(paquete = id, motor_s1 = r0$tier_index, motor_s2 = r1$tier_index,
             motor_imp_s1 = r0$domains$imprecision, motor_inc_s1 = r0$domains$inconsistency,
             motor_imp_s2 = r1$domains$imprecision, motor_inc_s2 = r1$domains$inconsistency,
             p_motor = 1 - unname(s$prediction$p_certainty[r0$certainty]),
             p_cruce = s$prediction$p_statistical_ci_change,
             razon_participantes = sum(p$nuevos_tamanos) / sum(p$base$ni),
             razon_estudios = nrow(p$nuevos) / nrow(p$base))
}))
nivel <- function(imp, inc) pmax(1L, 4L + as.integer(imp) + as.integer(inc))

# ---- responses ----------------------------------------------------------------------
if (MODO == "ensayo") {
  # Simulated raters: the engine's two-domain certainty seen through noise.
  # They exist only to exercise the code; nothing here is a result.
  set.seed(1L)
  ruido <- function(x) pmin(0L, pmax(-2L, as.integer(x) + sample(c(-1L, 0L, 1L), length(x), TRUE, c(.15, .7, .15))))
  resp <- list()
  for (nm in unique(ordenes$cuadernillo)) {
    ids <- ordenes$paquete[ordenes$cuadernillo == nm]; s <- as.integer(sub(".*sesion", "", nm))
    mo <- motor[match(ids, motor$paquete), ]
    x <- data.frame(paquete = ids,
                    imprecision = ruido(if (s == 1) mo$motor_imp_s1 else mo$motor_imp_s2),
                    inconsistencia = ruido(if (s == 1) mo$motor_inc_s1 else mo$motor_inc_s2))
    if (s == 1) x$pronostico <- round(100 * stats::plogis(stats::qlogis(pmin(pmax(mo$p_motor, .02), .98)) + stats::rnorm(nrow(x), 0, 1)))
    resp[[nm]] <- x
  }
  cons <- do.call(rbind, lapply(1:2, function(s) {
    d <- motor
    data.frame(paquete = d$paquete, sesion = s,
               imprecision = ruido(if (s == 1) d$motor_imp_s1 else d$motor_imp_s2),
               inconsistencia = ruido(if (s == 1) d$motor_inc_s1 else d$motor_inc_s2))
  }))
  salida <- file.path(dir_p, "ensayo")
} else {
  dir_r <- file.path(dir_p, "respuestas")
  resp <- lapply(stats::setNames(nm = unique(ordenes$cuadernillo)), function(nm)
    utils::read.csv(file.path(dir_r, paste0(nm, ".csv")), stringsAsFactors = FALSE))
  cons <- utils::read.csv(file.path(dir_r, "consenso.csv"), stringsAsFactors = FALSE)
  salida <- file.path("analysis", "resultados")
}
dir.create(salida, showWarnings = FALSE, recursive = TRUE)
for (nm in names(resp)) {
  x <- resp[[nm]]
  stopifnot(setequal(x$paquete, ordenes$paquete[ordenes$cuadernillo == nm]),
            all(x$imprecision %in% c(0, -1, -2)), all(x$inconsistencia %in% c(0, -1, -2)))
}

# ---- Q-A: agreement -----------------------------------------------------------------
kappa_lineal <- function(a, b) {
  w <- 1 - abs(outer(1:4, 1:4, "-")) / 3
  o <- table(factor(a, 1:4), factor(b, 1:4)) / length(a)
  e <- outer(rowSums(o), colSums(o))
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}
ancho <- function(s) {
  do.call(rbind, lapply(c("A", "B"), function(panel) {
    ids <- estudio$paquete[estudio$panel == panel]
    ev <- sapply(1:3, function(j) {
      x <- resp[[sprintf("panel%s-evaluador%d-sesion%d", panel, j, s)]]
      x <- x[match(ids, x$paquete), ]
      nivel(x$imprecision, x$inconsistencia)
    })
    data.frame(paquete = ids, panel = panel, grupo = estudio$grupo[match(ids, estudio$paquete)],
               motor = motor[[paste0("motor_s", s)]][match(ids, motor$paquete)], r1 = ev[, 1], r2 = ev[, 2], r3 = ev[, 3])
  }))
}
dif_kappa <- function(d) {
  por_panel <- sapply(split(d, d$panel), function(x) {
    er <- mean(c(kappa_lineal(x$motor, x$r1), kappa_lineal(x$motor, x$r2), kappa_lineal(x$motor, x$r3)))
    rr <- mean(c(kappa_lineal(x$r1, x$r2), kappa_lineal(x$r1, x$r3), kappa_lineal(x$r2, x$r3)))
    c(er = er, rr = rr, n = nrow(x))
  })
  w <- por_panel["n", ] / sum(por_panel["n", ])
  c(kappa_motor_evaluador = sum(w * por_panel["er", ]), kappa_entre_evaluadores = sum(w * por_panel["rr", ]),
    dif_kappa = sum(w * (por_panel["er", ] - por_panel["rr", ])))
}
set.seed(20261203); B <- 2000L
qa <- rbind(cbind(sesion = 2, ic_cluster(ancho(2), dif_kappa)), cbind(sesion = 1, ic_cluster(ancho(1), dif_kappa)))

# ---- Q-B: anticipation ----------------------------------------------------------------
c1 <- cons[cons$sesion == 1, ]; c2 <- cons[cons$sesion == 2, ]
qb_d <- motor
qb_d$grupo <- estudio$grupo[match(qb_d$paquete, estudio$paquete)]
qb_d$y <- nivel(c2$imprecision, c2$inconsistencia)[match(qb_d$paquete, c2$paquete)] !=
  nivel(c1$imprecision, c1$inconsistencia)[match(qb_d$paquete, c1$paquete)]
pron <- do.call(rbind, lapply(grep("sesion1$", names(resp), value = TRUE), function(nm) resp[[nm]][c("paquete", "pronostico")]))
qb_d$p_humanos <- tapply(pron$pronostico, pron$paquete, mean)[qb_d$paquete] / 100
set.seed(20261203)
qb <- ic_cluster(qb_d[c("grupo", "y", "p_motor", "p_humanos", "p_cruce", "razon_participantes", "razon_estudios")], function(d) c(
  metricas(d$p_motor, d$y),
  auc_humanos = auc(d$p_humanos, d$y),
  dif_auc_motor_menos_humanos = auc(d$p_motor, d$y) - auc(d$p_humanos, d$y),
  auc_cruce = auc(d$p_cruce, d$y), auc_razon_participantes = auc(d$razon_participantes, d$y),
  auc_razon_estudios = auc(d$razon_estudios, d$y)))

veredicto <- c(
  sprintf("Q-A (sesion 2): diferencia de kappa %.3f [%.3f, %.3f]; no inferior (limite > -0.10): %s",
          qa$estimacion[qa$sesion == 2 & qa$metrica == "dif_kappa"], qa$ic_inf[qa$sesion == 2 & qa$metrica == "dif_kappa"],
          qa$ic_sup[qa$sesion == 2 & qa$metrica == "dif_kappa"], qa$ic_inf[qa$sesion == 2 & qa$metrica == "dif_kappa"] > -0.10),
  sprintf("Q-B: AUC del motor %.3f [%.3f, %.3f]; sobre 0.60: %s; eventos %d de %d",
          qb$estimacion[qb$metrica == "auc"], qb$ic_inf[qb$metrica == "auc"], qb$ic_sup[qb$metrica == "auc"],
          qb$ic_inf[qb$metrica == "auc"] > 0.60, sum(qb_d$y), nrow(qb_d)))
pref <- if (MODO == "ensayo") "ENSAYO-" else ""
utils::write.csv(qa, file.path(salida, paste0(pref, "evaluadores-acuerdo.csv")), row.names = FALSE)
utils::write.csv(qb, file.path(salida, paste0(pref, "evaluadores-anticipacion.csv")), row.names = FALSE)
writeLines(c(if (MODO == "ensayo") "ENSAYO CON RESPUESTAS SIMULADAS: NO SON RESULTADOS", veredicto),
           file.path(salida, paste0(pref, "evaluadores-veredicto.txt")))
cat(veredicto, sep = "\n")
