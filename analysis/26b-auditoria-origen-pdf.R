# Audit of the Cochrane "pdf" origin, selection-rule sensitivity in development,
# and BMJ LNMA prevalence/confusion-matrix diagnostics.
# Usage: Rscript analysis/26b-auditoria-origen-pdf.R

source("analysis/lib-cochrane.R")

audita_conjunto <- function(cjt) {
  dir_c <- file.path("analysis", "data", "cochrane", paste0(cjt, "-tabla"))
  eleg <- readRDS(file.path(dir_c, "elegibles.rds"))
  base <- readRDS(file.path(dir_c, "certeza-base.rds"))
  sello <- readRDS(file.path(dir_c, "etiquetas-selladas.rds"))
  d <- merge(base, sello, by = "case_id")
  d$origen <- vapply(d$case_id, function(id) eleg[[id]]$origen, "")
  d$cambio_cert <- d$certeza_resultado != d$certeza_base
  d$dos_base <- d$base_imprecision + d$base_inconsistencia
  d$dos_res  <- d$resultado_imprecision + d$resultado_inconsistencia
  d$cambio_dos <- d$dos_res != d$dos_base
  d$no_est_base <- d$base_riesgo_sesgo + d$base_indirecto + d$base_publicacion
  d$no_est_res  <- d$resultado_riesgo_sesgo + d$resultado_indirecto + d$resultado_publicacion
  d$cambio_no_est <- d$no_est_res != d$no_est_base

  # Check numerical poolability of pdf origin rows
  ids_pdf <- d$case_id[d$origen == "pdf"]
  ok_pool <- vapply(ids_pdf, function(id) {
    z <- eleg[[id]]
    a <- agrupados(z$base, z$medida); b <- agrupados(z$posterior, z$medida)
    length(a) > 0 && length(b) > 0 && all(z$base$n1 > 0 & z$base$n2 > 0) && all(z$posterior$n1 > 0 & z$posterior$n2 > 0)
  }, logical(1))

  sub_pdf <- d[d$origen == "pdf", ]
  camb_pdf <- sub_pdf[sub_pdf$cambio_cert, ]
  camb_all <- d[d$cambio_cert, ]

  data.frame(
    conjunto = cjt,
    n_total = nrow(d), cambios_total = sum(d$cambio_cert),
    cambios_total_con_notas = sum(!is.na(camb_all$cambio_dos)),
    cambios_total_solo_no_estadisticos = sum(!is.na(camb_all$cambio_dos) & !camb_all$cambio_dos),
    n_pdf = nrow(sub_pdf), pdf_conteos_validos = sum(ok_pool),
    cambios_pdf = nrow(camb_pdf),
    cambios_pdf_con_notas = sum(!is.na(camb_pdf$cambio_dos)),
    cambios_pdf_solo_no_estadisticos = sum(!is.na(camb_pdf$cambio_dos) & !camb_pdf$cambio_dos),
    cambios_pdf_con_cambio_dos_dom = sum(!is.na(camb_pdf$cambio_dos) & camb_pdf$cambio_dos),
    stringsAsFactors = FALSE
  )
}

aud_coch <- rbind(audita_conjunto("desarrollo"), audita_conjunto("confirmatorio"))
utils::write.csv(aud_coch, "analysis/resultados/cochrane-auditoria-origen-pdf.csv", row.names = FALSE)
cat("=== Cochrane PDF Origin & Non-Statistical Changes Audit ===\n")
print(aud_coch, row.names = FALSE)

# Selection criterion sensitivity on development set
aj <- utils::read.csv("analysis/resultados/cochrane-desarrollo-ajuste.csv", stringsAsFactors = FALSE)
aj$crit_original <- (aj$auc_dos_dominios + aj$kappa_imp_base) / 2
aj$crit_reescalado_azar0 <- ((2 * aj$auc_dos_dominios - 1) + aj$kappa_imp_base) / 2
cat("\n=== Selection Criterion Sensitivity (Development, n = 145) ===\n")
print(aj[, c("imprecision", "inconsistencia", "auc_dos_dominios", "auc_total",
             "kappa_imp_base", "crit_original", "crit_reescalado_azar0")], digits = 3, row.names = FALSE)

# BMJ LNMA confusion matrix & PABAK
bmj <- utils::read.csv("analysis/resultados/bmj-lnma-detalle.csv", stringsAsFactors = FALSE)
for (sub_nm in c("primario_v1_v2_v4", "todas_v1_v2_v4_v5")) {
  x <- if (sub_nm == "primario_v1_v2_v4") bmj[bmj$version %in% c(1, 2, 4) & bmj$motivo == "ok", ] else bmj[bmj$motivo == "ok", ]
  ih <- as.integer(x$imp_hum > 0); im <- as.integer(x$imp_motor > 0)
  tp <- sum(ih == 1 & im == 1); tn <- sum(ih == 0 & im == 0)
  fp <- sum(ih == 0 & im == 1); fn <- sum(ih == 1 & im == 0)
  po <- (tp + tn) / nrow(x); pabak <- 2 * po - 1
  cat(sprintf("\n=== BMJ %s (n = %d) ===\n", sub_nm, nrow(x)))
  cat(sprintf("Prevalence of human imprecision: %d/%d (%.1f%%)\n", sum(ih), nrow(x), 100 * mean(ih)))
  cat(sprintf("2x2: TP=%d, TN=%d, FP=%d, FN=%d | Exact=%.1f%% | PABAK=%.3f\n", tp, tn, fp, fn, 100 * po, pabak))
}
