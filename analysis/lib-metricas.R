# Métricas de discriminación y calibración con IC por remuestreo de conglomerados.
# Las usan 04-metricas.R (validación retrospectiva) y 23-cochrane-metricas.R.
# `ic_cluster()` usa `B` del entorno global si existe; si no, 2000 réplicas.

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
  reps <- replicate(if (exists("B", envir = globalenv())) get("B", envir = globalenv()) else 2000L, {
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
