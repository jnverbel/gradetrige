# BMJ living NMA (Siemieniuk et al., BMJ 2020;370:m2980, versions 1 to 5):
# Q2 (single-version concordance) and Q3 (consecutive-version transitions)
# from docs/2026-12-02-protocolo-validacion-verdad-humana.md.
#
# Usage, from the repository root:
#   Rscript analysis/27-bmj-lnma.R

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-metricas.R")
set.seed(20261202)
B <- 2000L

reglas <- load_grade_rules("default")
NIVELES_ES <- c("muy baja", "baja", "moderada", "alta")

parse_or <- function(x, tipo = c("est", "lo", "hi")) {
  tipo <- match.arg(tipo)
  x <- trimws(as.character(x))
  out <- suppressWarnings(as.numeric(x))
  for (i in seq_along(x)) {
    if (!is.na(out[i]) && out[i] > 0) next
    if (grepl("^<\\s*0\\.01", x[i]) || (!is.na(out[i]) && out[i] == 0)) {
      out[i] <- 1e-4
    } else if (grepl("^>\\s*100", x[i])) {
      out[i] <- 1e4
    }
  }
  out
}

riesgo_basal <- function(version, desenlace) {
  ifelse(desenlace == "ventilacion mecanica", 0.116,
         ifelse(version %in% c(1L, 2L), 0.33, 0.13))
}

kappa_bin <- function(a, b) {
  ok <- !is.na(a) & !is.na(b); a <- as.integer(a[ok]); b <- as.integer(b[ok])
  if (length(a) < 2) return(NA_real_)
  o <- table(factor(a, 0:1), factor(b, 0:1)) / length(a)
  po <- sum(diag(o)); pe <- sum(rowSums(o) * colSums(o))
  if (abs(1 - pe) < 1e-12) return(NA_real_)
  (po - pe) / (1 - pe)
}

kappa_lin <- function(a, b, vals) {
  ok <- !is.na(a) & !is.na(b); a <- a[ok]; b <- b[ok]
  if (length(a) < 2) return(NA_real_)
  k <- length(vals)
  w <- 1 - abs(outer(seq_len(k), seq_len(k), "-")) / (k - 1)
  o <- table(factor(a, vals), factor(b, vals)) / length(a)
  e <- outer(rowSums(o), colSums(o))
  if (abs(1 - sum(w * e)) < 1e-12) return(NA_real_)
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}

dom <- utils::read.csv("analysis/fuentes/bmj-lnma-grade-dominios.csv", stringsAsFactors = FALSE)
red <- dom[dom$estimador == "red", ]
red$or_e <- parse_or(red$or_est, "est")
red$or_l <- parse_or(red$or_lo, "lo")
red$or_h <- parse_or(red$or_hi, "hi")
red$riesgo <- riesgo_basal(red$version, red$desenlace)
red$tier_hum <- match(tolower(trimws(red$certeza)), NIVELES_ES)

# Ensure lo <= est <= hi on log scale for extreme rounded rows (e.g. 0, 0, 0)
eval_fila <- function(i) {
  r <- red[i, ]
  if (anyNA(c(r$or_e, r$or_l, r$or_h)) || r$or_l > r$or_h) {
    return(data.frame(imp_motor = NA_integer_, tier_motor = NA_integer_, motivo = "intervalo_invalido",
                      stringsAsFactors = FALSE))
  }
  lo <- min(r$or_l, r$or_e); hi <- max(r$or_h, r$or_e)
  if (hi <= lo) hi <- lo * 1.0001
  m <- structure(
    list(estimate = log(r$or_e), ci_lo = log(lo), ci_hi = log(hi),
         pi_lo = NA_real_, pi_hi = NA_real_, i2 = 0, n_total = NA_real_,
         measure = "OR", studies = NULL),
    class = "gradetrige_meta"
  )
  rob <- if (is.na(r$rob)) 0L else -min(2L, as.integer(r$rob))
  ind <- if (is.na(r$indirectness)) 0L else -min(2L, as.integer(r$indirectness))
  pub <- if (is.na(r$sesgo_publicacion)) 0L else -min(2L, as.integer(r$sesgo_publicacion))
  inc <- if (is.na(r$inconsistencia)) 0L else as.integer(r$inconsistencia)
  incoh <- if (is.na(r$incoherencia)) 0L else as.integer(r$incoherencia)
  perfil <- grade_profile("high", risk_of_bias = rob, indirectness = ind,
                          publication_bias = pub, baseline_risk = r$riesgo,
                          equivalence_margin = 0.02)
  res <- rate_grade_outcome(m, perfil, rules = reglas, target = "null")
  imp_m <- as.integer(-res$domains$imprecision)
  # Apply published inconsistency and incoherence downgrades on top of engine rating
  tier_m <- max(1L, as.integer(res$tier_index) - inc - incoh)
  data.frame(imp_motor = imp_m, tier_motor = tier_m, motivo = "ok", stringsAsFactors = FALSE)
}

ev <- do.call(rbind, lapply(seq_len(nrow(red)), eval_fila))
red <- cbind(red, ev)
red$grupo <- red$farmaco_normalizado
red$imp_hum <- as.integer(red$imprecision)
red$imp_hum_bin <- as.integer(red$imp_hum > 0L)
red$imp_motor_bin <- as.integer(red$imp_motor > 0L)

# Q2 metrics by subset (primary: v1, v2, v4; sensitivity: v5 and all)
subconjuntos <- list(
  primario_v1_v2_v4 = red$motivo == "ok" & red$version %in% c(1L, 2L, 4L),
  sensibilidad_v5 = red$motivo == "ok" & red$version == 5L,
  todas_v1_v2_v4_v5 = red$motivo == "ok"
)

calc_q2 <- function(z) {
  c(
    n = nrow(z),
    kappa_imp_bin = kappa_bin(z$imp_motor_bin, z$imp_hum_bin),
    acuerdo_imp_bin = mean(z$imp_motor_bin == z$imp_hum_bin, na.rm = TRUE),
    sensibilidad_imp_bin = mean(z$imp_motor_bin[z$imp_hum_bin == 1L] == 1L, na.rm = TRUE),
    especificidad_imp_bin = mean(z$imp_motor_bin[z$imp_hum_bin == 0L] == 0L, na.rm = TRUE),
    kappa_lin_certeza = kappa_lin(z$tier_motor, z$tier_hum, 1:4),
    acuerdo_certeza = mean(z$tier_motor == z$tier_hum, na.rm = TRUE),
    kappa_lin_imp_niveles = kappa_lin(pmin(3L, z$imp_motor), pmin(3L, z$imp_hum), 0:3),
    acuerdo_imp_niveles = mean(pmin(3L, z$imp_motor) == pmin(3L, z$imp_hum), na.rm = TRUE)
  )
}

q2_tab <- do.call(rbind, lapply(names(subconjuntos), function(nm) {
  x <- red[subconjuntos[[nm]], ]
  t <- ic_cluster(x[c("grupo", "imp_motor_bin", "imp_hum_bin", "tier_motor", "tier_hum",
                      "imp_motor", "imp_hum")], calc_q2)
  t$subconjunto <- nm
  t[, c("subconjunto", "metrica", "estimacion", "ic_inf", "ic_sup")]
}))

# Q3: Consecutive-version transitions (descriptive, no hypothesis test)
# Match published transitions from bmj-lnma-transiciones.csv with engine ratings in red
tr <- utils::read.csv("analysis/fuentes/bmj-lnma-transiciones.csv", stringsAsFactors = FALSE)
clave_red <- paste(red$version, red$desenlace, red$farmaco_normalizado, sep = "|")
idx_a <- match(paste(tr$version_antes, tr$desenlace, tr$farmaco_normalizado, sep = "|"), clave_red)
idx_b <- match(paste(tr$version_despues, tr$desenlace, tr$farmaco_normalizado, sep = "|"), clave_red)
tr$tier_motor_antes <- red$tier_motor[idx_a]
tr$tier_motor_despues <- red$tier_motor[idx_b]
tr$tier_sup_antes <- red$tier_hum[idx_a]
tr$tier_sup_despues <- red$tier_hum[idx_b]
tr$cambio_panel <- tr$cambio == "si"
tr$cambio_motor <- tr$tier_motor_antes != tr$tier_motor_despues
tr$cambio_sup <- tr$tier_sup_antes != tr$tier_sup_despues

tr_ok <- tr[!is.na(tr$cambio_motor), ]
q3_res <- data.frame(
  conjunto = c("pares_con_suplemento_ambas_versiones", "pares_v1_a_v2", "pares_v4_a_v5_provisional"),
  n_pares = c(nrow(tr_ok), sum(tr_ok$version_antes == 1L), sum(tr_ok$version_antes == 4L)),
  cambios_panel = c(sum(tr_ok$cambio_panel), sum(tr_ok$cambio_panel[tr_ok$version_antes == 1L]),
                    sum(tr_ok$cambio_panel[tr_ok$version_antes == 4L])),
  cambios_motor = c(sum(tr_ok$cambio_motor), sum(tr_ok$cambio_motor[tr_ok$version_antes == 1L]),
                    sum(tr_ok$cambio_motor[tr_ok$version_antes == 4L])),
  acuerdo_cambio_panel = c(
    mean(tr_ok$cambio_motor == tr_ok$cambio_panel),
    mean(tr_ok$cambio_motor[tr_ok$version_antes == 1L] == tr_ok$cambio_panel[tr_ok$version_antes == 1L]),
    mean(tr_ok$cambio_motor[tr_ok$version_antes == 4L] == tr_ok$cambio_panel[tr_ok$version_antes == 4L])
  ),
  acuerdo_cambio_suplemento = c(
    mean(tr_ok$cambio_motor == tr_ok$cambio_sup),
    mean(tr_ok$cambio_motor[tr_ok$version_antes == 1L] == tr_ok$cambio_sup[tr_ok$version_antes == 1L]),
    mean(tr_ok$cambio_motor[tr_ok$version_antes == 4L] == tr_ok$cambio_sup[tr_ok$version_antes == 4L])
  ),
  stringsAsFactors = FALSE
)

dir.create("analysis/resultados", showWarnings = FALSE)
utils::write.csv(q2_tab, "analysis/resultados/bmj-lnma-q2-concordancia.csv", row.names = FALSE)
utils::write.csv(q3_res, "analysis/resultados/bmj-lnma-q3-transiciones.csv", row.names = FALSE)
utils::write.csv(red[, c("version", "desenlace", "farmaco_normalizado", "certeza", "tier_hum",
                         "imp_hum", "imp_motor", "tier_motor", "or_e", "or_l", "or_h", "riesgo", "motivo")],
                 "analysis/resultados/bmj-lnma-detalle.csv", row.names = FALSE)

git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("filas_red_total: %d; evaluadas: %d", nrow(red), sum(red$motivo == "ok")),
  sprintf("filas_primario_v1_v2_v4: %d; filas_v5: %d",
          sum(subconjuntos$primario_v1_v2_v4), sum(subconjuntos$sensibilidad_v5)),
  sprintf("transiciones_totales: %d; con_suplemento_ambas_versiones: %d", nrow(tr), nrow(tr_ok)),
  sprintf("sha256_q2: %s", digest(file = "analysis/resultados/bmj-lnma-q2-concordancia.csv", algo = "sha256")),
  sprintf("sha256_q3: %s", digest(file = "analysis/resultados/bmj-lnma-q3-transiciones.csv", algo = "sha256"))
), "analysis/resultados/bmj-lnma-registro.txt")

cat("=== Q2 Concordancia ===\n")
print(q2_tab, digits = 3, row.names = FALSE)
cat("\n=== Q3 Transiciones ===\n")
print(q3_res, digits = 3, row.names = FALSE)
