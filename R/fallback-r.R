REML_SCAN_R <- c(0, 10^seq(-4, 4, by = 0.25))
REML_MAX_ITER_R <- 100L

use_cpp_engine <- function(engine = c("auto", "cpp", "r")) {
  engine <- match.arg(engine)
  if (engine == "r") return(FALSE)
  has_dll <- is.loaded("_gradetrige_cpp_reml_tau2", PACKAGE = "gradetrige")
  if (engine == "cpp" && !has_dll) {
    stop("Compiled C++ engine requested (`engine = \"cpp\"`), but native library is not loaded.",
         call. = FALSE)
  }
  has_dll
}

reml_solve_r <- function(parts, scale) {
  n <- length(scale)
  scan <- outer(scale, REML_SCAN_R)
  score <- vapply(seq_along(REML_SCAN_R), function(j) parts(scan[, j], FALSE)$score, numeric(n))
  if (n == 1L) score <- matrix(score, nrow = 1L)
  last <- ncol(scan)
  for (it in seq_len(60L)) {
    up <- score[, last] > 0
    if (!any(up)) break
    scan <- cbind(scan, ifelse(up, 2 * scan[, last], scan[, last]))
    last <- last + 1L
    score <- cbind(score, parts(scan[, last], FALSE)$score)
  }
  peak <- score[, -last, drop = FALSE] > 0 & score[, -1L, drop = FALSE] <= 0

  refine <- function(rows, a, b, fa, fb) {
    root <- b
    open <- fb < 0
    for (it in seq_len(REML_MAX_ITER_R)) {
      if (!any(open)) break
      x <- ifelse(open, (a * fb - b * fa) / (fb - fa), root)
      lo_ab <- pmin(a, b); hi_ab <- pmax(a, b)
      bad <- !is.finite(x) | x < lo_ab | x > hi_ab
      x <- ifelse(open & bad, 0.5 * (a + b), x)
      at <- rep(0, n); at[rows] <- x
      fx <- parts(at, FALSE)$score[rows]
      same <- fx * fb > 0
      a <- ifelse(open & !same, b, a)
      fa <- ifelse(open & !same, fb, ifelse(open, fa / 2, fa))
      b <- ifelse(open, x, b)
      fb <- ifelse(open, fx, fb)
      root <- ifelse(open, x, root)
      open <- open & fx != 0 & abs(b - a) > 1e-13 * pmax(abs(b), scale[rows])
    }
    root
  }

  n_peak <- rowSums(peak)
  zero <- score[, 1L] <= 0
  best <- rep(0, n)
  best_ll <- rep(-Inf, n)
  several <- any(n_peak + zero > 1L)
  if (several && any(zero)) best_ll[zero] <- parts(rep(0, n), TRUE)$loglik[zero]
  if (max(n_peak) > 0L) {
    for (slot in seq_len(max(n_peak))) {
      rows <- which(n_peak >= slot)
      at <- vapply(rows, function(i) which(peak[i, ])[slot], 1L)
      found <- refine(rows, scan[cbind(rows, at)], scan[cbind(rows, at + 1L)],
                      score[cbind(rows, at)], score[cbind(rows, at + 1L)])
      if (!several) {
        best[rows] <- found
        next
      }
      cand <- rep(0, n); cand[rows] <- found
      ll <- parts(cand, TRUE)$loglik[rows]
      better <- ll > best_ll[rows]
      best[rows[better]] <- found[better]
      best_ll[rows[better]] <- ll[better]
    }
  }
  best
}

reml_tau2_r <- function(yi, vi) {
  parts <- function(tau2, loglik) {
    w <- 1 / (vi + tau2); sw <- sum(w); mu <- sum(w * yi) / sw
    list(
      score = sum(w^2 * (yi - mu)^2) - (sw - sum(w^2) / sw),
      loglik = if (loglik) -(sum(log(vi + tau2)) + log(sw) + sum(w * (yi - mu)^2)) / 2
    )
  }
  k <- length(yi); w <- 1 / vi
  reml_solve_r(parts, (k - 1) / (sum(w) - sum(w^2) / sum(w)))
}

analyse_meta_r <- function(yi, vi, estimator_code, interval_code, alpha, hksj_truncate, pi_mode) {
  k <- length(yi)
  w <- 1 / vi; w_sum <- sum(w); y_fixed <- sum(w * yi) / w_sum
  q <- sum(w * (yi - y_fixed)^2)
  c0 <- w_sum - sum(w^2) / w_sum
  tau2_dl <- max(0, (q - (k - 1)) / c0)
  tau2 <- if (estimator_code == 1L) reml_tau2_r(yi, vi) else tau2_dl

  w_re <- 1 / (vi + tau2); sw_re <- sum(w_re)
  est <- sum(w_re * yi) / sw_re
  se_wald <- sqrt(1 / sw_re)
  q_hksj <- sum(w_re * (yi - est)^2) / (k - 1)
  q_eff <- if (hksj_truncate) max(1, q_hksj) else q_hksj
  se_hksj <- sqrt(q_eff / sw_re)

  uses_hksj <- (interval_code == 1L) || (interval_code == 2L && k > 2L && tau2 > 0)
  z_crit <- stats::qnorm(1 - alpha / 2)
  t_crit <- stats::qt(1 - alpha / 2, k - 1L)
  crit <- if (uses_hksj) t_crit else z_crit
  se_act <- if (uses_hksj) se_hksj else se_wald
  half <- crit * se_act

  if (pi_mode == 0L) {
    pi_half <- crit * sqrt(tau2 + se_act^2)
    pi_lo <- est - pi_half; pi_hi <- est + pi_half
  } else if (k >= 3L) {
    pi_half <- stats::qt(1 - alpha / 2, k - 2L) * sqrt(tau2 + se_act^2)
    pi_lo <- est - pi_half; pi_hi <- est + pi_half
  } else {
    pi_lo <- NA_real_; pi_hi <- NA_real_
  }

  list(
    estimate = est, se = se_act, se_wald = se_wald, se_hksj = se_hksj,
    ci_lo = est - half, ci_hi = est + half, tau2 = tau2, q = q,
    i2 = if (q > 0) max(0, (q - (k - 1)) / q) else 0,
    q_hksj = q_hksj, pi_lo = pi_lo, pi_hi = pi_hi, uses_hksj = uses_hksj
  )
}

project_nodes_r <- function(yi, vi, ni, n_new, i2_beta, mix_p, mix_s2, discordant,
                            estimator_code, interval_code, alpha, hksj_truncate, pi_mode) {
  k <- length(yi); m <- length(n_new); K <- k + m
  w <- 1 / vi; w_sum <- sum(w); y_fixed <- sum(w * yi) / w_sum
  q <- sum(w * (yi - y_fixed)^2)
  c0 <- w_sum - sum(w^2) / w_sum

  n_rho <- 30L; n_centre <- 81L; n_tail <- 20L; n_q <- 5L
  u_node <- c(-sqrt(3), 0, sqrt(3)); u_weight <- c(1, 4, 1) / 6

  rho <- (seq_len(n_rho) - 0.5) / n_rho * 0.999
  s2_typical <- (k - 1) / c0
  tau2_grid <- s2_typical * rho / (1 - rho)
  q_mean <- (k - 1) + c0 * tau2_grid
  q_var <- 2 * (k - 1) + 4 * c0 * tau2_grid +
    2 * (sum(w^2) - 2 * sum(w^3) / w_sum + sum(w^2)^2 / w_sum^2) * tau2_grid^2
  w_rho <- stats::dgamma(max(q, 1e-6), shape = q_mean^2 / q_var, rate = q_mean / q_var) *
    stats::dbeta(rho, i2_beta[1], i2_beta[2])
  w_rho <- w_rho / sum(w_rho)

  shrink <- mix_s2 / (mix_s2 + 1)
  share <- discordant[1]; scale_d <- discordant[2]
  log_unit <- log(ni * vi)
  unit_sd <- stats::mad(log_unit) / sqrt(m)
  if (!is.finite(unit_sd)) unit_sd <- 0

  centre_nodes <- stats::qnorm((seq_len(n_centre) - 0.5) / n_centre)
  tail_nodes <- (seq_len(n_tail) - 0.5) / n_tail
  z_crit <- stats::qnorm(1 - alpha / 2)
  t_crit <- stats::qt(1 - alpha / 2, K - 1L)
  t_pi_hts <- if (K >= 3L) stats::qt(1 - alpha / 2, K - 2L) else NA_real_

  chunks <- list()
  idx <- 0L
  for (a in seq_along(u_node)) {
    if (unit_sd == 0 && a != 2L) next
    u_wt <- if (unit_sd == 0) 1 else u_weight[a]
    v_new <- exp(stats::median(log_unit) + unit_sd * u_node[a]) / n_new
    wf <- 1 / v_new; wf_sum <- sum(wf); wf_2 <- sum(wf^2); wf_3 <- sum(wf^3)
    c_new <- wf_sum - wf_2 / wf_sum
    w_all <- w_sum + wf_sum
    c_all <- w_all - (sum(w^2) + wf_2) / w_all
    between <- w_sum * wf_sum / w_all

    for (r in seq_len(n_rho)) {
      tau2 <- tau2_grid[r]
      w_true <- 1 / (vi + tau2); var0 <- 1 / sum(w_true); y0 <- sum(w_true * yi) * var0
      pw <- mix_p * stats::dnorm(y0 / sqrt(var0), 0, sqrt(mix_s2 + 1))
      pw <- pw / sum(pw)
      mean_j <- y0 * shrink
      sd_j <- sqrt(var0 * shrink + 1 / wf_sum + tau2 * wf_2 / wf_sum^2)
      lo <- min(mean_j - 4 * scale_d * sd_j); hi <- max(mean_j + 4 * scale_d * sd_j)
      yb <- sort(c(mean(mean_j) + centre_nodes * max(sd_j), lo + tail_nodes * (hi - lo)))
      n_yb <- length(yb)
      edges <- c(yb[1] - (yb[2] - yb[1]) / 2, (yb[-1] + yb[-n_yb]) / 2,
                 yb[n_yb] + (yb[n_yb] - yb[n_yb - 1]) / 2)
      cdf <- vapply(edges, function(u) {
        sum(pw * ((1 - share) * stats::pnorm(u, mean_j, sd_j) +
                    share * stats::pnorm(u, mean_j, scale_d * sd_j)))
      }, 0)
      wy <- diff(cdf)

      if (m == 1L) {
        q_new <- 0; wq <- 1; dev <- 0; dev_sum <- 1
      } else {
        e <- (m - 1) + c_new * tau2
        vv <- 2 * (m - 1) + 4 * c_new * tau2 +
          2 * (wf_2 - 2 * wf_3 / wf_sum + wf_2^2 / wf_sum^2) * tau2^2
        q_new <- stats::qgamma((seq_len(n_q) - 0.5) / n_q, shape = e^2 / vv, rate = e / vv)
        wq <- rep(1 / n_q, n_q)
        s_new <- v_new + tau2
        dev <- s_new * (1 - 2 * wf / wf_sum) + sum(wf^2 * s_new) / wf_sum^2
        dev_sum <- sum(wf * dev)
      }

      yb_all <- rep(yb, length(q_new))
      q_all <- rep(q_new, each = n_yb)
      node_wt <- u_wt * w_rho[r] * as.vector(wy %o% wq)
      q_upd <- q + between * (yb_all - y_fixed)^2 + q_all
      i2_upd <- ifelse(q_upd > 0, pmax(0, (q_upd - (K - 1L)) / q_upd), 0)
      tau2_upd <- pmax(0, (q_upd - (K - 1L)) / c_all)

      yi_all <- matrix(yi, length(yb_all), k, byrow = TRUE)
      if (estimator_code == 1L) {
        parts <- function(t2, loglik) {
          base_w <- 1 / outer(t2, vi, "+")
          new_each <- 1 / outer(t2, v_new, "+")
          new_w <- rowSums(new_each); new_w2 <- rowSums(new_each^2)
          w_tot <- rowSums(base_w) + new_w
          est <- (as.vector(base_w %*% yi) + new_w * yb_all) / w_tot
          w2 <- rowSums(base_w^2) + new_w2
          dev_base <- (yi_all - est)^2
          rat2 <- if (m > 1L) q_all * as.vector(new_each^2 %*% dev) / dev_sum else 0
          rat1 <- if (m > 1L) q_all * as.vector(new_each %*% dev) / dev_sum else 0
          list(
            score = rowSums(base_w^2 * dev_base) + rat2 + new_w2 * (yb_all - est)^2 -
              (w_tot - w2 / w_tot),
            loglik = if (loglik) {
              (rowSums(log(base_w)) + rowSums(log(new_each)) - log(w_tot) -
                 rowSums(base_w * dev_base) - rat1 - new_w * (yb_all - est)^2) / 2
            }
          )
        }
        tau2_upd <- reml_solve_r(parts, rep((K - 1L) / c_all, length(yb_all)))
      }

      base_w <- 1 / outer(tau2_upd, vi, "+")
      new_each <- 1 / outer(tau2_upd, v_new, "+")
      new_w <- rowSums(new_each)
      w_tot <- rowSums(base_w) + new_w
      est_upd <- (as.vector(base_w %*% yi) + new_w * yb_all) / w_tot
      se_wald <- 1 / sqrt(w_tot)

      use_hksj <- if (interval_code == 1L) {
        rep(TRUE, length(yb_all))
      } else if (interval_code == 2L && K > 2L) {
        tau2_upd > 0
      } else {
        rep(FALSE, length(yb_all))
      }

      se_act <- se_wald
      crit_vec <- rep(z_crit, length(yb_all))
      if (interval_code != 0L) {
        rat1 <- if (m > 1L) q_all * as.vector(new_each %*% dev) / dev_sum else 0
        ss <- rowSums(base_w * (yi_all - est_upd)^2) + rat1 + new_w * (yb_all - est_upd)^2
        q_hk <- ss / (K - 1L)
        q_eff <- if (hksj_truncate) pmax(1, q_hk) else q_hk
        se_hk <- sqrt(q_eff / w_tot)
        se_act <- ifelse(use_hksj, se_hk, se_wald)
        crit_vec <- ifelse(use_hksj, t_crit, z_crit)
      }

      half <- crit_vec * se_act
      if (pi_mode == 0L) {
        pi_half <- crit_vec * sqrt(tau2_upd + se_act^2)
        pi_lo <- est_upd - pi_half; pi_hi <- est_upd + pi_half
      } else if (K >= 3L) {
        pi_half <- t_pi_hts * sqrt(tau2_upd + se_act^2)
        pi_lo <- est_upd - pi_half; pi_hi <- est_upd + pi_half
      } else {
        pi_lo <- rep(NA_real_, length(yb_all)); pi_hi <- pi_lo
      }

      idx <- idx + 1L
      chunks[[idx]] <- list(
        weight = node_wt, estimate = est_upd, se = se_act,
        ci_lo = est_upd - half, ci_hi = est_upd + half,
        tau2 = tau2_upd, q = q_upd, i2 = i2_upd,
        pi_lo = pi_lo, pi_hi = pi_hi,
        new_weight_share = new_w / w_tot, uses_hksj = use_hksj
      )
    }
  }

  col <- function(nm) unlist(lapply(chunks, `[[`, nm), use.names = FALSE)
  wt <- col("weight")
  list(
    weight = wt, weight_raw_sum = sum(wt),
    estimate = col("estimate"), se = col("se"),
    ci_lo = col("ci_lo"), ci_hi = col("ci_hi"),
    tau2 = col("tau2"), q = col("q"), i2 = col("i2"),
    pi_lo = col("pi_lo"), pi_hi = col("pi_hi"),
    new_weight_share = col("new_weight_share"),
    uses_hksj = as.logical(col("uses_hksj"))
  )
}
