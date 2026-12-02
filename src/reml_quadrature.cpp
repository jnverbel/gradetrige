#include <Rcpp.h>
#include <Rmath.h>
#include <algorithm>
#include <cmath>
#include <limits>
#include <vector>

namespace {

constexpr int kRemlMaxIter = 100;
constexpr int kRemlMaxDouble = 60;
constexpr int kScanDecades = 33; // -4.0 to +4.0 in steps of 0.25 -> 33 points + 0 = 34

const std::vector<double>& reml_scan_multipliers() {
  static const std::vector<double> mults = []() {
    std::vector<double> m;
    m.reserve(1 + kScanDecades);
    m.push_back(0.0);
    for (int j = 0; j < kScanDecades; ++j) {
      m.push_back(std::pow(10.0, -4.0 + 0.25 * static_cast<double>(j)));
    }
    return m;
  }();
  return mults;
}

double median_copy(std::vector<double> x) {
  const std::size_t n = x.size();
  if (n == 0) return NA_REAL;
  std::sort(x.begin(), x.end());
  if (n % 2 == 1) {
    return x[n / 2];
  }
  return 0.5 * (x[n / 2 - 1] + x[n / 2]);
}

double mad_r(const std::vector<double>& x, double med) {
  std::vector<double> abs_dev(x.size());
  for (std::size_t i = 0; i < x.size(); ++i) {
    abs_dev[i] = std::abs(x[i] - med);
  }
  return 1.4826 * median_copy(std::move(abs_dev));
}

template <typename ScoreFn, typename LoglikFn>
double solve_reml_global(
    double scale,
    std::vector<double>& scan_buf,
    std::vector<double>& score_buf,
    ScoreFn&& score_fn,
    LoglikFn&& loglik_fn) {
  for (int it = 0; it < kRemlMaxDouble && score_buf.back() > 0.0; ++it) {
    const double next_t = 2.0 * scan_buf.back();
    scan_buf.push_back(next_t);
    score_buf.push_back(score_fn(next_t));
  }

  const bool zero_cand = (score_buf[0] <= 0.0);
  const std::size_t n_pts = scan_buf.size();
  std::vector<std::size_t> brackets;
  for (std::size_t j = 0; j + 1 < n_pts; ++j) {
    if (score_buf[j] > 0.0 && score_buf[j + 1] <= 0.0) {
      brackets.push_back(j);
    }
  }

  if (brackets.empty()) {
    return zero_cand ? 0.0 : scan_buf.back();
  }

  std::vector<double> roots;
  roots.reserve(brackets.size());
  for (std::size_t idx : brackets) {
    double a = scan_buf[idx];
    double b = scan_buf[idx + 1];
    double fa = score_buf[idx];
    double fb = score_buf[idx + 1];
    double root = b;
    if (fb < 0.0) {
      for (int it = 0; it < kRemlMaxIter; ++it) {
        double x = (a * fb - b * fa) / (fb - fa);
        const double lo_ab = std::min(a, b);
        const double hi_ab = std::max(a, b);
        if (!std::isfinite(x) || x < lo_ab || x > hi_ab) {
          x = 0.5 * (a + b);
        }
        const double fx = score_fn(x);
        const bool same = (fx * fb > 0.0);
        if (!same) {
          a = b;
          fa = fb;
        } else {
          fa *= 0.5;
        }
        b = x;
        fb = fx;
        root = x;
        if (fx == 0.0 ||
            std::abs(b - a) <= 1e-13 * std::max(std::abs(b), scale)) {
          break;
        }
      }
    }
    roots.push_back(root);
  }

  if (!zero_cand && roots.size() == 1) {
    return roots[0];
  }

  double best = 0.0;
  double best_ll = zero_cand ? loglik_fn(0.0)
                             : -std::numeric_limits<double>::infinity();
  for (double r : roots) {
    const double ll = loglik_fn(r);
    if (ll > best_ll) {
      best = r;
      best_ll = ll;
    }
  }
  return best;
}

double reml_tau2_observed(const double* yi, const double* vi, int k) {
  double w_sum = 0.0;
  double w2_sum = 0.0;
  for (int i = 0; i < k; ++i) {
    const double wi = 1.0 / vi[i];
    w_sum += wi;
    w2_sum += wi * wi;
  }
  const double c0 = w_sum - w2_sum / w_sum;
  const double scale = static_cast<double>(k - 1) / c0;

  auto score_fn = [&](double tau2) -> double {
    double sw = 0.0;
    double sw2 = 0.0;
    double swy = 0.0;
    for (int i = 0; i < k; ++i) {
      const double wi = 1.0 / (vi[i] + tau2);
      sw += wi;
      sw2 += wi * wi;
      swy += wi * yi[i];
    }
    const double mu = swy / sw;
    double ss2 = 0.0;
    for (int i = 0; i < k; ++i) {
      const double wi = 1.0 / (vi[i] + tau2);
      const double d = yi[i] - mu;
      ss2 += (wi * wi) * (d * d);
    }
    return ss2 - (sw - sw2 / sw);
  };

  auto loglik_fn = [&](double tau2) -> double {
    double sw = 0.0;
    double swy = 0.0;
    double sum_log = 0.0;
    for (int i = 0; i < k; ++i) {
      const double denom = vi[i] + tau2;
      const double wi = 1.0 / denom;
      sw += wi;
      swy += wi * yi[i];
      sum_log += std::log(denom);
    }
    const double mu = swy / sw;
    double q_re = 0.0;
    for (int i = 0; i < k; ++i) {
      const double wi = 1.0 / (vi[i] + tau2);
      const double d = yi[i] - mu;
      q_re += wi * (d * d);
    }
    return -0.5 * (sum_log + std::log(sw) + q_re);
  };

  const auto& mults = reml_scan_multipliers();
  std::vector<double> scan_buf(mults.size());
  std::vector<double> score_buf(mults.size());
  for (std::size_t j = 0; j < mults.size(); ++j) {
    scan_buf[j] = scale * mults[j];
    score_buf[j] = score_fn(scan_buf[j]);
  }
  return solve_reml_global(scale, scan_buf, score_buf, score_fn, loglik_fn);
}

struct MetaSummary {
  double estimate;
  double se;
  double se_wald;
  double se_hksj;
  double ci_lo;
  double ci_hi;
  double tau2;
  double q;
  double i2;
  double q_hksj;
  double pi_lo;
  double pi_hi;
  bool uses_hksj;
};

// estimator_code: 0 = DL, 1 = REML
// interval_code:  0 = wald, 1 = hksj, 2 = cochrane
// pi_mode:        0 = revman (z with wald, t_{K-1} with hksj), 1 = hts (t_{K-2} when K >= 3)
MetaSummary compute_observed_meta(
    const double* yi,
    const double* vi,
    int k,
    int estimator_code,
    int interval_code,
    double alpha,
    bool hksj_truncate,
    int pi_mode) {
  double w_sum = 0.0;
  double w2_sum = 0.0;
  double wy_sum = 0.0;
  for (int i = 0; i < k; ++i) {
    const double wi = 1.0 / vi[i];
    w_sum += wi;
    w2_sum += wi * wi;
    wy_sum += wi * yi[i];
  }
  const double y_fixed = wy_sum / w_sum;
  double q = 0.0;
  for (int i = 0; i < k; ++i) {
    const double d = yi[i] - y_fixed;
    q += (d * d) / vi[i];
  }
  const double c0 = w_sum - w2_sum / w_sum;
  const double tau2_dl = std::max(0.0, (q - static_cast<double>(k - 1)) / c0);
  const double tau2 = (estimator_code == 1) ? reml_tau2_observed(yi, vi, k) : tau2_dl;

  double sw_re = 0.0;
  double swy_re = 0.0;
  for (int i = 0; i < k; ++i) {
    const double wre = 1.0 / (vi[i] + tau2);
    sw_re += wre;
    swy_re += wre * yi[i];
  }
  const double est = swy_re / sw_re;
  const double se_wald = std::sqrt(1.0 / sw_re);

  double ss_re = 0.0;
  for (int i = 0; i < k; ++i) {
    const double wre = 1.0 / (vi[i] + tau2);
    const double d = yi[i] - est;
    ss_re += wre * (d * d);
  }
  const double q_hksj = ss_re / static_cast<double>(k - 1);
  const double q_eff = hksj_truncate ? std::max(1.0, q_hksj) : q_hksj;
  const double se_hksj = std::sqrt(q_eff / sw_re);

  const bool uses_hksj = (interval_code == 1) ||
                         (interval_code == 2 && k > 2 && tau2 > 0.0);
  const double z_crit = R::qnorm(1.0 - alpha / 2.0, 0.0, 1.0, 1, 0);
  const double t_crit = R::qt(1.0 - alpha / 2.0, static_cast<double>(k - 1), 1, 0);
  const double crit = uses_hksj ? t_crit : z_crit;
  const double se_active = uses_hksj ? se_hksj : se_wald;
  const double half = crit * se_active;

  double pi_lo = NA_REAL;
  double pi_hi = NA_REAL;
  if (pi_mode == 0) {
    const double pi_half = crit * std::sqrt(tau2 + se_active * se_active);
    pi_lo = est - pi_half;
    pi_hi = est + pi_half;
  } else if (k >= 3) {
    const double t_pi = R::qt(1.0 - alpha / 2.0, static_cast<double>(k - 2), 1, 0);
    const double pi_half = t_pi * std::sqrt(tau2 + se_active * se_active);
    pi_lo = est - pi_half;
    pi_hi = est + pi_half;
  }

  const double i2 = (q > 0.0) ? std::max(0.0, (q - static_cast<double>(k - 1)) / q) : 0.0;

  return MetaSummary{
      est,
      se_active,
      se_wald,
      se_hksj,
      est - half,
      est + half,
      tau2,
      q,
      i2,
      q_hksj,
      pi_lo,
      pi_hi,
      uses_hksj};
}

template <typename NodeVisitor>
void run_quadrature_engine(
    const Rcpp::NumericVector& yi_r,
    const Rcpp::NumericVector& vi_r,
    const Rcpp::NumericVector& ni_r,
    const Rcpp::NumericVector& n_new_r,
    const Rcpp::NumericVector& i2_beta_r,
    const Rcpp::NumericVector& mix_p_r,
    const Rcpp::NumericVector& mix_s2_r,
    const Rcpp::NumericVector& discordant_r,
    int estimator_code,
    int interval_code,
    double alpha,
    bool hksj_truncate,
    int pi_mode,
    NodeVisitor&& visit) {
  const int k = static_cast<int>(yi_r.size());
  const int m = static_cast<int>(n_new_r.size());
  const int K = k + m;
  const int n_mix = static_cast<int>(mix_p_r.size());

  std::vector<double> yi(k), vi(k), ni(k), w(k);
  double w_sum = 0.0, w2_sum = 0.0, w3_sum = 0.0, wy_sum = 0.0;
  for (int i = 0; i < k; ++i) {
    yi[i] = yi_r[i];
    vi[i] = vi_r[i];
    ni[i] = ni_r[i];
    w[i] = 1.0 / vi[i];
    w_sum += w[i];
    w2_sum += w[i] * w[i];
    w3_sum += w[i] * w[i] * w[i];
    wy_sum += w[i] * yi[i];
  }
  const double y_fixed = wy_sum / w_sum;
  double q = 0.0;
  for (int i = 0; i < k; ++i) {
    const double d = yi[i] - y_fixed;
    q += w[i] * (d * d);
  }
  const double c0 = w_sum - w2_sum / w_sum;

  std::vector<double> n_new(m);
  for (int j = 0; j < m; ++j) {
    n_new[j] = n_new_r[j];
  }

  constexpr int n_rho = 30;
  constexpr int n_centre = 81;
  constexpr int n_tail = 20;
  constexpr int n_yb = n_centre + n_tail;
  constexpr int n_q_grid = 5;
  const double u_node[3] = {-std::sqrt(3.0), 0.0, std::sqrt(3.0)};
  const double u_weight[3] = {1.0 / 6.0, 4.0 / 6.0, 1.0 / 6.0};

  const double s2_typical = static_cast<double>(k - 1) / c0;
  std::vector<double> tau2_grid(n_rho), w_rho(n_rho);
  const double q_floored = std::max(q, 1e-6);
  const double c_quad = w2_sum - 2.0 * w3_sum / w_sum + (w2_sum * w2_sum) / (w_sum * w_sum);
  double w_rho_sum = 0.0;
  for (int r = 0; r < n_rho; ++r) {
    const double rho = (static_cast<double>(r + 1) - 0.5) / static_cast<double>(n_rho) * 0.999;
    const double t2 = s2_typical * rho / (1.0 - rho);
    tau2_grid[r] = t2;
    const double q_mean = static_cast<double>(k - 1) + c0 * t2;
    const double q_var = 2.0 * static_cast<double>(k - 1) + 4.0 * c0 * t2 + 2.0 * c_quad * (t2 * t2);
    const double shape = (q_mean * q_mean) / q_var;
    const double scale_g = q_var / q_mean;
    w_rho[r] = R::dgamma(q_floored, shape, scale_g, 0) *
               R::dbeta(rho, i2_beta_r[0], i2_beta_r[1], 0);
    w_rho_sum += w_rho[r];
  }
  for (int r = 0; r < n_rho; ++r) {
    w_rho[r] /= w_rho_sum;
  }

  std::vector<double> mix_p(n_mix), mix_s2(n_mix), shrink(n_mix), sd_prior(n_mix);
  for (int j = 0; j < n_mix; ++j) {
    mix_p[j] = mix_p_r[j];
    mix_s2[j] = mix_s2_r[j];
    shrink[j] = mix_s2[j] / (mix_s2[j] + 1.0);
    sd_prior[j] = std::sqrt(mix_s2[j] + 1.0);
  }
  const double disc_share = discordant_r[0];
  const double disc_scale = discordant_r[1];

  std::vector<double> log_unit(k);
  for (int i = 0; i < k; ++i) {
    log_unit[i] = std::log(ni[i] * vi[i]);
  }
  const double med_lu = median_copy(log_unit);
  double unit_sd = mad_r(log_unit, med_lu) / std::sqrt(static_cast<double>(m));
  if (!std::isfinite(unit_sd)) unit_sd = 0.0;

  std::vector<double> centre_nodes(n_centre), tail_nodes(n_tail);
  for (int i = 0; i < n_centre; ++i) {
    centre_nodes[i] = R::qnorm((static_cast<double>(i + 1) - 0.5) / static_cast<double>(n_centre),
                               0.0, 1.0, 1, 0);
  }
  for (int i = 0; i < n_tail; ++i) {
    tail_nodes[i] = (static_cast<double>(i + 1) - 0.5) / static_cast<double>(n_tail);
  }

  const double z_crit = R::qnorm(1.0 - alpha / 2.0, 0.0, 1.0, 1, 0);
  const double t_crit = R::qt(1.0 - alpha / 2.0, static_cast<double>(K - 1), 1, 0);
  const double t_pi_hts = (K >= 3)
                              ? R::qt(1.0 - alpha / 2.0, static_cast<double>(K - 2), 1, 0)
                              : NA_REAL;
  const bool classic = (estimator_code == 0 && interval_code == 0 && !hksj_truncate);

  const auto& mults = reml_scan_multipliers();
  const std::size_t n_scan0 = mults.size();

  std::vector<double> v_new(m), wf(m), dev(m);
  std::vector<double> pw(n_mix), mean_j(n_mix), sd_j(n_mix);
  std::vector<double> yb(n_yb), edges(n_yb + 1), cdf(n_yb + 1), wy(n_yb);
  std::vector<double> q_new_vec, wq_vec;
  std::vector<double> scan_t0(n_scan0), bw_scan(n_scan0 * k);
  std::vector<double> bwy_scan(n_scan0), new_w_scan(n_scan0), new_w2_scan(n_scan0);
  std::vector<double> w_tot_scan(n_scan0), c_tot_scan(n_scan0), rat2_scan(n_scan0);
  std::vector<double> scan_buf, score_buf;
  scan_buf.reserve(n_scan0 + kRemlMaxDouble);
  score_buf.reserve(n_scan0 + kRemlMaxDouble);

  for (int a = 0; a < 3; ++a) {
    if (unit_sd == 0.0 && a != 1) continue;
    const double u_wt = (unit_sd == 0.0) ? 1.0 : u_weight[a];
    const double u_val = std::exp(med_lu + unit_sd * u_node[a]);

    double wf_sum = 0.0, wf_2 = 0.0, wf_3 = 0.0;
    for (int j = 0; j < m; ++j) {
      v_new[j] = u_val / n_new[j];
      wf[j] = 1.0 / v_new[j];
      wf_sum += wf[j];
      wf_2 += wf[j] * wf[j];
      wf_3 += wf[j] * wf[j] * wf[j];
    }
    const double c_new = wf_sum - wf_2 / wf_sum;
    const double w_all = w_sum + wf_sum;
    const double c_all = w_all - (w2_sum + wf_2) / w_all;
    const double between = w_sum * wf_sum / w_all;
    const double scale_upd = static_cast<double>(K - 1) / c_all;

    for (int r = 0; r < n_rho; ++r) {
      Rcpp::checkUserInterrupt();
      const double outer_wt = u_wt * w_rho[r];
      const double tau2 = tau2_grid[r];

      double sw_true = 0.0, swy_true = 0.0;
      for (int i = 0; i < k; ++i) {
        const double wt_i = 1.0 / (vi[i] + tau2);
        sw_true += wt_i;
        swy_true += wt_i * yi[i];
      }
      const double var0 = 1.0 / sw_true;
      const double y0 = swy_true * var0;
      const double z0 = y0 / std::sqrt(var0);

      double pw_sum = 0.0;
      for (int j = 0; j < n_mix; ++j) {
        pw[j] = mix_p[j] * R::dnorm(z0, 0.0, sd_prior[j], 0);
        pw_sum += pw[j];
      }
      double mean_bar = 0.0;
      double max_sd = 0.0;
      double lo = std::numeric_limits<double>::infinity();
      double hi = -std::numeric_limits<double>::infinity();
      for (int j = 0; j < n_mix; ++j) {
        pw[j] /= pw_sum;
        mean_j[j] = y0 * shrink[j];
        sd_j[j] = std::sqrt(var0 * shrink[j] + 1.0 / wf_sum + tau2 * wf_2 / (wf_sum * wf_sum));
        mean_bar += mean_j[j];
        if (sd_j[j] > max_sd) max_sd = sd_j[j];
        lo = std::min(lo, mean_j[j] - 4.0 * disc_scale * sd_j[j]);
        hi = std::max(hi, mean_j[j] + 4.0 * disc_scale * sd_j[j]);
      }
      mean_bar /= static_cast<double>(n_mix);

      for (int i = 0; i < n_centre; ++i) {
        yb[i] = mean_bar + centre_nodes[i] * max_sd;
      }
      for (int i = 0; i < n_tail; ++i) {
        yb[n_centre + i] = lo + tail_nodes[i] * (hi - lo);
      }
      std::sort(yb.begin(), yb.end());

      edges[0] = yb[0] - 0.5 * (yb[1] - yb[0]);
      for (int i = 1; i < n_yb; ++i) {
        edges[i] = 0.5 * (yb[i - 1] + yb[i]);
      }
      edges[n_yb] = yb[n_yb - 1] + 0.5 * (yb[n_yb - 1] - yb[n_yb - 2]);

      for (int i = 0; i <= n_yb; ++i) {
        const double u_edge = edges[i];
        double c_val = 0.0;
        for (int j = 0; j < n_mix; ++j) {
          c_val += pw[j] * ((1.0 - disc_share) * R::pnorm(u_edge, mean_j[j], sd_j[j], 1, 0) +
                            disc_share * R::pnorm(u_edge, mean_j[j], disc_scale * sd_j[j], 1, 0));
        }
        cdf[i] = c_val;
      }
      for (int i = 0; i < n_yb; ++i) {
        wy[i] = cdf[i + 1] - cdf[i];
      }

      double dev_sum = 1.0;
      if (m == 1) {
        q_new_vec.assign(1, 0.0);
        wq_vec.assign(1, 1.0);
        dev[0] = 0.0;
      } else {
        const double e_q = static_cast<double>(m - 1) + c_new * tau2;
        const double c_new_quad = wf_2 - 2.0 * wf_3 / wf_sum + (wf_2 * wf_2) / (wf_sum * wf_sum);
        const double v_q = 2.0 * static_cast<double>(m - 1) + 4.0 * c_new * tau2 +
                           2.0 * c_new_quad * (tau2 * tau2);
        const double shape_q = (e_q * e_q) / v_q;
        const double scale_q = v_q / e_q;
        q_new_vec.resize(n_q_grid);
        wq_vec.assign(n_q_grid, 1.0 / static_cast<double>(n_q_grid));
        for (int qi = 0; qi < n_q_grid; ++qi) {
          const double p_q = (static_cast<double>(qi + 1) - 0.5) / static_cast<double>(n_q_grid);
          q_new_vec[qi] = R::qgamma(p_q, shape_q, scale_q, 1, 0);
        }

        double wf2_s = 0.0;
        for (int j = 0; j < m; ++j) {
          wf2_s += (wf[j] * wf[j]) * (v_new[j] + tau2);
        }
        const double term3 = wf2_s / (wf_sum * wf_sum);
        dev_sum = 0.0;
        for (int j = 0; j < m; ++j) {
          const double s_j = v_new[j] + tau2;
          dev[j] = s_j * (1.0 - 2.0 * wf[j] / wf_sum) + term3;
          dev_sum += wf[j] * dev[j];
        }
      }

      if (estimator_code == 1) {
        for (std::size_t s = 0; s < n_scan0; ++s) {
          const double t_s = scale_upd * mults[s];
          scan_t0[s] = t_s;
          double sw_b = 0.0, sw2_b = 0.0, swy_b = 0.0;
          double* bw_row = &bw_scan[s * k];
          for (int i = 0; i < k; ++i) {
            const double wi = 1.0 / (vi[i] + t_s);
            bw_row[i] = wi;
            sw_b += wi;
            sw2_b += wi * wi;
            swy_b += wi * yi[i];
          }
          double nw = 0.0, nw2 = 0.0, nw2_dev = 0.0;
          for (int j = 0; j < m; ++j) {
            const double wnj = 1.0 / (v_new[j] + t_s);
            nw += wnj;
            const double wnj2 = wnj * wnj;
            nw2 += wnj2;
            if (m > 1) nw2_dev += wnj2 * dev[j];
          }
          bwy_scan[s] = swy_b;
          new_w_scan[s] = nw;
          new_w2_scan[s] = nw2;
          const double wt_s = sw_b + nw;
          w_tot_scan[s] = wt_s;
          c_tot_scan[s] = wt_s - (sw2_b + nw2) / wt_s;
          rat2_scan[s] = (m > 1) ? (nw2_dev / dev_sum) : 0.0;
        }
      }

      const int n_q_cur = static_cast<int>(q_new_vec.size());
      for (int qi = 0; qi < n_q_cur; ++qi) {
        const double q_val = q_new_vec[qi];
        const double wq_val = wq_vec[qi];

        for (int yi_idx = 0; yi_idx < n_yb; ++yi_idx) {
          const double yb_val = yb[yi_idx];
          const double node_wt = outer_wt * wy[yi_idx] * wq_val;
          const double d_fixed = yb_val - y_fixed;
          const double q_upd = q + between * (d_fixed * d_fixed) + q_val;
          const double i2_upd = (q_upd > 0.0)
                                    ? std::max(0.0, (q_upd - static_cast<double>(K - 1)) / q_upd)
                                    : 0.0;

          if (classic) {
            const double tau2_upd = std::max(0.0, (q_upd - static_cast<double>(K - 1)) / c_all);
            double sw_b = 0.0, swy_b = 0.0;
            for (int i = 0; i < k; ++i) {
              const double wi = 1.0 / (vi[i] + tau2_upd);
              sw_b += wi;
              swy_b += wi * yi[i];
            }
            double nw = 0.0;
            for (int j = 0; j < m; ++j) {
              nw += 1.0 / (v_new[j] + tau2_upd);
            }
            const double w_tot = sw_b + nw;
            const double est_upd = (swy_b + nw * yb_val) / w_tot;
            const double se_upd = 1.0 / std::sqrt(w_tot);
            const double half = z_crit * se_upd;
            double pi_lo = NA_REAL, pi_hi = NA_REAL;
            if (pi_mode == 0) {
              const double pi_half = z_crit * std::sqrt(tau2_upd + 1.0 / w_tot);
              pi_lo = est_upd - pi_half;
              pi_hi = est_upd + pi_half;
            } else if (K >= 3) {
              const double pi_half = t_pi_hts * std::sqrt(tau2_upd + 1.0 / w_tot);
              pi_lo = est_upd - pi_half;
              pi_hi = est_upd + pi_half;
            }
            visit(node_wt, est_upd, se_upd, est_upd - half, est_upd + half,
                  tau2_upd, q_upd, i2_upd, pi_lo, pi_hi, nw / w_tot, false);
            continue;
          }

          double tau2_upd = std::max(0.0, (q_upd - static_cast<double>(K - 1)) / c_all);
          if (estimator_code == 1) {
            scan_buf.assign(scan_t0.begin(), scan_t0.end());
            score_buf.resize(n_scan0);
            for (std::size_t s = 0; s < n_scan0; ++s) {
              const double est_s = (bwy_scan[s] + new_w_scan[s] * yb_val) / w_tot_scan[s];
              const double* bw_row = &bw_scan[s * k];
              double ss2_b = 0.0;
              for (int i = 0; i < k; ++i) {
                const double d = yi[i] - est_s;
                const double wi = bw_row[i];
                ss2_b += (wi * wi) * (d * d);
              }
              const double dn = yb_val - est_s;
              score_buf[s] = ss2_b + q_val * rat2_scan[s] +
                             new_w2_scan[s] * (dn * dn) - c_tot_scan[s];
            }

            auto node_score = [&](double t2) -> double {
              double sw_b = 0.0, sw2_b = 0.0, swy_b = 0.0;
              for (int i = 0; i < k; ++i) {
                const double wi = 1.0 / (vi[i] + t2);
                sw_b += wi;
                sw2_b += wi * wi;
                swy_b += wi * yi[i];
              }
              double nw = 0.0, nw2 = 0.0, nw2_dev = 0.0;
              for (int j = 0; j < m; ++j) {
                const double wnj = 1.0 / (v_new[j] + t2);
                nw += wnj;
                const double wnj2 = wnj * wnj;
                nw2 += wnj2;
                if (m > 1) nw2_dev += wnj2 * dev[j];
              }
              const double wt = sw_b + nw;
              const double est = (swy_b + nw * yb_val) / wt;
              double ss2_b = 0.0;
              for (int i = 0; i < k; ++i) {
                const double wi = 1.0 / (vi[i] + t2);
                const double d = yi[i] - est;
                ss2_b += (wi * wi) * (d * d);
              }
              const double dn = yb_val - est;
              const double rat2 = (m > 1) ? (nw2_dev / dev_sum) : 0.0;
              return ss2_b + q_val * rat2 + nw2 * (dn * dn) - (wt - (sw2_b + nw2) / wt);
            };

            auto node_loglik = [&](double t2) -> double {
              double sw_b = 0.0, swy_b = 0.0, log_b = 0.0;
              for (int i = 0; i < k; ++i) {
                const double wi = 1.0 / (vi[i] + t2);
                sw_b += wi;
                swy_b += wi * yi[i];
                log_b += std::log(wi);
              }
              double nw = 0.0, log_n = 0.0, nw_dev = 0.0;
              for (int j = 0; j < m; ++j) {
                const double wnj = 1.0 / (v_new[j] + t2);
                nw += wnj;
                log_n += std::log(wnj);
                if (m > 1) nw_dev += wnj * dev[j];
              }
              const double wt = sw_b + nw;
              const double est = (swy_b + nw * yb_val) / wt;
              double ss1_b = 0.0;
              for (int i = 0; i < k; ++i) {
                const double wi = 1.0 / (vi[i] + t2);
                const double d = yi[i] - est;
                ss1_b += wi * (d * d);
              }
              const double dn = yb_val - est;
              const double rat1 = (m > 1) ? (nw_dev / dev_sum) : 0.0;
              return 0.5 * (log_b + log_n - std::log(wt) - ss1_b -
                            q_val * rat1 - nw * (dn * dn));
            };

            tau2_upd = solve_reml_global(scale_upd, scan_buf, score_buf, node_score, node_loglik);
          }

          double sw_b = 0.0, swy_b = 0.0;
          for (int i = 0; i < k; ++i) {
            const double wi = 1.0 / (vi[i] + tau2_upd);
            sw_b += wi;
            swy_b += wi * yi[i];
          }
          double nw = 0.0, nw_dev = 0.0;
          for (int j = 0; j < m; ++j) {
            const double wnj = 1.0 / (v_new[j] + tau2_upd);
            nw += wnj;
            if (m > 1) nw_dev += wnj * dev[j];
          }
          const double w_tot = sw_b + nw;
          const double est_upd = (swy_b + nw * yb_val) / w_tot;
          const double se_wald = 1.0 / std::sqrt(w_tot);

          const bool use_hksj = (interval_code == 1) ||
                                (interval_code == 2 && K > 2 && tau2_upd > 0.0);
          double se_active = se_wald;
          double crit = z_crit;
          if (interval_code != 0) {
            double ss_b = 0.0;
            for (int i = 0; i < k; ++i) {
              const double wi = 1.0 / (vi[i] + tau2_upd);
              const double d = yi[i] - est_upd;
              ss_b += wi * (d * d);
            }
            const double dn = yb_val - est_upd;
            const double rat1 = (m > 1) ? (nw_dev / dev_sum) : 0.0;
            const double ss = ss_b + q_val * rat1 + nw * (dn * dn);
            const double q_hk = ss / static_cast<double>(K - 1);
            const double q_eff = hksj_truncate ? std::max(1.0, q_hk) : q_hk;
            const double se_hksj = std::sqrt(q_eff / w_tot);
            if (use_hksj) {
              se_active = se_hksj;
              crit = t_crit;
            }
          }

          const double half = crit * se_active;
          double pi_lo = NA_REAL, pi_hi = NA_REAL;
          if (pi_mode == 0) {
            const double pi_half = crit * std::sqrt(tau2_upd + se_active * se_active);
            pi_lo = est_upd - pi_half;
            pi_hi = est_upd + pi_half;
          } else if (K >= 3) {
            const double pi_half = t_pi_hts * std::sqrt(tau2_upd + se_active * se_active);
            pi_lo = est_upd - pi_half;
            pi_hi = est_upd + pi_half;
          }

          visit(node_wt, est_upd, se_active, est_upd - half, est_upd + half,
                tau2_upd, q_upd, i2_upd, pi_lo, pi_hi, nw / w_tot, use_hksj);
        }
      }
    }
  }
}

} // namespace

// [[Rcpp::export]]
double cpp_reml_tau2(Rcpp::NumericVector yi, Rcpp::NumericVector vi) {
  return reml_tau2_observed(REAL(yi), REAL(vi), static_cast<int>(yi.size()));
}

// [[Rcpp::export]]
Rcpp::List cpp_analyse_meta(
    Rcpp::NumericVector yi,
    Rcpp::NumericVector vi,
    int estimator_code,
    int interval_code,
    double alpha,
    bool hksj_truncate,
    int pi_mode) {
  const MetaSummary s = compute_observed_meta(
      REAL(yi), REAL(vi), static_cast<int>(yi.size()),
      estimator_code, interval_code, alpha, hksj_truncate, pi_mode);

  return Rcpp::List::create(
      Rcpp::Named("estimate") = s.estimate,
      Rcpp::Named("se") = s.se,
      Rcpp::Named("se_wald") = s.se_wald,
      Rcpp::Named("se_hksj") = s.se_hksj,
      Rcpp::Named("ci_lo") = s.ci_lo,
      Rcpp::Named("ci_hi") = s.ci_hi,
      Rcpp::Named("tau2") = s.tau2,
      Rcpp::Named("q") = s.q,
      Rcpp::Named("i2") = s.i2,
      Rcpp::Named("q_hksj") = s.q_hksj,
      Rcpp::Named("pi_lo") = s.pi_lo,
      Rcpp::Named("pi_hi") = s.pi_hi,
      Rcpp::Named("uses_hksj") = s.uses_hksj);
}

// [[Rcpp::export]]
Rcpp::List cpp_project_nodes(
    Rcpp::NumericVector yi,
    Rcpp::NumericVector vi,
    Rcpp::NumericVector ni,
    Rcpp::NumericVector n_new,
    Rcpp::NumericVector i2_beta,
    Rcpp::NumericVector mix_p,
    Rcpp::NumericVector mix_s2,
    Rcpp::NumericVector discordant,
    int estimator_code,
    int interval_code,
    double alpha,
    bool hksj_truncate,
    int pi_mode) {
  const int m = static_cast<int>(n_new.size());
  const std::size_t cap = static_cast<std::size_t>(30 * 3 * 101 * (m == 1 ? 1 : 5));

  std::vector<double> weight;
  std::vector<double> estimate;
  std::vector<double> se;
  std::vector<double> ci_lo;
  std::vector<double> ci_hi;
  std::vector<double> tau2;
  std::vector<double> q;
  std::vector<double> i2;
  std::vector<double> pi_lo;
  std::vector<double> pi_hi;
  std::vector<double> new_weight_share;
  std::vector<int> uses_hksj;

  weight.reserve(cap);
  estimate.reserve(cap);
  se.reserve(cap);
  ci_lo.reserve(cap);
  ci_hi.reserve(cap);
  tau2.reserve(cap);
  q.reserve(cap);
  i2.reserve(cap);
  pi_lo.reserve(cap);
  pi_hi.reserve(cap);
  new_weight_share.reserve(cap);
  uses_hksj.reserve(cap);

  double wt_sum = 0.0;
  run_quadrature_engine(
      yi, vi, ni, n_new, i2_beta, mix_p, mix_s2, discordant,
      estimator_code, interval_code, alpha, hksj_truncate, pi_mode,
      [&](double w_node, double est, double se_val, double c_lo, double c_hi,
          double t2, double q_val, double i2_val, double p_lo, double p_hi,
          double w_share, bool hksj_flag) {
        wt_sum += w_node;
        weight.push_back(w_node);
        estimate.push_back(est);
        se.push_back(se_val);
        ci_lo.push_back(c_lo);
        ci_hi.push_back(c_hi);
        tau2.push_back(t2);
        q.push_back(q_val);
        i2.push_back(i2_val);
        pi_lo.push_back(p_lo);
        pi_hi.push_back(p_hi);
        new_weight_share.push_back(w_share);
        uses_hksj.push_back(hksj_flag ? 1 : 0);
      });

  Rcpp::LogicalVector uses_hksj_r(uses_hksj.begin(), uses_hksj.end());
  return Rcpp::List::create(
      Rcpp::Named("weight") = Rcpp::wrap(weight),
      Rcpp::Named("weight_raw_sum") = wt_sum,
      Rcpp::Named("estimate") = Rcpp::wrap(estimate),
      Rcpp::Named("se") = Rcpp::wrap(se),
      Rcpp::Named("ci_lo") = Rcpp::wrap(ci_lo),
      Rcpp::Named("ci_hi") = Rcpp::wrap(ci_hi),
      Rcpp::Named("tau2") = Rcpp::wrap(tau2),
      Rcpp::Named("q") = Rcpp::wrap(q),
      Rcpp::Named("i2") = Rcpp::wrap(i2),
      Rcpp::Named("pi_lo") = Rcpp::wrap(pi_lo),
      Rcpp::Named("pi_hi") = Rcpp::wrap(pi_hi),
      Rcpp::Named("new_weight_share") = Rcpp::wrap(new_weight_share),
      Rcpp::Named("uses_hksj") = uses_hksj_r);
}

// [[Rcpp::export]]
Rcpp::List cpp_status_change(
    Rcpp::NumericVector yi,
    Rcpp::NumericVector vi,
    Rcpp::NumericVector ni,
    Rcpp::NumericVector n_new,
    Rcpp::NumericVector i2_beta,
    Rcpp::NumericVector mix_p,
    Rcpp::NumericVector mix_s2,
    Rcpp::NumericVector discordant,
    double threshold,
    bool base_excludes_ci,
    bool base_excludes_pi,
    int estimator_code,
    int interval_code,
    double alpha,
    bool hksj_truncate,
    int pi_mode) {
  double p_ci = 0.0;
  double p_pi = 0.0;
  double mean_tau2 = 0.0;
  double mean_i2 = 0.0;
  double mean_w_share = 0.0;

  run_quadrature_engine(
      yi, vi, ni, n_new, i2_beta, mix_p, mix_s2, discordant,
      estimator_code, interval_code, alpha, hksj_truncate, pi_mode,
      [&](double w_node, double /*est*/, double /*se_val*/, double c_lo, double c_hi,
          double t2, double /*q_val*/, double i2_val, double p_lo, double p_hi,
          double w_share, bool /*hksj_flag*/) {
        const bool excl_ci = (c_lo > threshold) || (c_hi < threshold);
        if (excl_ci != base_excludes_ci) {
          p_ci += w_node;
        }
        if (std::isfinite(p_lo) && std::isfinite(p_hi)) {
          const bool excl_pi = (p_lo > threshold) || (p_hi < threshold);
          if (excl_pi != base_excludes_pi) {
            p_pi += w_node;
          }
        }
        mean_tau2 += w_node * t2;
        mean_i2 += w_node * i2_val;
        mean_w_share += w_node * w_share;
      });

  return Rcpp::List::create(
      Rcpp::Named("p_change") = std::min(1.0, std::max(0.0, p_ci)),
      Rcpp::Named("p_pi_change") = std::min(1.0, std::max(0.0, p_pi)),
      Rcpp::Named("mean_tau2") = mean_tau2,
      Rcpp::Named("mean_i2") = mean_i2,
      Rcpp::Named("mean_new_weight_share") = mean_w_share);
}
