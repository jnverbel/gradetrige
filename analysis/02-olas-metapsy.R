# Construye estudios y olas cronológicas de Metapsy (SMD al final del tratamiento).
# Reglas: analysis/README.md, sección Metapsy.
source("analysis/lib-olas.R")

d <- utils::read.csv2("analysis/data/metapsy/data.csv", stringsAsFactors = FALSE)
d <- d[d$time == "post" & is.finite(d$.g) & is.finite(d$.g_se) & d$.g_se > 0, ]
d$grupo <- paste(d$condition_arm1, "vs", d$condition_arm2)
d$n_est <- d$n_arm1 + d$n_arm2
falta <- is.na(d$n_est)
d$n_est[falta] <- d$rand_arm1[falta] + d$rand_arm2[falta]

clave <- paste(d$grupo, d$study, sep = "||")
ens <- do.call(rbind, lapply(split(d, clave), function(x) {
  data.frame(
    grupo = x$grupo[1], estudio = x$study[1], fecha = x$year[1],
    yi = mean(x$.g), sei = sqrt(mean(x$.g_se^2)),
    ni = suppressWarnings(max(x$n_est, na.rm = TRUE)),
    alto_riesgo = isTRUE(min(x$rob, na.rm = TRUE) <= 1)
  )
}))
ens <- ens[is.finite(ens$ni) & ens$ni >= 2, ]
k_por_grupo <- table(ens$grupo)
ens <- ens[ens$grupo %in% names(k_por_grupo)[k_por_grupo >= 6], ]
ens$orden <- ens$fecha
rownames(ens) <- NULL

olas <- construir_olas(ens)
guardar_construccion(ens, olas, "metapsy")
