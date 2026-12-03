# Métricas de calibración y discriminación con IC por remuestreo de conglomerados.
# Reglas: analysis/README.md, «Métricas».
set.seed(20261202)
B <- 2000L

auc <- function(p, y) {
  if (length(unique(y)) < 2L) return(NA_real_)
  r <- rank(p); n1 <- sum(y); n0 <- sum(!y)
  (sum(r[y]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
cal <- function(p, y) {
  lp <- stats::qlogis(pmin(pmax(p, 1e-6), 1 - 1e-6))
  pend <- tryCatch(unname(stats::coef(stats::glm(y ~ lp, family = stats::binomial()))[2]),
                   error = function(e) NA_real_, warning = function(w) NA_real_)
  inter <- tryCatch(unname(stats::coef(stats::glm(y ~ offset(lp), family = stats::binomial()))[1]),
                    error = function(e) NA_real_, warning = function(w) NA_real_)
  c(intercepto = inter, pendiente = pend)
}
metricas <- function(p, y, umbral = 0.20) {
  prev <- mean(y); brier <- mean((p - y)^2); ref <- prev * (1 - prev)
  c(
    n = length(y), eventos = sum(y), prevalencia = prev,
    brier = brier, brier_ref = ref, bss = 1 - brier / ref,
    auc = auc(p, y), cal(p, y),
    media_p_cambio = mean(p[y]), media_p_estable = mean(p[!y]),
    diferencia = mean(p[y]) - mean(p[!y]),
    sensibilidad = mean(p[y] >= umbral), especificidad = mean(p[!y] < umbral),
    diferidas = mean(p < umbral)
  )
}
ic_cluster <- function(df, f) {
  g <- unique(df$grupo)
  est <- f(df)
  reps <- replicate(B, {
    s <- sample(g, length(g), replace = TRUE)
    f(do.call(rbind, lapply(s, function(x) df[df$grupo == x, ])))
  })
  reps <- matrix(reps, nrow = length(est))
  lo <- apply(reps, 1, stats::quantile, 0.025, na.rm = TRUE)
  hi <- apply(reps, 1, stats::quantile, 0.975, na.rm = TRUE)
  data.frame(metrica = names(est), estimacion = est, ic_inf = lo, ic_sup = hi, row.names = NULL)
}
umbral_loco <- function(df, sens_min = 0.85) {
  # Umbral elegido sin el conglomerado evaluado: el mayor que conserva sens_min en el resto.
  cand <- seq(0.01, 0.95, by = 0.01)
  pred <- logical(nrow(df))
  for (g in unique(df$grupo)) {
    tr <- df[df$grupo != g, ]
    ok <- vapply(cand, function(u) isTRUE(mean(tr$p[tr$y] >= u) >= sens_min), logical(1))
    u <- if (any(ok)) max(cand[ok]) else min(cand)
    pred[df$grupo == g] <- df$p[df$grupo == g] >= u
  }
  c(sens_loco = mean(pred[df$y]), espec_loco = mean(!pred[!df$y]), diferidas_loco = mean(!pred))
}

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
