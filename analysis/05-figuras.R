# Reproducible publication figures (Figures 2, 3 and 4) from analysis/resultados/
# Usage, from the repository root:
#   Rscript analysis/05-figuras.R

dir.create("docs/figuras", recursive = TRUE, showWarnings = FALSE)

m <- utils::read.csv("analysis/resultados/metricas.csv", stringsAsFactors = FALSE)
cal_cov <- utils::read.csv("analysis/resultados/covid-nma-calibracion-tramos.csv", stringsAsFactors = FALSE)
cal_met <- utils::read.csv("analysis/resultados/metapsy-calibracion-tramos.csv", stringsAsFactors = FALSE)
ola_cov <- utils::read.csv("analysis/resultados/covid-nma-olas-resultado.csv", stringsAsFactors = FALSE)
ola_met <- utils::read.csv("analysis/resultados/metapsy-olas-resultado.csv", stringsAsFactors = FALSE)

col_acc <- "#0F4C81"
col_sec <- "#B45309"
col_gr  <- "#6B7280"
col_gd  <- "#166534"

wilson_ci <- function(p, n, z = 1.96) {
  k <- round(p * n)
  denom <- 1 + z^2 / n
  ctr <- (k + z^2 / 2) / (n * denom)
  half <- (z * sqrt(k * (n - k) / n + z^2 / 4)) / (n * denom)
  cbind(lo = pmax(0, ctr - half), hi = pmin(1, ctr + half))
}

val_m <- function(fuente, pred, met) {
  x <- m[m$fuente == fuente & m$predictor == pred & m$metrica == met, ]
  if (!nrow(x)) return(c(est = NA, lo = NA, hi = NA))
  c(est = x$estimacion[1], lo = x$ic_inf[1], hi = x$ic_sup[1])
}

# ---- Figure 2: Dual Calibration -----------------------------------------------
png("docs/figuras/fig2-dual-calibration.png", width = 2700, height = 1220, res = 300)
par(mfrow = c(1, 2), mar = c(4.6, 4.6, 3.5, 1.8), family = "sans")

plot_cal <- function(df, titulo, brier, bss, n_tot) {
  ci <- wilson_ci(df$observada, df$n)
  plot(0:1, 0:1, type = "n", xlim = c(0, 1.02), ylim = c(0, 1.08),
       xlab = "Mean predicted P(GRADE shift)", ylab = "Observed shift proportion",
       main = "", las = 1, cex.lab = 1.02, cex.axis = 0.94, yaxt = "n")
  axis(2, at = seq(0, 1, by = 0.2), las = 1, cex.axis = 0.94)
  grid(col = "#E5E7EB", lty = 1)
  segments(0, 0, 1, 1, lty = 2, col = col_gr, lwd = 1.4)
  segments(df$predicha, ci[, "lo"], df$predicha, ci[, "hi"], col = col_acc, lwd = 1.6)
  lines(df$predicha, df$observada, col = col_acc, lwd = 1.8)
  cex_pt <- 1.0 + 1.5 * sqrt(df$n / max(df$n))
  points(df$predicha, df$observada, pch = 21, bg = col_acc, col = "#FFFFFF", cex = cex_pt, lwd = 1.2)
  text(df$predicha, ci[, "hi"] + 0.045, labels = paste0("n=", df$n), cex = 0.78, col = "#374151")
  mtext(titulo, side = 3, line = 1.45, adj = 0, font = 2, cex = 0.96)
  mtext(sprintf("n = %d waves | Brier = %.3f | BSS = %.3f", n_tot, brier, bss),
        side = 3, line = 0.28, adj = 0, cex = 0.85, col = "#4B5563")
}

plot_cal(cal_cov, "A. COVID-NMA (Binary RR, MID +/- 2%)",
         val_m("covid-nma", "gradetrige", "brier")["est"],
         val_m("covid-nma", "gradetrige", "bss")["est"], nrow(ola_cov))
plot_cal(cal_met, "B. Metapsy (Continuous SMD, MID +/- 0.24)",
         val_m("metapsy", "gradetrige", "brier")["est"],
         val_m("metapsy", "gradetrige", "bss")["est"], nrow(ola_met))
dev.off()

# ---- Figure 3: Discrimination Comparison (AUC with 95% cluster-bootstrap CI) --
png("docs/figuras/fig3-discrimination-comparison.png", width = 2850, height = 1280, res = 300)
par(mfrow = c(1, 2), mar = c(4.6, 8.6, 3.6, 2.2), family = "sans")

plot_auc <- function(fuente, titulo, subtitulo) {
  preds <- c("gradetrige", "cruce_mid", "cruce_nulo", "razon_participantes", "razon_estudios")
  labs  <- c("gradetrige\nP(GRADE shift)", "CI MID-crossing\n(no OIS/inc/mag)",
             "CI null-flip\nP(CI change)", "Participant\nratio", "Study\nratio")
  vals  <- t(vapply(preds, function(p) val_m(fuente, p, "auc"), numeric(3)))
  y <- rev(seq_along(preds))
  cols <- c(col_acc, col_gd, col_sec, col_gr, col_gr)
  plot(c(0.40, 1.03), c(0.5, 5.65), type = "n", xlab = "AUC (95% cluster-bootstrap CI)",
       ylab = "", yaxt = "n", xaxt = "n", las = 1, cex.lab = 1.0, cex.axis = 0.94)
  axis(1, at = seq(0.4, 1.0, by = 0.1), cex.axis = 0.94)
  grid(nx = NULL, ny = NA, col = "#E5E7EB", lty = 1)
  abline(v = 0.5, lty = 2, col = "#9CA3AF", lwd = 1.3)
  segments(vals[, "lo"], y, vals[, "hi"], y, col = cols, lwd = 2.4)
  points(vals[, "est"], y, pch = 19, col = cols, cex = 1.4)
  x_txt <- pmin(vals[, "est"], 0.80)
  text(x_txt, y + 0.30, labels = sprintf("%.3f (%.3f-%.3f)", vals[, "est"], vals[, "lo"], vals[, "hi"]),
       cex = 0.76, col = "#1F2937")
  axis(2, at = y, labels = labs, las = 1, tick = FALSE, cex.axis = 0.88)
  mtext(titulo, side = 3, line = 1.5, adj = 0, font = 2, cex = 0.95)
  mtext(subtitulo, side = 3, line = 0.3, adj = 0, cex = 0.79, col = "#4B5563")
}

plot_auc("covid-nma", "A. COVID-NMA (62 waves, 12 shifts)", "vs. MID-crossing: +0.023 (-0.044 to +0.112)")
plot_auc("metapsy", "B. Metapsy (193 waves, 60 shifts)", "vs. MID-crossing: +0.109 (+0.034 to +0.164)")
dev.off()

# ---- Figure 4: Editorial Decision and Workload Curve --------------------------
png("docs/figuras/fig4-decision-workload-curve.png", width = 2700, height = 1280, res = 300)
par(mfrow = c(1, 2), mar = c(4.6, 4.6, 3.4, 1.6), oma = c(0, 0, 2.2, 0), family = "sans")

plot_curva <- function(df, titulo, subtitulo) {
  ok <- !is.na(df$p_shift) & !is.na(df$cambio)
  p <- df$p_shift[ok]; y <- as.logical(df$cambio[ok])
  ths <- seq(0.05, 0.90, by = 0.025)
  sens <- vapply(ths, function(t) mean(p[y] >= t), numeric(1))
  def  <- vapply(ths, function(t) mean(p < t), numeric(1))
  plot(ths, sens, type = "n", xlim = c(0.05, 0.90), ylim = c(0, 1.02),
       xlab = "Triage threshold on P(GRADE shift)", ylab = "Proportion",
       las = 1, cex.lab = 1.02, cex.axis = 0.94)
  grid(col = "#E5E7EB", lty = 1)
  lines(ths, sens, col = col_acc, lwd = 2.5)
  lines(ths, def,  col = col_gd,  lwd = 2.5, lty = 2)
  mtext(titulo, side = 3, line = 1.4, adj = 0, font = 2, cex = 0.98)
  mtext(subtitulo, side = 3, line = 0.25, adj = 0, cex = 0.84, col = "#4B5563")
}

plot_curva(ola_cov, "A. COVID-NMA (62 waves, 12 shifts)", "LOCO sensitivity 75.0% | waves deferred 74.2%")
plot_curva(ola_met, "B. Metapsy (193 waves, 60 shifts)", "LOCO sensitivity 83.3% | waves deferred 51.3%")
par(fig = c(0, 1, 0, 1), oma = c(0, 0, 0, 0), mar = c(0, 0, 0, 0), new = TRUE)
plot(0, 0, type = "n", bty = "n", xaxt = "n", yaxt = "n")
legend("top", legend = c("Sensitivity (GRADE shifts caught)", "Waves deferred (workload saved)"),
       col = c(col_acc, col_gd), lwd = 2.5, lty = c(1, 2), horiz = TRUE, bty = "n", cex = 0.95)
dev.off()

cat("Figuras 2, 3 y 4 regeneradas limpiamente.\n")

# ---- Figure 5: Cochrane SoF Human-Truth Comparison (4 origins) ----------------
f_dev <- "analysis/resultados/cochrane-desarrollo-tabla-metricas.csv"
f_con <- "analysis/resultados/cochrane-confirmatorio-tabla-metricas.csv"
f_var <- "analysis/resultados/cochrane-confirmatorio-variantes.csv"
if (file.exists(f_dev) && file.exists(f_con) && file.exists(f_var)) {
  cd <- utils::read.csv(f_dev, stringsAsFactors = FALSE)
  cc <- utils::read.csv(f_con, stringsAsFactors = FALSE)
  cv <- utils::read.csv(f_var, stringsAsFactors = FALSE)
  get_c <- function(df, sub, met) {
    x <- df[df$subconjunto == sub & df$metrica == met, ]
    c(est = x$estimacion[1], lo = x$ic_inf[1], hi = x$ic_sup[1])
  }
  get_v <- function(imp, met) {
    x <- cv[cv$imprecision == imp & cv$metrica == met, ]
    c(est = x$estimacion[1], lo = x$ic_inf[1], hi = x$ic_sup[1])
  }

  png("docs/figuras/fig5-cochrane-confirmatory.png", width = 2950, height = 1220, res = 300)
  par(mfrow = c(1, 2), mar = c(4.6, 8.6, 3.6, 2.0), family = "sans")

  # Panel A: Confirmatory overall certainty change AUC (n = 138, 48 events)
  mat_a <- rbind(
    get_v("rr_075", "auc_total"),
    get_c(cc, "todos", "auc"),
    get_c(cc, "todos", "auc_cambio_ic"),
    get_c(cc, "todos", "auc_razon_participantes"),
    get_c(cc, "todos", "auc_razon_estudios"),
    get_c(cc, "gemini", "auc")
  )
  labs_a <- c("gradetrige (rr_075)\nselected variant", "gradetrige (rd_1pct)\ndefault primary",
              "CI null-flip\nP(CI change)", "Participant\nratio", "Study\nratio", "gemini-decision-1\n(LLM comparator)")
  cols_a <- c(col_gd, col_acc, col_sec, col_gr, col_gr, "#7C3AED")
  ya <- rev(seq_len(nrow(mat_a)))
  plot(c(0.35, 0.85), c(0.4, 6.65), type = "n", xlab = "AUC (95% cluster-bootstrap CI)",
       ylab = "", yaxt = "n", xaxt = "n", las = 1, cex.lab = 1.0)
  axis(1, at = seq(0.4, 0.8, by = 0.1), cex.axis = 0.94)
  grid(nx = NULL, ny = NA, col = "#E5E7EB", lty = 1)
  abline(v = 0.5, lty = 2, col = "#9CA3AF", lwd = 1.3)
  abline(v = 0.6, lty = 3, col = "#6B7280", lwd = 1.2)
  segments(mat_a[, "lo"], ya, mat_a[, "hi"], ya, col = cols_a, lwd = 2.4)
  points(mat_a[, "est"], ya, pch = 19, col = cols_a, cex = 1.4)
  text(pmin(mat_a[, "est"], 0.72), ya + 0.30,
       labels = sprintf("%.3f (%.3f-%.3f)", mat_a[, "est"], mat_a[, "lo"], mat_a[, "hi"]),
       cex = 0.76, col = "#1F2937")
  axis(2, at = ya, labels = labs_a, las = 1, tick = FALSE, cex.axis = 0.86)
  mtext("A. Confirmatory Cochrane SoF (n = 138, 48 events)", side = 3, line = 1.5, adj = 0, font = 2, cex = 0.94)
  mtext("4 origins combined | dotted line = 0.60 H1 target", side = 3, line = 0.3, adj = 0, cex = 0.80, col = "#4B5563")

  # Panel B: By origin (rd_1pct) in confirmatory set
  mat_b <- rbind(
    get_c(cc, "pares_2019", "auc"),
    get_c(cc, "reconstruida", "auc"),
    get_c(cc, "instantanea", "auc"),
    get_c(cc, "pdf", "auc")
  )
  labs_b <- c("Post-2019 RevMan\n(n=25, 4 events)", "Reconstructed\n(n=22, 5 events)",
              "2019 snapshot\n(n=71, 30 events)", "PDF tables only\n(n=20, 9 events)")
  cols_b <- c(col_acc, col_acc, col_acc, col_sec)
  yb <- rev(seq_len(nrow(mat_b)))
  plot(c(0.10, 1.05), c(0.4, 4.65), type = "n", xlab = "AUC of rd_1pct (95% cluster-bootstrap CI)",
       ylab = "", yaxt = "n", xaxt = "n", las = 1, cex.lab = 1.0)
  axis(1, at = seq(0.2, 1.0, by = 0.2), cex.axis = 0.94)
  grid(nx = NULL, ny = NA, col = "#E5E7EB", lty = 1)
  abline(v = 0.5, lty = 2, col = "#9CA3AF", lwd = 1.3)
  segments(mat_b[, "lo"], yb, mat_b[, "hi"], yb, col = cols_b, lwd = 2.4)
  points(mat_b[, "est"], yb, pch = 19, col = cols_b, cex = 1.4)
  text(pmin(mat_b[, "est"], 0.78), yb + 0.30,
       labels = sprintf("%.3f (%.3f-%.3f)", mat_b[, "est"], mat_b[, "lo"], mat_b[, "hi"]),
       cex = 0.76, col = "#1F2937")
  axis(2, at = yb, labels = labs_b, las = 1, tick = FALSE, cex.axis = 0.86)
  mtext("B. Confirmatory AUC by origin (rd_1pct)", side = 3, line = 1.5, adj = 0, font = 2, cex = 0.92)
  mtext("PDF origin: observed CI change AUC = 0.510", side = 3, line = 0.3, adj = 0, cex = 0.78, col = "#4B5563")
  dev.off()
  cat("Figura 5 generada en docs/figuras/fig5-cochrane-confirmatory.png\n")
}

# ---- Figure 6 (PDF Figure 7): Expanded Validation & Separate MID Panels -------
f_amp <- "analysis/resultados/validacion-ampliada-metricas.csv"
f_mid <- "analysis/resultados/sensibilidad-mid-olas.csv"
if (file.exists(f_amp) && file.exists(f_mid)) {
  amp <- utils::read.csv(f_amp, stringsAsFactors = FALSE)
  mid <- utils::read.csv(f_mid, stringsAsFactors = FALSE)

  png("docs/figuras/fig6-mid-sensitivity-and-expanded.png", width = 3300, height = 1220, res = 300)
  par(mfrow = c(1, 3), family = "sans")

  # Panel A: Out-of-sample expanded validation (gradetrige vs MID-crossing vs null-flip)
  par(mar = c(4.6, 9.2, 3.6, 1.2))
  cohs <- c("metapsy-15-conditions", "cochrane-continuous-multidiscipline",
            "covid-nma-adverse-events", "covid-nma-clinical-improvement", "covid-nma-time-to-improvement")
  labs <- c("Metapsy 15 cond.\n(SMD, n=479)", "Cochrane out-of-sample\n(SMD, n=130)",
            "COVID-NMA safety\n(RR, n=55)", "COVID-NMA benefit\n(RR, n=33)", "COVID-NMA time\n(HR, n=14)")
  get_a <- function(coh, met) {
    x <- amp[amp$cohorte == coh & amp$metrica == met, ]
    c(est = x$estimacion[1], lo = x$ic_inf[1], hi = x$ic_sup[1])
  }
  gt <- t(vapply(cohs, function(c) get_a(c, "auc_gradetrige"), numeric(3)))
  mf <- t(vapply(cohs, function(c) get_a(c, "auc_mid_flip"), numeric(3)))
  cf <- t(vapply(cohs, function(c) get_a(c, "auc_ci_flip"), numeric(3)))
  y <- rev(seq_along(cohs))
  plot(c(0.10, 1.02), c(0.4, 5.65), type = "n", xlab = "AUC (95% cluster-bootstrap CI)",
       ylab = "", yaxt = "n", xaxt = "n", las = 1, cex.lab = 0.98)
  axis(1, at = seq(0.2, 1.0, by = 0.2), cex.axis = 0.92)
  grid(nx = NULL, ny = NA, col = "#E5E7EB", lty = 1)
  abline(v = 0.5, lty = 2, col = "#9CA3AF", lwd = 1.2)
  segments(gt[, "lo"], y + 0.18, gt[, "hi"], y + 0.18, col = col_acc, lwd = 2.2)
  points(gt[, "est"], y + 0.18, pch = 19, col = col_acc, cex = 1.25)
  segments(mf[, "lo"], y, mf[, "hi"], y, col = col_gd, lwd = 2.0)
  points(mf[, "est"], y, pch = 15, col = col_gd, cex = 1.15)
  segments(cf[, "lo"], y - 0.18, cf[, "hi"], y - 0.18, col = col_sec, lwd = 1.8)
  points(cf[, "est"], y - 0.18, pch = 17, col = col_sec, cex = 1.1)
  axis(2, at = y, labels = labs, las = 1, tick = FALSE, cex.axis = 0.84)
  legend("topleft", legend = c("gradetrige", "CI MID-crossing", "CI null-flip"),
         col = c(col_acc, col_gd, col_sec), pch = c(19, 15, 17), lwd = c(2.2, 2.0, 1.8),
         bg = "#FFFFFF", box.col = "#D1D5DB", cex = 0.78)
  mtext("A. Expanded cohorts (n = 711)", side = 3, line = 1.5, adj = 0, font = 2, cex = 0.90)
  mtext("Out-of-sample SMD, RR & HR", side = 3, line = 0.3, adj = 0, cex = 0.78, col = "#4B5563")

  # Panel B: Metapsy MID sensitivity on its own SMD axis
  par(mar = c(4.6, 4.4, 3.6, 1.2))
  sm_g <- mid[mid$fuente == "metapsy" & mid$metrica == "auc_gradetrige", ]
  sm_m <- mid[mid$fuente == "metapsy" & mid$metrica == "auc_mid_flip", ]
  sm_c <- mid[mid$fuente == "metapsy" & mid$metrica == "auc_ci_flip", ]
  xm <- sm_g$mid
  plot(range(xm) + c(-0.02, 0.02), c(0.50, 1.00), type = "n",
       xlab = "Metapsy clinical MID (+/- SMD)", ylab = "AUC (95% cluster-bootstrap CI)",
       xaxt = "n", las = 1, cex.lab = 0.98, cex.axis = 0.92)
  grid(col = "#E5E7EB", lty = 1)
  axis(1, at = xm, labels = sprintf("%.2f", xm), cex.axis = 0.88)
  segments(xm, sm_g$ic_inf, xm, sm_g$ic_sup, col = col_acc, lwd = 2.0)
  lines(xm, sm_g$estimacion, col = col_acc, lwd = 2.2)
  points(xm, sm_g$estimacion, pch = 19, col = col_acc, cex = 1.25)
  lines(xm, sm_m$estimacion, col = col_gd, lwd = 2.0, lty = 2)
  points(xm, sm_m$estimacion, pch = 15, col = col_gd, cex = 1.15)
  lines(xm, sm_c$estimacion, col = col_sec, lwd = 1.8, lty = 3)
  points(xm, sm_c$estimacion, pch = 17, col = col_sec, cex = 1.1)
  legend("bottomleft", legend = c("gradetrige", "CI MID-crossing", "CI null-flip"),
         col = c(col_acc, col_gd, col_sec), pch = c(19, 15, 17), lwd = c(2.2, 2.0, 1.8),
         lty = c(1, 2, 3), bg = "#FFFFFF", box.col = "#D1D5DB", cex = 0.78)
  mtext("B. Metapsy MID sweep (SMD)", side = 3, line = 1.5, adj = 0, font = 2, cex = 0.90)
  mtext("vs. MID-crossing: +0.093 to +0.129", side = 3, line = 0.3, adj = 0, cex = 0.78, col = "#4B5563")

  # Panel C: COVID-NMA MID sensitivity on its own absolute RD axis
  par(mar = c(4.6, 4.4, 3.6, 1.4))
  sc_g <- mid[mid$fuente == "covid-nma" & mid$metrica == "auc_gradetrige", ]
  sc_m <- mid[mid$fuente == "covid-nma" & mid$metrica == "auc_mid_flip", ]
  sc_c <- mid[mid$fuente == "covid-nma" & mid$metrica == "auc_ci_flip", ]
  xc <- sc_g$mid * 100
  plot(range(xc) + c(-0.3, 0.3), c(0.50, 1.02), type = "n",
       xlab = "COVID-NMA clinical MID (+/- % RD)", ylab = "AUC (95% cluster-bootstrap CI)",
       xaxt = "n", las = 1, cex.lab = 0.98, cex.axis = 0.92)
  grid(col = "#E5E7EB", lty = 1)
  axis(1, at = xc, labels = paste0(xc, "%"), cex.axis = 0.90)
  segments(xc, sc_g$ic_inf, xc, sc_g$ic_sup, col = col_acc, lwd = 2.0)
  lines(xc, sc_g$estimacion, col = col_acc, lwd = 2.2)
  points(xc, sc_g$estimacion, pch = 19, col = col_acc, cex = 1.25)
  lines(xc, sc_m$estimacion, col = col_gd, lwd = 2.0, lty = 2)
  points(xc, sc_m$estimacion, pch = 15, col = col_gd, cex = 1.15)
  lines(xc, sc_c$estimacion, col = col_sec, lwd = 1.8, lty = 3)
  points(xc, sc_c$estimacion, pch = 17, col = col_sec, cex = 1.1)
  legend("bottomleft", legend = c("gradetrige", "CI MID-crossing", "CI null-flip"),
         col = c(col_acc, col_gd, col_sec), pch = c(19, 15, 17), lwd = c(2.2, 2.0, 1.8),
         lty = c(1, 2, 3), bg = "#FFFFFF", box.col = "#D1D5DB", cex = 0.78)
  mtext("C. COVID-NMA MID sweep (RD)", side = 3, line = 1.5, adj = 0, font = 2, cex = 0.90)
  mtext("Large trials: MID-crossing ~ gradetrige", side = 3, line = 0.3, adj = 0, cex = 0.78, col = "#4B5563")
  dev.off()
  cat("Figura 6 (3 paneles con ejes separados) generada.\n")
}
