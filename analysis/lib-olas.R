# Utilidades compartidas para construir olas cronológicas.

# Devuelve una fila por ola: grupo, fecha de la ola, índices de línea base y de estudios nuevos.
construir_olas <- function(ens) {
  out <- list()
  for (g in sort(unique(ens$grupo))) {
    e <- ens[ens$grupo == g, ]
    fechas <- sort(unique(e$orden))
    acum <- vapply(fechas, function(f) sum(e$orden <= f), numeric(1))
    if (!any(acum >= 3)) next
    primera <- fechas[which(acum >= 3)[1]]
    for (f in fechas[fechas > primera]) {
      out[[length(out) + 1L]] <- data.frame(
        grupo = g, fecha_ola = as.character(f),
        estudios_base = paste(e$estudio[e$orden < f], collapse = "|"),
        estudios_nuevos = paste(e$estudio[e$orden == f], collapse = "|"),
        k_base = sum(e$orden < f), k_nuevos = sum(e$orden == f)
      )
    }
  }
  do.call(rbind, out)
}

guardar_construccion <- function(ens, olas, nombre) {
  dir.create("analysis/resultados", showWarnings = FALSE)
  saveRDS(list(estudios = ens, olas = olas), file.path("analysis/data", paste0(nombre, "-olas.rds")))
  resumen <- data.frame(
    fuente = nombre,
    grupos = length(unique(ens$grupo)),
    estudios_por_grupo = nrow(ens),
    estudios_unicos = length(unique(ens$estudio)),
    participantes = sum(ens$ni[!duplicated(paste(ens$grupo, ens$estudio))]),
    olas = nrow(olas)
  )
  utils::write.csv(resumen, file.path("analysis/resultados", paste0(nombre, "-construccion.csv")),
                   row.names = FALSE)
  print(resumen)
}

# Fair MID-crossing comparator: probability that the 95% CI changes its position
# relative to the clinical MID boundaries [-MID, +MID] across the exact same
# Phase 1 quadrature nodes, without OIS, inconsistency, RoB dilution or Santesso
# magnitude tiers.
prob_cruce_mid <- function(proj, measure, mid, riesgo = NULL) {
  if (is.null(mid)) return(proj$p_ci_change)
  if (measure %in% c("RR", "HR", "IRR")) {
    if (is.null(riesgo) || !is.finite(riesgo) || riesgo <= 0 || riesgo >= 1) return(proj$p_ci_change)
    tl <- log(max(1e-6, riesgo + mid[1]) / riesgo)
    th <- log(min(1 - 1e-6, riesgo + mid[2]) / riesgo)
  } else if (measure == "OR") {
    if (is.null(riesgo) || !is.finite(riesgo) || riesgo <= 0 || riesgo >= 1) return(proj$p_ci_change)
    odds0 <- riesgo / (1 - riesgo)
    pl <- max(1e-6, min(1 - 1e-6, riesgo + mid[1]))
    ph <- max(1e-6, min(1 - 1e-6, riesgo + mid[2]))
    tl <- log((pl / (1 - pl)) / odds0)
    th <- log((ph / (1 - ph)) / odds0)
  } else {
    tl <- mid[1]; th <- mid[2]
  }
  est_ic <- function(lo, hi) 1L * (lo > tl) + 2L * (hi < tl) + 4L * (lo > th) + 8L * (hi < th)
  b0 <- est_ic(proj$baseline$ci_lo, proj$baseline$ci_hi)
  nd <- proj$nodes
  sum(nd$weight[est_ic(nd$ci_lo, nd$ci_hi) != b0])
}
