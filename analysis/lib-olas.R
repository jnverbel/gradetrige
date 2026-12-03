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
