# Blinded rater study: precision and power by simulation (protocol section 6).
# Q-B also reports the power of the absolute test: the engine's AUC with a
# 95% lower bound above 0.60.
# Same estimators and resampling as the registered analysis: packet bootstrap,
# AUC difference (engine minus the raters' mean forecast) for Q-B, and the
# kappa difference (mean engine-rater minus mean rater-rater, linear weights)
# for Q-A.
#
# Usage, from the repository root: Rscript analysis/31-evaluadores-tamano.R [n_packets]

source("analysis/lib-metricas.R")   # auc()
set.seed(20261203)
a <- commandArgs(TRUE)
N <- if (length(a)) as.integer(a[1]) else 95L
SIMS <- 1000L; BOOT <- 400L; PREV <- 0.31

kappa_lineal <- function(a, b, niveles = 4L) {
  w <- 1 - abs(outer(seq_len(niveles), seq_len(niveles), "-")) / (niveles - 1)
  o <- table(factor(a, seq_len(niveles)), factor(b, seq_len(niveles))) / length(a)
  e <- outer(rowSums(o), colSums(o))
  (sum(w * o) - sum(w * e)) / (1 - sum(w * e))
}
dif_kappa <- function(m) {   # m: columns engine, r1, r2, r3
  er <- mean(vapply(2:4, function(j) kappa_lineal(m[, 1], m[, j]), 0))
  rr <- mean(c(kappa_lineal(m[, 2], m[, 3]), kappa_lineal(m[, 2], m[, 4]), kappa_lineal(m[, 3], m[, 4])))
  er - rr
}
ic_boot <- function(n, f) {
  r <- replicate(BOOT, f(sample.int(n, n, replace = TRUE)))
  stats::quantile(r, c(0.025, 0.975), na.rm = TRUE)
}

# Q-B. Binormal scores; AUC = pnorm(d / sqrt(2)). Engine and raters share part of their noise.
# `error`: share of packets whose observed event is flipped (consensus noise between sessions).
sim_qb <- function(auc_motor, auc_humano, rho = 0.4, error = 0) {
  d_m <- sqrt(2) * stats::qnorm(auc_motor); d_h <- sqrt(2) * stats::qnorm(auc_humano)
  lo <- replicate(SIMS, {
    y <- stats::rbinom(N, 1, PREV) == 1
    z <- stats::rnorm(N); e1 <- stats::rnorm(N); e2 <- stats::rnorm(N)
    sm <- d_m * y + sqrt(rho) * z + sqrt(1 - rho) * e1
    sh <- d_h * y + sqrt(rho) * z + sqrt(1 - rho) * e2
    y <- xor(y, stats::runif(N) < error)
    r <- replicate(BOOT, { i <- sample.int(N, N, replace = TRUE); c(auc(sm[i], y[i]) - auc(sh[i], y[i]), auc(sm[i], y[i])) })
    c(stats::quantile(r[1, ], c(0.025, 0.975), na.rm = TRUE), stats::quantile(r[2, ], 0.025, na.rm = TRUE))
  })
  c(semiancho = mean((lo[2, ] - lo[1, ]) / 2), potencia_no_inferior = mean(lo[1, ] > -0.05),
    potencia_superior = mean(lo[1, ] > 0), potencia_auc_motor_sobre_060 = mean(lo[3, ] > 0.60))
}

# Q-A. A latent certainty per packet; each rater and the engine read it with noise and cut it into 4 levels.
sim_qa <- function(ruido_humano, ruido_motor) {
  cortes <- c(-Inf, -0.8, 0, 0.8, Inf)
  res <- replicate(SIMS, {
    l <- stats::rnorm(N)
    m <- cbind(cut(l + stats::rnorm(N, 0, ruido_motor), cortes, labels = FALSE),
               sapply(1:3, function(j) cut(l + stats::rnorm(N, 0, ruido_humano), cortes, labels = FALSE)))
    k_rr <- mean(c(kappa_lineal(m[, 2], m[, 3]), kappa_lineal(m[, 2], m[, 4]), kappa_lineal(m[, 3], m[, 4])))
    c(k_rr, ic_boot(N, function(i) dif_kappa(m[i, , drop = FALSE])))
  })
  c(kappa_entre_evaluadores = mean(res[1, ]), semiancho = mean((res[3, ] - res[2, ]) / 2),
    potencia_no_inferior = mean(res[2, ] > -0.10))
}

qb <- rbind(
  "motor 0.75, humanos 0.75" = sim_qb(0.75, 0.75),
  "motor 0.75, humanos 0.70" = sim_qb(0.75, 0.70),
  "motor 0.80, humanos 0.70" = sim_qb(0.80, 0.70),
  "motor 0.70, humanos 0.75" = sim_qb(0.70, 0.75),
  "motor 0.75, error de la verdad 10%" = sim_qb(0.75, 0.75, error = 0.10),
  "motor 0.75, error de la verdad 20%" = sim_qb(0.75, 0.75, error = 0.20)
)
qa <- rbind(
  "motor igual a un evaluador" = sim_qa(0.5, 0.5),
  "motor algo peor" = sim_qa(0.5, 0.6),
  "motor claramente peor" = sim_qa(0.5, 0.8)
)
cat(sprintf("paquetes: %d; prevalencia supuesta: %.2f; simulaciones: %d; remuestreos: %d\n\n", N, PREV, SIMS, BOOT))
cat("Q-B, diferencia de AUC (margen -0.05):\n"); print(round(qb, 3))
cat("\nQ-A, diferencia de kappa (margen -0.10):\n"); print(round(qa, 3))
dir.create("analysis/resultados", showWarnings = FALSE)
utils::write.csv(rbind(data.frame(pregunta = "Q-B", escenario = rownames(qb), kappa_entre_evaluadores = NA, qb, row.names = NULL, check.names = FALSE),
                       data.frame(pregunta = "Q-A", escenario = rownames(qa), kappa_entre_evaluadores = qa[, "kappa_entre_evaluadores"], semiancho = qa[, "semiancho"],
                                  potencia_no_inferior = qa[, "potencia_no_inferior"], potencia_superior = NA,
                                  potencia_auc_motor_sobre_060 = NA,
                                  row.names = NULL)),
                 file.path("analysis", "resultados", sprintf("evaluadores-tamano-%d.csv", N)), row.names = FALSE)
