# Cochrane full-text set: choose the engine configuration on the DEVELOPMENT
# set only, among a short list fixed before this script was first run.
#
# The default engine, given a baseline risk, judges imprecision against a risk
# difference of 1 per 100 (Core GRADE 2, absolute thresholds). Cochrane review
# teams mostly followed the earlier GRADE handbook rule: "appreciable benefit or
# harm" as a relative change of 25%. The variants:
#   rd_1pct        default: baseline risk given, absolute thresholds (RD 0.01)
#   rr_080         no baseline risk: relative fallback, RR 0.80 / 1.25
#   rr_075         no baseline risk: relative fallback, RR 0.75 / 1.33
# each crossed with inconsistency methods i2_pi (default) and core_grade3 for
# the domain ratings (the surveillance forecast always uses i2_pi).
# Round 2, added after round 1 was seen: round 1 showed the engine rating down
# narrow intervals that cross RR 1 (for example 0.96 to 1.05), which the
# authors leave precise as "little or no difference". That is the minimally
# contextualised approach, which the engine offers as target = "mid": without
# a baseline risk its thresholds are the relative fallback. Two variants, with
# i2_pi (round 1 already favoured it for inconsistency):
#   mid_rr080      target "mid", RR 0.80 / 1.25
#   mid_rr075      target "mid", RR 0.75 / 1.33
# Both rounds are reported; the same criterion picks among all eight.
# Profile: the authors' footnote levels for risk of bias, indirectness and
# publication bias in the earlier version, as in 22-cochrane-motor.R.
#
# Criterion fixed in advance: the highest mean of the two primary measures,
# (a) the AUC of the forecast for a change in the authors' imprecision plus
#     inconsistency levels, and
# (b) the linear-weighted kappa between engine and authors on imprecision in
#     the earlier version.
# Every variant is reported. The confirmatory set is never read here.
#
# Usage, from the repository root: Rscript analysis/25-cochrane-ajuste.R
#
# Confirmatory mode (docs/2026-12-05-plan-confirmatorio-cochrane-tablas.md):
#   Rscript analysis/25-cochrane-ajuste.R --conjunto confirmatorio
# runs only the two configurations fixed by the plan, rd_1pct (primary, the
# untuned engine, also run by 22-cochrane-motor.R) and rr_075 (secondary, the
# development choice), both with i2_pi; nothing is chosen. Each measure gets a
# 95% interval by bootstrap over reviews.

suppressPackageStartupMessages({
  pkgload::load_all(".", quiet = TRUE)
  library(digest)
})
source("analysis/lib-metricas.R")
a <- commandArgs(TRUE); i <- match("--conjunto", a)
CONJUNTO <- if (is.na(i)) "desarrollo" else a[i + 1L]
if (!CONJUNTO %in% c("desarrollo", "confirmatorio")) stop("--conjunto desarrollo|confirmatorio", call. = FALSE)
dir_c <- file.path("analysis", "data", "cochrane", paste0(CONJUNTO, "-tabla"))
eleg <- readRDS(file.path(dir_c, "elegibles.rds"))
base <- readRDS(file.path(dir_c, "certeza-base.rds"))
sello <- readRDS(file.path(dir_c, "etiquetas-selladas.rds"))
NIVELES <- c("very_low", "low", "moderate", "high")

efectos <- function(x, medida) {
  es <- metafor::escalc(measure = medida, ai = x$e1, n1i = x$n1, ci = x$e2, n2i = x$n2,
                        add = 0.5, to = "only0", drop00 = TRUE)
  ok <- is.finite(es$yi) & is.finite(es$vi) & es$vi > 0
  data.frame(yi = as.numeric(es$yi[ok]), sei = sqrt(as.numeric(es$vi[ok])), ni = (x$n1 + x$n2)[ok])
}
kap <- function(a, b) {   # linear-weighted kappa on 0, 1, 2 levels down
  ok <- !is.na(a) & !is.na(b); a <- pmin(2, a[ok]); b <- pmin(2, b[ok])
  w <- 1 - abs(outer(0:2, 0:2, "-")) / 2
  o <- table(factor(a, 0:2), factor(b, 0:2)) / length(a); e <- outer(rowSums(o), colSums(o))
  if (sum(w * e) == 1) return(NA_real_)
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}

variantes <- rbind(
  cbind(ronda = 1L, expand.grid(imprecision = c("rd_1pct", "rr_080", "rr_075"), inconsistencia = c("i2_pi", "core_grade3"),
                                stringsAsFactors = FALSE)),
  data.frame(ronda = 2L, imprecision = c("mid_rr080", "mid_rr075"), inconsistencia = "i2_pi", stringsAsFactors = FALSE))

corre <- function(v) {
  reglas <- load_grade_rules("default")
  if (v$imprecision %in% c("rr_075", "mid_rr075")) reglas$magnitude_ratio_fallback$mid_rr <- 0.75
  obj <- if (startsWith(v$imprecision, "mid_")) "mid" else "null"
  reglas_inc <- reglas; reglas_inc$inconsistency$method <- v$inconsistencia
  do.call(rbind, lapply(names(eleg), function(id) {
    z <- eleg[[id]]; fb <- base[base$case_id == id, ]
    e0 <- efectos(z$base, z$medida); e1 <- efectos(z$posterior, z$medida)
    if (nrow(e0) < 2 || nrow(e1) < 2) return(NULL)
    m0 <- analyse_meta(e0$yi, e0$sei, ni = e0$ni, measure = z$medida)
    m1 <- analyse_meta(e1$yi, e1$sei, ni = e1$ni, measure = z$medida)
    riesgo <- sum(z$base$e2) / sum(z$base$n2)
    if (v$imprecision != "rd_1pct" || !is.finite(riesgo) || riesgo <= 0 || riesgo >= 1) riesgo <- NULL
    nv <- c(fb$base_riesgo_sesgo, fb$base_indirecto, fb$base_publicacion)
    nv <- if (anyNA(nv)) c(0L, 0L, 0L) else -pmin(2L, as.integer(nv))
    perfil <- grade_profile("high", risk_of_bias = nv[1], indirectness = nv[2], publication_bias = nv[3],
                            baseline_risk = riesgo)
    r0 <- rate_grade_outcome(m0, perfil, rules = reglas_inc, target = obj)
    r1 <- rate_grade_outcome(m1, perfil, rules = reglas_inc, target = obj)
    s <- surveil_outcome(m0, n_new = z$n_new, profile = perfil, rules = reglas, target = obj, engine = "cpp")
    bm <- s$prediction$certainty_baseline
    data.frame(case_id = id, grupo = z$review_id, p = 1 - unname(s$prediction$p_certainty[bm]),
               imp0 = -r0$domains$imprecision, inc0 = -r0$domains$inconsistency,
               imp1 = -r1$domains$imprecision, inc1 = -r1$domains$inconsistency)
  }))
}

if (CONJUNTO == "confirmatorio") {
  set.seed(20261204)
  B <- 2000L
  variantes <- data.frame(ronda = 0L, imprecision = c("rd_1pct", "rr_075"), inconsistencia = "i2_pi",
                          stringsAsFactors = FALSE)
  f <- function(z) {
    zd <- z[!is.na(z$y_dos), ]
    c(n = nrow(z), n_dos = nrow(zd), eventos_dos = sum(zd$y_dos),
      auc_dos_dominios = auc(zd$p, zd$y_dos), auc_total = auc(z$p, z$y_total),
      kappa_imp_base = kap(z$imp0, z$base_imprecision), kappa_imp_post = kap(z$imp1, z$resultado_imprecision),
      kappa_inc_base = kap(z$inc0, z$base_inconsistencia), kappa_inc_post = kap(z$inc1, z$resultado_inconsistencia),
      acuerdo_imp_base = mean(pmin(2, z$imp0) == pmin(2, z$base_imprecision), na.rm = TRUE))
  }
  res <- do.call(rbind, lapply(seq_len(nrow(variantes)), function(i) {
    v <- variantes[i, ]
    x <- merge(merge(corre(v), base), sello)
    x$y_total <- x$certeza_resultado != x$certeza_base
    x$y_dos <- (x$resultado_imprecision + x$resultado_inconsistencia) != (x$base_imprecision + x$base_inconsistencia)
    t <- ic_cluster(x[c("grupo", "p", "y_total", "y_dos", "imp0", "imp1", "inc0", "inc1", "base_imprecision",
                        "resultado_imprecision", "base_inconsistencia", "resultado_inconsistencia")], f)
    data.frame(imprecision = v$imprecision, inconsistencia = v$inconsistencia, t)
  }))
  ruta <- file.path("analysis", "resultados", "cochrane-confirmatorio-variantes.csv")
  utils::write.csv(res, ruta, row.names = FALSE)
  git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
  writeLines(c(
    sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    sprintf("commit: %s", git("rev-parse", "HEAD")),
    sprintf("arbol_con_cambios: %s",
            length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
    sprintf("sha256_%s: %s", c("elegibles", "certeza-base", "etiquetas-selladas"),
            vapply(file.path(dir_c, c("elegibles.rds", "certeza-base.rds", "etiquetas-selladas.rds")),
                   function(f) digest(file = f, algo = "sha256"), "")),
    sprintf("sha256_resultado: %s", digest(file = ruta, algo = "sha256"))
  ), file.path("analysis", "resultados", "cochrane-confirmatorio-variantes-registro.txt"))
  print(res, digits = 3, row.names = FALSE)
  quit(save = "no")
}

res <- do.call(rbind, lapply(seq_len(nrow(variantes)), function(i) {
  v <- variantes[i, ]
  x <- merge(merge(corre(v), base), sello)
  x$y_total <- x$certeza_resultado != x$certeza_base
  x$y_dos <- (x$resultado_imprecision + x$resultado_inconsistencia) != (x$base_imprecision + x$base_inconsistencia)
  xd <- x[!is.na(x$y_dos), ]
  data.frame(v, n = nrow(x), n_dos = nrow(xd),
             auc_dos_dominios = auc(xd$p, xd$y_dos), auc_total = auc(x$p, x$y_total),
             kappa_imp_base = kap(x$imp0, x$base_imprecision), kappa_imp_post = kap(x$imp1, x$resultado_imprecision),
             kappa_inc_base = kap(x$inc0, x$base_inconsistencia), kappa_inc_post = kap(x$inc1, x$resultado_inconsistencia),
             acuerdo_imp_base = mean(pmin(2, x$imp0) == pmin(2, x$base_imprecision), na.rm = TRUE))
}))
res$criterio <- (res$auc_dos_dominios + res$kappa_imp_base) / 2
res <- res[order(-res$criterio), ]
ruta <- file.path("analysis", "resultados", "cochrane-desarrollo-ajuste.csv")
utils::write.csv(res, ruta, row.names = FALSE)
git <- function(...) tryCatch(system2("git", c(...), stdout = TRUE), error = function(e) "?")
writeLines(c(
  sprintf("fecha: %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  sprintf("commit: %s", git("rev-parse", "HEAD")),
  sprintf("arbol_con_cambios: %s",
          length(git("status", "--porcelain", "--", "analysis", "R", "src", "inst", "':!analysis/resultados'")) > 0),
  sprintf("sha256_elegibles_leidos: %s", digest(file = file.path(dir_c, "elegibles.rds"), algo = "sha256")),
  sprintf("elegida: imprecision=%s, inconsistencia=%s", res$imprecision[1], res$inconsistencia[1])
), file.path("analysis", "resultados", "cochrane-desarrollo-ajuste-registro.txt"))
print(res, digits = 3, row.names = FALSE)
