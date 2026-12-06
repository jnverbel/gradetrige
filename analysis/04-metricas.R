# Métricas de calibración y discriminación con IC por remuestreo de conglomerados.
# Reglas: analysis/README.md, «Métricas».
set.seed(20261202)
B <- 2000L

source("analysis/lib-metricas.R")

salida <- list()
for (fuente in c("covid-nma", "metapsy")) {
  r <- utils::read.csv(file.path("analysis/resultados", paste0(fuente, "-olas-resultado.csv")))
  r <- r[is.na(r$error), ]
  r$y <- as.logical(r$cambio)
  r$razon_n <- r$n_nuevos / r$n_base
  r$razon_k <- r$k_nuevos / r$k_base
  predictores <- list(
    gradetrige = r$p_shift, cruce_nulo = r$p_ci,
    razon_participantes = r$razon_n / max(r$razon_n), razon_estudios = r$razon_k / max(r$razon_k)
  )
  for (nm in names(predictores)) {
    df <- data.frame(grupo = r$grupo, p = predictores[[nm]], y = r$y)
    f <- if (nm %in% c("gradetrige", "cruce_nulo")) {
      function(d) c(metricas(d$p, d$y), umbral_loco(d))
    } else {
      function(d) c(auc = auc(d$p, d$y))
    }
    t <- ic_cluster(df, f)
    t$fuente <- fuente; t$predictor <- nm
    salida[[length(salida) + 1L]] <- t
  }
  q <- cut(r$p_shift, c(-Inf, 0.2, 0.4, 0.6, 0.8, Inf), labels = c("0-0,2", "0,2-0,4", "0,4-0,6", "0,6-0,8", "0,8-1"))
  quint <- data.frame(
    fuente = fuente, intervalo = levels(q),
    n = as.vector(table(q)),
    predicha = as.vector(tapply(r$p_shift, q, mean)),
    observada = as.vector(tapply(r$y, q, mean))
  )
  utils::write.csv(quint, file.path("analysis/resultados", paste0(fuente, "-calibracion-tramos.csv")), row.names = FALSE)
  print(quint)
}
# Diferencias pareadas de AUC (gradetrige menos cada comparador), mismo remuestreo por conglomerados.
pareadas <- list()
for (fuente in c("covid-nma", "metapsy")) {
  r <- utils::read.csv(file.path("analysis/resultados", paste0(fuente, "-olas-resultado.csv")))
  r <- r[is.na(r$error), ]
  df <- data.frame(grupo = r$grupo, y = as.logical(r$cambio), g = r$p_shift, nulo = r$p_ci,
                   rn = r$n_nuevos / r$n_base, rk = r$k_nuevos / r$k_base)
  f <- function(d) c(
    dif_vs_cruce_nulo = auc(d$g, d$y) - auc(d$nulo, d$y),
    dif_vs_razon_participantes = auc(d$g, d$y) - auc(d$rn, d$y),
    dif_vs_razon_estudios = auc(d$g, d$y) - auc(d$rk, d$y)
  )
  t <- ic_cluster(df, f); t$fuente <- fuente; t$predictor <- "gradetrige"
  pareadas[[fuente]] <- t
}
salida <- c(salida, pareadas)
tab <- do.call(rbind, salida)
tab <- tab[, c("fuente", "predictor", "metrica", "estimacion", "ic_inf", "ic_sup")]
utils::write.csv(tab, "analysis/resultados/metricas.csv", row.names = FALSE)
print(tab, digits = 3)
