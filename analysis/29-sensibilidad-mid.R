# Sensitivity analysis to clinical MID / equivalence margin thresholds across:
#   1. COVID-NMA binary mortality (RR): MID RD in {0.01, 0.02, 0.03, 0.05}
#   2. Metapsy adult depression (SMD):  MID SMD in {0.15, 0.20, 0.24, 0.30, 0.50}
#   3. BMJ living NMA human truth (Q2): equivalence_margin in {NULL, 0.01, 0.02, 0.03, 0.05}
#
# Usage, from the repository root:
#   Rscript analysis/29-sensibilidad-mid.R

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-olas.R")
source("analysis/lib-metricas.R")
B <- 2000L
reglas <- load_grade_rules("default")

# ---- 1 & 2: Chronological waves MID sweep (COVID-NMA & Metapsy) ----
corre_mid_olas <- function(fuente, measure, direccion, usar_riesgo, mids) {
  obj <- readRDS(file.path("analysis/data", paste0(fuente, "-olas.rds")))
  ens <- obj$estudios; olas <- obj$olas
  do.call(rbind, lapply(mids, function(mid_v) {
    res <- do.call(rbind, lapply(seq_len(nrow(olas)), function(i) {
      o <- olas[i, ]
      e <- ens[ens$grupo == o$grupo, ]
      base <- e[e$estudio %in% strsplit(o$estudios_base, "|", fixed = TRUE)[[1]], ]
      nuevos <- e[e$estudio %in% strsplit(o$estudios_nuevos, "|", fixed = TRUE)[[1]], ]
      share_alto <- sum(base$ni[base$alto_riesgo]) / sum(base$ni)
      riesgo <- if (usar_riesgo) sum(base$e0) / sum(base$n0) else NULL
      prof <- grade_profile(
        certainty = if (share_alto >= 0.5) "moderate" else "high",
        start_certainty = "high",
        risk_of_bias = if (share_alto >= 0.5) -1L else 0L,
        mid_lower = -mid_v, mid_upper = mid_v,
        baseline_risk = riesgo, desirable_direction = direccion
      )
      m0 <- analyse_meta(base$yi, base$sei, ni = base$ni, measure = measure)
      s <- surveil_outcome(m0, n_new = nuevos$ni, profile = prof, rules = reglas, engine = "cpp")
      m1 <- analyse_meta(c(base$yi, nuevos$yi), c(base$sei, nuevos$sei), ni = c(base$ni, nuevos$ni), measure = measure)
      a <- audit_grade_update(m0, m1, profile = prof, rules = reglas)
      data.frame(grupo = o$grupo, p_shift = s$prediction$p_statement_change,
                 p_mid_ci = prob_cruce_mid(s$projection, measure, c(-mid_v, mid_v), prof$baseline_risk),
                 p_ci = s$prediction$p_statistical_ci_change, y = as.logical(a$statement_changed),
                 rn = sum(nuevos$ni) / sum(base$ni), rk = nrow(nuevos) / nrow(base),
                 stringsAsFactors = FALSE)
    }))
    set.seed(20261202)
    t_main <- ic_cluster(data.frame(grupo = res$grupo, p = res$p_shift, y = res$y),
                         function(d) c(metricas(d$p, d$y), umbral_loco(d)))
    set.seed(20261202)
    t_mid  <- ic_cluster(data.frame(grupo = res$grupo, p = res$p_mid_ci, y = res$y),
                         function(d) c(auc_mid_flip = auc(d$p, d$y)))
    set.seed(20261202)
    t_ci   <- ic_cluster(data.frame(grupo = res$grupo, p = res$p_ci, y = res$y),
                         function(d) c(auc_ci_flip = auc(d$p, d$y)))
    set.seed(20261202)
    dfp <- data.frame(grupo = res$grupo, y = res$y, g = res$p_shift, midc = res$p_mid_ci,
                      nulo = res$p_ci, rn = res$rn, rk = res$rk)
    t_dif  <- ic_cluster(dfp, function(d) c(
      dif_vs_mid_flip = auc(d$g, d$y) - auc(d$midc, d$y),
      dif_vs_ci_flip  = auc(d$g, d$y) - auc(d$nulo, d$y)
    ))
    t <- rbind(t_main[t_main$metrica %in% c("n", "eventos", "prevalencia", "auc", "brier", "bss", "media_p_cambio", "media_p_estable"), ],
               t_mid, t_ci, t_dif)
    t$metrica[t$metrica == "auc"] <- "auc_gradetrige"
    data.frame(fuente = fuente, medida = measure, mid = mid_v, t, stringsAsFactors = FALSE)
  }))
}

cat("Running COVID-NMA MID sweep (0.01, 0.02, 0.03, 0.05)...\n")
s_cov <- corre_mid_olas("covid-nma", "RR", "lower", TRUE, c(0.01, 0.02, 0.03, 0.05))
cat("Running Metapsy MID sweep (0.15, 0.20, 0.24, 0.30, 0.50)...\n")
s_met <- corre_mid_olas("metapsy", "SMD", "higher", FALSE, c(0.15, 0.20, 0.24, 0.30, 0.50))
sens_olas <- rbind(s_cov, s_met)

# ---- 3: BMJ LNMA human-truth equivalence margin sweep ----
cat("Running BMJ LNMA equivalence margin sweep (NULL, 0.01, 0.02, 0.03, 0.05)...\n")
NIVELES_ES <- c("muy baja", "baja", "moderada", "alta")
parse_or <- function(x) {
  x <- trimws(as.character(x)); out <- suppressWarnings(as.numeric(x))
  for (i in seq_along(x)) {
    if (!is.na(out[i]) && out[i] > 0) next
    if (grepl("^<\\s*0\\.01", x[i]) || (!is.na(out[i]) && out[i] == 0)) out[i] <- 1e-4
    else if (grepl("^>\\s*100", x[i])) out[i] <- 1e4
  }
  out
}
kappa_bin <- function(a, b) {
  ok <- !is.na(a) & !is.na(b); a <- as.integer(a[ok]); b <- as.integer(b[ok])
  o <- table(factor(a, 0:1), factor(b, 0:1)) / length(a)
  po <- sum(diag(o)); pe <- sum(rowSums(o) * colSums(o))
  if (abs(1 - pe) < 1e-12) NA_real_ else (po - pe) / (1 - pe)
}
kappa_lin <- function(a, b, vals) {
  ok <- !is.na(a) & !is.na(b); a <- a[ok]; b <- b[ok]; k <- length(vals)
  w <- 1 - abs(outer(seq_len(k), seq_len(k), "-")) / (k - 1)
  o <- table(factor(a, vals), factor(b, vals)) / length(a); e <- outer(rowSums(o), colSums(o))
  if (abs(1 - sum(w * e)) < 1e-12) NA_real_ else (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}

dom <- utils::read.csv("analysis/fuentes/bmj-lnma-grade-dominios.csv", stringsAsFactors = FALSE)
red <- dom[dom$estimador == "red", ]
red$or_e <- parse_or(red$or_est); red$or_l <- parse_or(red$or_lo); red$or_h <- parse_or(red$or_hi)
red$riesgo <- ifelse(red$desenlace == "ventilacion mecanica", 0.116, ifelse(red$version %in% c(1L, 2L), 0.33, 0.13))
red$tier_hum <- match(tolower(trimws(red$certeza)), NIVELES_ES)
red$imp_hum_bin <- as.integer(as.integer(red$imprecision) > 0L)
red$grupo <- red$farmaco_normalizado

margenes <- list("none" = NULL, "0.01" = 0.01, "0.02" = 0.02, "0.03" = 0.03, "0.05" = 0.05)
sens_bmj <- do.call(rbind, lapply(names(margenes), function(nm) {
  mg <- margenes[[nm]]
  ev <- do.call(rbind, lapply(seq_len(nrow(red)), function(i) {
    r <- red[i, ]
    lo <- min(r$or_l, r$or_e); hi <- max(r$or_h, r$or_e); if (hi <= lo) hi <- lo * 1.0001
    m <- structure(list(estimate = log(r$or_e), ci_lo = log(lo), ci_hi = log(hi),
                        pi_lo = NA_real_, pi_hi = NA_real_, i2 = 0, n_total = NA_real_,
                        measure = "OR", studies = NULL), class = "gradetrige_meta")
    rob <- if (is.na(r$rob)) 0L else -min(2L, as.integer(r$rob))
    ind <- if (is.na(r$indirectness)) 0L else -min(2L, as.integer(r$indirectness))
    pub <- if (is.na(r$sesgo_publicacion)) 0L else -min(2L, as.integer(r$sesgo_publicacion))
    inc <- if (is.na(r$inconsistencia)) 0L else as.integer(r$inconsistencia)
    incoh <- if (is.na(r$incoherencia)) 0L else as.integer(r$incoherencia)
    perfil <- grade_profile("high", risk_of_bias = rob, indirectness = ind,
                            publication_bias = pub, baseline_risk = r$riesgo, equivalence_margin = mg)
    res <- rate_grade_outcome(m, perfil, rules = reglas, target = "null")
    data.frame(imp_m_bin = as.integer(-res$domains$imprecision > 0L),
               tier_m = max(1L, as.integer(res$tier_index) - inc - incoh))
  }))
  z <- cbind(red[c("version", "grupo", "imp_hum_bin", "tier_hum")], ev)
  do.call(rbind, lapply(c("primario_v1_v2_v4", "todas_v1_v2_v4_v5"), function(sub_nm) {
    set.seed(20261202)
    xs <- if (sub_nm == "primario_v1_v2_v4") z[z$version %in% c(1L, 2L, 4L), ] else z
    f <- function(d) c(
      acuerdo_imp_bin = mean(d$imp_m_bin == d$imp_hum_bin),
      kappa_imp_bin = kappa_bin(d$imp_m_bin, d$imp_hum_bin),
      kappa_lin_certeza = kappa_lin(d$tier_m, d$tier_hum, 1:4),
      acuerdo_certeza = mean(d$tier_m == d$tier_hum)
    )
    t <- ic_cluster(xs, f)
    data.frame(subconjunto = sub_nm, margen = nm, t, stringsAsFactors = FALSE)
  }))
}))

dir.create("analysis/resultados", showWarnings = FALSE)
utils::write.csv(sens_olas, "analysis/resultados/sensibilidad-mid-olas.csv", row.names = FALSE)
utils::write.csv(sens_bmj, "analysis/resultados/sensibilidad-mid-bmj.csv", row.names = FALSE)
git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("sha256_olas: %s", digest(file = "analysis/resultados/sensibilidad-mid-olas.csv", algo = "sha256")),
  sprintf("sha256_bmj: %s", digest(file = "analysis/resultados/sensibilidad-mid-bmj.csv", algo = "sha256"))
), "analysis/resultados/sensibilidad-mid-registro.txt")

cat("\n=== Sensibilidad MID (COVID-NMA y Metapsy) ===\n")
print(sens_olas[sens_olas$metrica %in% c("eventos", "auc_gradetrige", "bss", "auc_mid_flip", "dif_vs_mid_flip", "dif_vs_ci_flip"), ], digits = 3, row.names = FALSE)
cat("\n=== Sensibilidad margen de equivalencia (BMJ primario) ===\n")
print(sens_bmj[sens_bmj$subconjunto == "primario_v1_v2_v4" & sens_bmj$metrica %in% c("acuerdo_imp_bin", "kappa_imp_bin", "kappa_lin_certeza"), ], digits = 3, row.names = FALSE)
