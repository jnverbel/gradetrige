/*
 * gradetrige — Exact Deterministic Dual-Phase Engine (Browser / Worker / Node)
 * Mirrors src/reml_quadrature.cpp, R/priors.R, R/grade-engine.R, R/applicability.R,
 * R/i18n.R and inst/rules/profile_*.yaml to IEEE-754 precision (< 1e-10 vs R/C++).
 */
(function initGradetrigeKernel(root) {
  "use strict";

  const SQRT2 = Math.SQRT2;
  const SQRT2PI = Math.sqrt(2 * Math.PI);
  const REML_MAX_ITER = 100;
  const REML_MAX_DOUBLE = 60;
  const GRADE_TIERS = ["very_low", "low", "moderate", "high"];
  const RATIO_MEASURES = new Set(["RR", "OR", "HR", "IRR", "ROM"]);
  const BINARY_MEASURES = new Set(["RR", "OR", "RD"]);

  const REML_MULTS = (function buildMults() {
    const out = new Float64Array(34);
    out[0] = 0.0;
    for (let j = 0; j < 33; j++) {
      out[j + 1] = Math.pow(10.0, -4.0 + 0.25 * j);
    }
    return out;
  })();

  const PRIORS = {
    binary: {
      i2_beta: [1.102619556, 3.049364878],
      snr_mix: {
        p: [0.48342309746, 0.46777942357, 0.04879747896],
        s2: [0.4973699389, 6.6303479816, 44.7130776648]
      },
      discordant: [0.02028628539, 4.92833513695]
    },
    other: {
      i2_beta: [1.225823642, 1.178202813],
      snr_mix: {
        p: [0.758111930609, 0.238155202439, 0.003732866952],
        s2: [3.768965958, 18.974195961, 252.082413556]
      },
      discordant: [0.02028628539, 4.92833513695]
    }
  };

  const PROFILES = {
    default: {
      profile_id: "default",
      schema_version: "1.1.0",
      imprecision: {
        max_downgrade: 2, large_effect_rr: 0.7, large_effect_smd: 0.8,
        or_ci_ratio_two_levels: 2.5, rr_ci_ratio_two_levels: 3.0,
        continuous_default_ois: 800, continuous_ois_two_levels_fraction: 0.3,
        ois_alpha: 0.05, ois_power: 0.8, ois_rrr: 0.25
      },
      inconsistency: {
        i2_floor: 0.3, i2_serious: 0.5, i2_very_serious: 0.75,
        max_downgrade: 1, require_pi_cross_threshold: true,
        max_combined_stat_downgrade: 3, method: "i2_pi",
        core_grade3: { ci_level: 0.95, min_opposite_share: 0.3333 }
      },
      magnitude_smd: { small: 0.2, moderate: 0.5, large: 0.8 },
      magnitude_rd: { small: 0.01, moderate: 0.025, large: 0.05 },
      magnitude_mid_multipliers: { moderate: 2.5, large: 5.0 },
      magnitude_ratio_fallback: { mid_rr: 0.8, large_rr: 0.5 },
      surveillance: { p_critical: 0.5, p_prioritize: 0.2, p_monitor: 0.05 }
    },
    who: {
      profile_id: "who",
      schema_version: "1.1.0",
      imprecision: {
        max_downgrade: 3, large_effect_rr: 0.7, large_effect_smd: 0.8,
        or_ci_ratio_two_levels: 2.5, rr_ci_ratio_two_levels: 3.0,
        continuous_default_ois: 800, continuous_ois_two_levels_fraction: 0.3,
        ois_alpha: 0.05, ois_power: 0.8, ois_rrr: 0.25
      },
      inconsistency: {
        i2_floor: 0.3, i2_serious: 0.5, i2_very_serious: 0.75,
        max_downgrade: 1, require_pi_cross_threshold: true,
        max_combined_stat_downgrade: 3, method: "i2_pi",
        core_grade3: { ci_level: 0.95, min_opposite_share: 0.3333 }
      },
      magnitude_smd: { small: 0.2, moderate: 0.5, large: 0.8 },
      magnitude_rd: { small: 0.01, moderate: 0.025, large: 0.05 },
      magnitude_mid_multipliers: { moderate: 2.5, large: 5.0 },
      magnitude_ratio_fallback: { mid_rr: 0.8, large_rr: 0.5 },
      surveillance: { p_critical: 0.45, p_prioritize: 0.15, p_monitor: 0.05 }
    },
    oncology: {
      profile_id: "oncology",
      schema_version: "1.1.0",
      imprecision: {
        max_downgrade: 3, large_effect_rr: 0.7, large_effect_smd: 0.8,
        or_ci_ratio_two_levels: 2.5, rr_ci_ratio_two_levels: 3.0,
        continuous_default_ois: 800, continuous_ois_two_levels_fraction: 0.4,
        ois_alpha: 0.05, ois_power: 0.8, ois_rrr: 0.2
      },
      inconsistency: {
        i2_floor: 0.3, i2_serious: 0.5, i2_very_serious: 0.75,
        max_downgrade: 1, require_pi_cross_threshold: true,
        max_combined_stat_downgrade: 3, method: "i2_pi",
        core_grade3: { ci_level: 0.95, min_opposite_share: 0.3333 }
      },
      magnitude_smd: { small: 0.2, moderate: 0.5, large: 0.8 },
      magnitude_rd: { small: 0.01, moderate: 0.03, large: 0.06 },
      magnitude_mid_multipliers: { moderate: 2.5, large: 5.0 },
      magnitude_ratio_fallback: { mid_rr: 0.8, large_rr: 0.5 },
      surveillance: { p_critical: 0.4, p_prioritize: 0.15, p_monitor: 0.05 }
    },
    cardiology: {
      profile_id: "cardiology",
      schema_version: "1.1.0",
      imprecision: {
        max_downgrade: 2, large_effect_rr: 0.75, large_effect_smd: 0.8,
        or_ci_ratio_two_levels: 2.5, rr_ci_ratio_two_levels: 3.0,
        continuous_default_ois: 800, continuous_ois_two_levels_fraction: 0.3,
        ois_alpha: 0.05, ois_power: 0.8, ois_rrr: 0.2
      },
      inconsistency: {
        i2_floor: 0.3, i2_serious: 0.5, i2_very_serious: 0.75,
        max_downgrade: 1, require_pi_cross_threshold: true,
        max_combined_stat_downgrade: 3, method: "i2_pi",
        core_grade3: { ci_level: 0.95, min_opposite_share: 0.3333 }
      },
      magnitude_smd: { small: 0.2, moderate: 0.5, large: 0.8 },
      magnitude_rd: { small: 0.005, moderate: 0.02, large: 0.04 },
      magnitude_mid_multipliers: { moderate: 2.5, large: 5.0 },
      magnitude_ratio_fallback: { mid_rr: 0.8, large_rr: 0.5 },
      surveillance: { p_critical: 0.45, p_prioritize: 0.15, p_monitor: 0.05 }
    }
  };

  /* -------------------- High-precision special functions -------------------- */

  // Cody (1969) rational Chebyshev approximation for erfc(x), accurate to ~1e-15
  function erfc(x) {
    if (Number.isNaN(x)) return NaN;
    const ax = Math.abs(x);
    let r;
    if (ax <= 0.46875) {
      const y = ax * ax;
      const p = ((((1.85781706184603153e-1 * y + 3.16112374387056560e0) * y +
        1.13864154151050156e2) * y + 3.77485237685302021e2) * y + 3.20937758913846947e3);
      const q = ((((y + 2.36012909523441209e1) * y + 2.44024637934444173e2) * y +
        1.28261652607737228e3) * y + 2.84423683343917062e3);
      const erfVal = x * (p / q);
      return 1.0 - erfVal;
    } else if (ax <= 4.0) {
      const p = (((((((2.15311535474403846e-8 * ax + 5.64188496988670089e-1) * ax +
        8.88314979438837594e0) * ax + 6.61191906371416295e1) * ax +
        2.98635138197400131e2) * ax + 8.81952221241769090e2) * ax +
        1.71204761263407058e3) * ax + 2.05107837782607147e3) * ax + 1.23033935479799725e3;
      const q = (((((((ax + 1.57449261107098347e1) * ax + 1.17693950891312499e2) * ax +
        5.37181101862009858e2) * ax + 1.62138957456669019e3) * ax +
        3.29079923573345963e3) * ax + 4.36261909014324716e3) * ax +
        3.43936767414372164e3) * ax + 1.23033935480374942e3;
      r = Math.exp(-ax * ax) * (p / q);
    } else if (ax < 27.0) {
      const y = 1.0 / (ax * ax);
      const p = y * (((((1.63153871373020978e-2 * y + 3.05326634961232344e-1) * y +
        3.60344899949804439e-1) * y + 1.25781726111229246e-1) * y +
        1.60837851487422766e-2) * y + 6.58749161529837803e-4);
      const q = (((((y + 2.56852019228982242e0) * y + 1.87295284992346047e0) * y +
        5.27905102951428412e-1) * y + 6.05183413124413191e-2) * y + 2.33520497626869185e-3);
      r = (Math.exp(-ax * ax) / ax) * (0.56418958354775628695 - p / q);
    } else {
      r = 0.0;
    }
    return x < 0.0 ? 2.0 - r : r;
  }

  function pnormStd(z) {
    return 0.5 * erfc(-z / SQRT2);
  }

  function pnorm(x, mean, sd) {
    return pnormStd((x - mean) / sd);
  }

  function dnorm(x, mean, sd) {
    const z = (x - mean) / sd;
    return Math.exp(-0.5 * z * z) / (SQRT2PI * sd);
  }

  // Acklam's rational approximation + 1 Halley refinement step (~1e-16 accuracy)
  function qnorm(p) {
    if (p <= 0) return p === 0 ? -Infinity : NaN;
    if (p >= 1) return p === 1 ? Infinity : NaN;
    const a1 = -3.969683028665376e1, a2 = 2.209460984245205e2, a3 = -2.759285104469687e2,
          a4 = 1.383577518672690e2, a5 = -3.066479806614716e1, a6 = 2.506628277459239e0;
    const b1 = -5.447609879822406e1, b2 = 1.615858368580409e2, b3 = -1.556989798598866e2,
          b4 = 6.680131188771972e1, b5 = -1.328068155288572e1;
    const c1 = -7.784894002430293e-3, c2 = -3.223964580411365e-1, c3 = -2.400758277161838e0,
          c4 = -2.549732539343734e0, c5 = 4.374664141464968e0, c6 = 2.938163982698783e0;
    const d1 = 7.784695709041462e-3, d2 = 3.224671290700398e-1, d3 = 2.445134137142996e0,
          d4 = 3.754408661907416e0;
    const pLow = 0.02425, pHigh = 1.0 - pLow;
    let x;
    if (p < pLow) {
      const q = Math.sqrt(-2.0 * Math.log(p));
      x = (((((c1 * q + c2) * q + c3) * q + c4) * q + c5) * q + c6) /
          ((((d1 * q + d2) * q + d3) * q + d4) * q + 1.0);
    } else if (p <= pHigh) {
      const q = p - 0.5;
      const r = q * q;
      x = (((((a1 * r + a2) * r + a3) * r + a4) * r + a5) * r + a6) * q /
          (((((b1 * r + b2) * r + b3) * r + b4) * r + b5) * r + 1.0);
    } else {
      const q = Math.sqrt(-2.0 * Math.log(1.0 - p));
      x = -(((((c1 * q + c2) * q + c3) * q + c4) * q + c5) * q + c6) /
           ((((d1 * q + d2) * q + d3) * q + d4) * q + 1.0);
    }
    const e = pnormStd(x) - p;
    const u = e * SQRT2PI * Math.exp(0.5 * x * x);
    x -= u / (1.0 + 0.5 * x * u);
    return x;
  }

  const LANCZOS_COEF = [
    0.99999999999980993,
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7
  ];

  function lgamma(z) {
    if (z < 0.5) {
      return Math.log(Math.PI / Math.sin(Math.PI * z)) - lgamma(1.0 - z);
    }
    z -= 1.0;
    let x = LANCZOS_COEF[0];
    for (let i = 1; i < LANCZOS_COEF.length; i++) {
      x += LANCZOS_COEF[i] / (z + i);
    }
    const t = z + 7.5;
    return 0.5 * Math.log(2.0 * Math.PI) + (z + 0.5) * Math.log(t) - t + Math.log(x);
  }

  function lbeta(a, b) {
    return lgamma(a) + lgamma(b) - lgamma(a + b);
  }

  function dgamma(x, shape, scale) {
    if (x <= 0) return x === 0 && shape === 1 ? 1.0 / scale : 0.0;
    return Math.exp((shape - 1.0) * Math.log(x) - x / scale - shape * Math.log(scale) - lgamma(shape));
  }

  function dbeta(x, a, b) {
    if (x <= 0 || x >= 1) return 0.0;
    return Math.exp((a - 1.0) * Math.log(x) + (b - 1.0) * Math.log(1.0 - x) - lbeta(a, b));
  }

  // Regularized lower incomplete gamma P(a, x)
  function gammaincP(a, x) {
    if (x <= 0) return 0.0;
    const gln = lgamma(a);
    if (x < a + 1.0) {
      let ap = a;
      let del = 1.0 / a;
      let sum = del;
      for (let n = 1; n <= 300; n++) {
        ap += 1.0;
        del *= x / ap;
        sum += del;
        if (Math.abs(del) < Math.abs(sum) * 1e-15) break;
      }
      return sum * Math.exp(-x + a * Math.log(x) - gln);
    }
    let b = x + 1.0 - a;
    let c = 1.0 / 1e-30;
    let d = 1.0 / b;
    let h = d;
    for (let i = 1; i <= 300; i++) {
      const an = -i * (i - a);
      b += 2.0;
      d = an * d + b;
      if (Math.abs(d) < 1e-30) d = 1e-30;
      c = b + an / c;
      if (Math.abs(c) < 1e-30) c = 1e-30;
      d = 1.0 / d;
      const del = d * c;
      h *= del;
      if (Math.abs(del - 1.0) < 1e-15) break;
    }
    return 1.0 - Math.exp(-x + a * Math.log(x) - gln) * h;
  }

  function qgamma(p, shape, scale) {
    if (p <= 0) return 0.0;
    if (p >= 1) return Infinity;
    const z = qnorm(p);
    let x;
    if (shape > 0.2) {
      const t = 1.0 - 1.0 / (9.0 * shape) + z / (3.0 * Math.sqrt(shape));
      x = t > 0 ? shape * t * t * t : 0.5 * shape;
    } else {
      x = Math.pow(p * shape * Math.exp(lgamma(shape)), 1.0 / shape);
    }
    if (x <= 1e-15) x = 1e-15;
    const gln = lgamma(shape);
    let lo = 0.0, hi = Infinity;
    for (let it = 0; it < 60; it++) {
      const cdf = gammaincP(shape, x);
      const err = cdf - p;
      if (err < 0) lo = Math.max(lo, x);
      else hi = Math.min(hi, x);
      if (Math.abs(err) < 1e-15) break;
      const logPdf = (shape - 1.0) * Math.log(x) - x - gln;
      const pdf = Math.exp(logPdf);
      let next = pdf > 0 ? x - err / (pdf * (1.0 - 0.5 * err * ((shape - 1.0) / x - 1.0) / pdf)) : NaN;
      if (!Number.isFinite(next) || next <= lo || next >= hi) {
        next = Number.isFinite(hi) ? 0.5 * (lo + hi) : 2.0 * x;
      }
      if (Math.abs(next - x) <= 1e-14 * x) {
        x = next;
        break;
      }
      x = next;
    }
    return x * scale;
  }

  function betacf(a, b, x) {
    const MAXIT = 250;
    const EPS = 1e-15, FPMIN = 1e-30;
    const qab = a + b, qap = a + 1.0, qam = a - 1.0;
    let c = 1.0;
    let d = 1.0 - qab * x / qap;
    if (Math.abs(d) < FPMIN) d = FPMIN;
    d = 1.0 / d;
    let h = d;
    for (let m = 1; m <= MAXIT; m++) {
      const m2 = 2 * m;
      let aa = m * (b - m) * x / ((qam + m2) * (a + m2));
      d = 1.0 + aa * d;
      if (Math.abs(d) < FPMIN) d = FPMIN;
      c = 1.0 + aa / c;
      if (Math.abs(c) < FPMIN) c = FPMIN;
      d = 1.0 / d;
      h *= d * c;
      aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2));
      d = 1.0 + aa * d;
      if (Math.abs(d) < FPMIN) d = FPMIN;
      c = 1.0 + aa / c;
      if (Math.abs(c) < FPMIN) c = FPMIN;
      d = 1.0 / d;
      const del = d * c;
      h *= del;
      if (Math.abs(del - 1.0) < EPS) break;
    }
    return h;
  }

  function ibeta(x, a, b) {
    if (x <= 0) return 0.0;
    if (x >= 1) return 1.0;
    const bt = Math.exp(a * Math.log(x) + b * Math.log(1.0 - x) - lbeta(a, b));
    if (x < (a + 1.0) / (a + b + 2.0)) {
      return bt * betacf(a, b, x) / a;
    }
    return 1.0 - bt * betacf(b, a, 1.0 - x) / b;
  }

  function ptPos(t, df) {
    const x = df / (df + t * t);
    return 1.0 - 0.5 * ibeta(x, 0.5 * df, 0.5);
  }

  function qt(p, df) {
    if (p === 0.5) return 0.0;
    const neg = p < 0.5;
    const target = neg ? 1.0 - p : p;
    if (df === 1) {
      const v = Math.tan(Math.PI * (target - 0.5));
      return neg ? -v : v;
    }
    if (df === 2) {
      const v = (2.0 * target - 1.0) / Math.sqrt(2.0 * target * (1.0 - target));
      return neg ? -v : v;
    }
    const z = qnorm(target);
    let t = z + (z * z * z + z) / (4.0 * df);
    if (t <= 0) t = 1e-6;
    let lo = 0.0, hi = Math.max(20.0, 4.0 * t);
    while (ptPos(hi, df) < target) hi *= 2.0;
    const logConst = -0.5 * Math.log(df) - lbeta(0.5 * df, 0.5);
    for (let it = 0; it < 60; it++) {
      const cdf = ptPos(t, df);
      const err = cdf - target;
      if (err < 0) lo = Math.max(lo, t);
      else hi = Math.min(hi, t);
      if (Math.abs(err) < 1e-15) break;
      const pdf = Math.exp(logConst - 0.5 * (df + 1.0) * Math.log(1.0 + (t * t) / df));
      let next = pdf > 0 ? t - err / pdf : NaN;
      if (!Number.isFinite(next) || next <= lo || next >= hi) {
        next = 0.5 * (lo + hi);
      }
      if (Math.abs(next - t) <= 1e-14 * t) {
        t = next;
        break;
      }
      t = next;
    }
    return neg ? -t : t;
  }

  function medianCopy(arr) {
    const n = arr.length;
    if (n === 0) return NaN;
    const cp = Float64Array.from(arr);
    cp.sort();
    return (n % 2 === 1) ? cp[(n - 1) >> 1] : 0.5 * (cp[(n >> 1) - 1] + cp[n >> 1]);
  }

  function madR(arr, med) {
    const dev = new Float64Array(arr.length);
    for (let i = 0; i < arr.length; i++) dev[i] = Math.abs(arr[i] - med);
    return 1.4826 * medianCopy(dev);
  }

  /* -------------------- Phase 1: Global REML & 4D Quadrature -------------------- */

  function solveRemlGlobal(scale, scanBuf, scoreBuf, nInit, scoreFn, loglikFn) {
    let nPts = nInit;
    for (let it = 0; it < REML_MAX_DOUBLE && scoreBuf[nPts - 1] > 0.0; it++) {
      const nextT = 2.0 * scanBuf[nPts - 1];
      scanBuf[nPts] = nextT;
      scoreBuf[nPts] = scoreFn(nextT);
      nPts++;
    }
    const zeroCand = scoreBuf[0] <= 0.0;
    const brackets = [];
    for (let j = 0; j + 1 < nPts; j++) {
      if (scoreBuf[j] > 0.0 && scoreBuf[j + 1] <= 0.0) {
        brackets.push(j);
      }
    }
    if (brackets.length === 0) {
      return zeroCand ? 0.0 : scanBuf[nPts - 1];
    }
    const roots = [];
    for (let bIdx = 0; bIdx < brackets.length; bIdx++) {
      const idx = brackets[bIdx];
      let a = scanBuf[idx];
      let b = scanBuf[idx + 1];
      let fa = scoreBuf[idx];
      let fb = scoreBuf[idx + 1];
      let rootVal = b;
      if (fb < 0.0) {
        for (let it = 0; it < REML_MAX_ITER; it++) {
          let x = (a * fb - b * fa) / (fb - fa);
          const loAb = Math.min(a, b);
          const hiAb = Math.max(a, b);
          if (!Number.isFinite(x) || x < loAb || x > hiAb) {
            x = 0.5 * (a + b);
          }
          const fx = scoreFn(x);
          const same = (fx * fb > 0.0);
          if (!same) {
            a = b;
            fa = fb;
          } else {
            fa *= 0.5;
          }
          b = x;
          fb = fx;
          rootVal = x;
          if (fx === 0.0 || Math.abs(b - a) <= 1e-13 * Math.max(Math.abs(b), scale)) {
            break;
          }
        }
      }
      roots.push(rootVal);
    }
    if (!zeroCand && roots.length === 1) {
      return roots[0];
    }
    let best = 0.0;
    let bestLl = zeroCand ? loglikFn(0.0) : -Infinity;
    for (let i = 0; i < roots.length; i++) {
      const ll = loglikFn(roots[i]);
      if (ll > bestLl) {
        best = roots[i];
        bestLl = ll;
      }
    }
    return best;
  }

  function remlTau2Observed(yi, vi) {
    const k = yi.length;
    let wSum = 0.0, w2Sum = 0.0;
    for (let i = 0; i < k; i++) {
      const wi = 1.0 / vi[i];
      wSum += wi;
      w2Sum += wi * wi;
    }
    const c0 = wSum - w2Sum / wSum;
    const scale = (k - 1) / c0;

    const scoreFn = function (tau2) {
      let sw = 0.0, sw2 = 0.0, swy = 0.0;
      for (let i = 0; i < k; i++) {
        const wi = 1.0 / (vi[i] + tau2);
        sw += wi;
        sw2 += wi * wi;
        swy += wi * yi[i];
      }
      const mu = swy / sw;
      let ss2 = 0.0;
      for (let i = 0; i < k; i++) {
        const wi = 1.0 / (vi[i] + tau2);
        const d = yi[i] - mu;
        ss2 += (wi * wi) * (d * d);
      }
      return ss2 - (sw - sw2 / sw);
    };

    const loglikFn = function (tau2) {
      let sw = 0.0, swy = 0.0, sumLog = 0.0;
      for (let i = 0; i < k; i++) {
        const denom = vi[i] + tau2;
        const wi = 1.0 / denom;
        sw += wi;
        swy += wi * yi[i];
        sumLog += Math.log(denom);
      }
      const mu = swy / sw;
      let qRe = 0.0;
      for (let i = 0; i < k; i++) {
        const wi = 1.0 / (vi[i] + tau2);
        const d = yi[i] - mu;
        qRe += wi * (d * d);
      }
      return -0.5 * (sumLog + Math.log(sw) + qRe);
    };

    const scanBuf = new Float64Array(REML_MULTS.length + REML_MAX_DOUBLE);
    const scoreBuf = new Float64Array(REML_MULTS.length + REML_MAX_DOUBLE);
    for (let j = 0; j < REML_MULTS.length; j++) {
      scanBuf[j] = scale * REML_MULTS[j];
      scoreBuf[j] = scoreFn(scanBuf[j]);
    }
    return solveRemlGlobal(scale, scanBuf, scoreBuf, REML_MULTS.length, scoreFn, loglikFn);
  }

  function analyseMeta(opts) {
    const yi = Float64Array.from(opts.yi);
    const sei = Float64Array.from(opts.sei);
    const ni = opts.ni ? Float64Array.from(opts.ni) : null;
    const measure = opts.measure || "OR";
    const decisionThreshold = opts.decision_threshold !== undefined ? opts.decision_threshold : 0;
    const estimator = opts.estimator || "REML";
    const interval = opts.interval || "cochrane";
    const alpha = opts.alpha !== undefined ? opts.alpha : 0.05;
    const hksjTruncate = Boolean(opts.hksj_truncate);
    const piMethod = opts.pi_method || "revman";

    const k = yi.length;
    const vi = new Float64Array(k);
    let wSum = 0.0, w2Sum = 0.0, wySum = 0.0, nTotal = 0;
    for (let i = 0; i < k; i++) {
      vi[i] = sei[i] * sei[i];
      const wi = 1.0 / vi[i];
      wSum += wi;
      w2Sum += wi * wi;
      wySum += wi * yi[i];
      if (ni) nTotal += ni[i];
    }
    const yFixed = wySum / wSum;
    let q = 0.0;
    for (let i = 0; i < k; i++) {
      const d = yi[i] - yFixed;
      q += (d * d) / vi[i];
    }
    const c0 = wSum - w2Sum / wSum;
    const tau2Dl = Math.max(0.0, (q - (k - 1)) / c0);
    const tau2 = estimator === "REML" ? remlTau2Observed(yi, vi) : tau2Dl;

    let swRe = 0.0, swyRe = 0.0;
    for (let i = 0; i < k; i++) {
      const wre = 1.0 / (vi[i] + tau2);
      swRe += wre;
      swyRe += wre * yi[i];
    }
    const est = swyRe / swRe;
    const seWald = Math.sqrt(1.0 / swRe);

    let ssRe = 0.0;
    for (let i = 0; i < k; i++) {
      const wre = 1.0 / (vi[i] + tau2);
      const d = yi[i] - est;
      ssRe += wre * (d * d);
    }
    const qHksj = ssRe / (k - 1);
    const qEff = hksjTruncate ? Math.max(1.0, qHksj) : qHksj;
    const seHksj = Math.sqrt(qEff / swRe);

    const intervalCode = interval === "wald" ? 0 : (interval === "hksj" ? 1 : 2);
    const usesHksj = (intervalCode === 1) || (intervalCode === 2 && k > 2 && tau2 > 0.0);
    const zCrit = qnorm(1.0 - alpha / 2.0);
    const tCrit = qt(1.0 - alpha / 2.0, k - 1);
    const crit = usesHksj ? tCrit : zCrit;
    const seActive = usesHksj ? seHksj : seWald;
    const half = crit * seActive;
    const ciLo = est - half;
    const ciHi = est + half;

    let piLo = NaN, piHi = NaN;
    if (piMethod === "revman") {
      const piHalf = crit * Math.sqrt(tau2 + seActive * seActive);
      piLo = est - piHalf;
      piHi = est + piHalf;
    } else if (k >= 3) {
      const tPi = qt(1.0 - alpha / 2.0, k - 2);
      const piHalf = tPi * Math.sqrt(tau2 + seActive * seActive);
      piLo = est - piHalf;
      piHi = est + piHalf;
    }

    const i2 = q > 0.0 ? Math.max(0.0, (q - (k - 1)) / q) : 0.0;
    const excludesThreshold = (ciLo > decisionThreshold) || (ciHi < decisionThreshold);
    const piExcludesThreshold = Number.isNaN(piLo) ? null : ((piLo > decisionThreshold) || (piHi < decisionThreshold));

    return {
      k,
      n_total: ni ? nTotal : null,
      measure,
      estimator,
      interval,
      interval_used: usesHksj ? "hksj" : "wald",
      pi_method: piMethod,
      alpha,
      hksj_truncate: hksjTruncate,
      decision_threshold: decisionThreshold,
      estimate: est,
      se: seActive,
      se_wald: seWald,
      se_hksj: seHksj,
      ci_lo: ciLo,
      ci_hi: ciHi,
      tau2,
      q,
      i2,
      q_hksj: qHksj,
      pi_lo: piLo,
      pi_hi: piHi,
      excludes_threshold: excludesThreshold,
      pi_excludes_threshold: piExcludesThreshold,
      studies: { yi: Array.from(yi), sei: Array.from(sei), vi: Array.from(vi), ni: ni ? Array.from(ni) : null }
    };
  }

  function projectUpdate(opts) {
    const base = opts.baseline || analyseMeta(opts);
    const yi = Float64Array.from(base.studies.yi);
    const vi = Float64Array.from(base.studies.vi);
    const ni = Float64Array.from(base.studies.ni);
    const rawNNew = opts.n_new === undefined || opts.n_new === null
      ? []
      : (typeof opts.n_new === "number" ? [opts.n_new] : Array.from(opts.n_new));
    const nNewArr = rawNNew.filter(x => Number.isFinite(x) && x >= 2);
    const nNew = Float64Array.from(nNewArr);
    const measure = base.measure;
    const outcome = opts.outcome || (BINARY_MEASURES.has(measure) ? "binary" : "other");
    const priors = opts.priors || PRIORS[outcome];
    const estimatorCode = base.estimator === "REML" ? 1 : 0;
    const intervalCode = base.interval === "wald" ? 0 : (base.interval === "hksj" ? 1 : 2);
    const piMode = base.pi_method === "revman" ? 0 : 1;
    const alpha = base.alpha;
    const hksjTruncate = base.hksj_truncate;
    const decisionThreshold = base.decision_threshold;

    const k = yi.length;
    const m = nNew.length;
    let nPrev = 0, nNewTotal = 0;
    for (let i = 0; i < k; i++) nPrev += ni[i];
    for (let j = 0; j < m; j++) nNewTotal += nNew[j];

    if (m === 0) {
      return {
        baseline: base,
        n_nodes: 1,
        weight: Float64Array.of(1),
        raw_weight: Float64Array.of(1),
        estimate: Float64Array.of(base.estimate),
        se: Float64Array.of(base.se),
        ci_lo: Float64Array.of(base.ci_lo),
        ci_hi: Float64Array.of(base.ci_hi),
        tau2: Float64Array.of(base.tau2),
        q: Float64Array.of(base.q),
        i2: Float64Array.of(base.i2),
        pi_lo: Float64Array.of(base.pi_lo),
        pi_hi: Float64Array.of(base.pi_hi),
        new_weight_share: Float64Array.of(0),
        tail_mass_trimmed: 0,
        p_ci_change: 0,
        p_pi_change: 0,
        k_prev: k, k_new: 0, n_prev: nPrev, n_new_total: 0,
        outcome
      };
    }

    const K = k + m;
    let wSum = 0.0, w2Sum = 0.0, w3Sum = 0.0, wySum = 0.0;
    for (let i = 0; i < k; i++) {
      const wi = 1.0 / vi[i];
      wSum += wi;
      w2Sum += wi * wi;
      w3Sum += wi * wi * wi;
      wySum += wi * yi[i];
    }
    const yFixed = wySum / wSum;
    let q = 0.0;
    for (let i = 0; i < k; i++) {
      const d = yi[i] - yFixed;
      q += (d * d) / vi[i];
    }
    const c0 = wSum - w2Sum / wSum;

    const nRho = 30, nCentre = 81, nTail = 20, nYb = 101, nQGrid = 5;
    const uNode = [-Math.sqrt(3.0), 0.0, Math.sqrt(3.0)];
    const uWeight = [1.0 / 6.0, 4.0 / 6.0, 1.0 / 6.0];

    const s2Typical = (k - 1) / c0;
    const tau2Grid = new Float64Array(nRho);
    const wRho = new Float64Array(nRho);
    const qFloored = Math.max(q, 1e-6);
    const cQuad = w2Sum - 2.0 * w3Sum / wSum + (w2Sum * w2Sum) / (wSum * wSum);
    let wRhoSum = 0.0;
    for (let r = 0; r < nRho; r++) {
      const rho = ((r + 1) - 0.5) / nRho * 0.999;
      const t2 = s2Typical * rho / (1.0 - rho);
      tau2Grid[r] = t2;
      const qMean = (k - 1) + c0 * t2;
      const qVar = 2.0 * (k - 1) + 4.0 * c0 * t2 + 2.0 * cQuad * (t2 * t2);
      const shape = (qMean * qMean) / qVar;
      const scaleG = qVar / qMean;
      wRho[r] = dgamma(qFloored, shape, scaleG) * dbeta(rho, priors.i2_beta[0], priors.i2_beta[1]);
      wRhoSum += wRho[r];
    }
    for (let r = 0; r < nRho; r++) wRho[r] /= wRhoSum;

    const mixP = priors.snr_mix.p;
    const mixS2 = priors.snr_mix.s2;
    const nMix = mixP.length;
    const shrink = new Float64Array(nMix);
    const sdPrior = new Float64Array(nMix);
    for (let j = 0; j < nMix; j++) {
      shrink[j] = mixS2[j] / (mixS2[j] + 1.0);
      sdPrior[j] = Math.sqrt(mixS2[j] + 1.0);
    }
    const discShare = priors.discordant[0];
    const discScale = priors.discordant[1];

    const logUnit = new Float64Array(k);
    for (let i = 0; i < k; i++) logUnit[i] = Math.log(ni[i] * vi[i]);
    const medLu = medianCopy(logUnit);
    let unitSd = madR(logUnit, medLu) / Math.sqrt(m);
    if (!Number.isFinite(unitSd)) unitSd = 0.0;

    const centreNodes = new Float64Array(nCentre);
    const tailNodes = new Float64Array(nTail);
    for (let i = 0; i < nCentre; i++) centreNodes[i] = qnorm(((i + 1) - 0.5) / nCentre);
    for (let i = 0; i < nTail; i++) tailNodes[i] = ((i + 1) - 0.5) / nTail;

    const zCrit = qnorm(1.0 - alpha / 2.0);
    const tCrit = qt(1.0 - alpha / 2.0, K - 1);
    const tPiHts = K >= 3 ? qt(1.0 - alpha / 2.0, K - 2) : NaN;
    const classic = (estimatorCode === 0 && intervalCode === 0 && !hksjTruncate);

    const nScan0 = REML_MULTS.length;
    const vNew = new Float64Array(m);
    const wf = new Float64Array(m);
    const dev = new Float64Array(m);
    const pw = new Float64Array(nMix);
    const meanJ = new Float64Array(nMix);
    const sdJ = new Float64Array(nMix);
    const yb = new Float64Array(nYb);
    const edges = new Float64Array(nYb + 1);
    const cdf = new Float64Array(nYb + 1);
    const wy = new Float64Array(nYb);
    const qNewArr = new Float64Array(m === 1 ? 1 : nQGrid);
    const wqArr = new Float64Array(m === 1 ? 1 : nQGrid);

    const scanT0 = new Float64Array(nScan0);
    const bwScan = new Float64Array(nScan0 * k);
    const bwyScan = new Float64Array(nScan0);
    const newWScan = new Float64Array(nScan0);
    const newW2Scan = new Float64Array(nScan0);
    const wTotScan = new Float64Array(nScan0);
    const cTotScan = new Float64Array(nScan0);
    const rat2Scan = new Float64Array(nScan0);
    const scanBuf = new Float64Array(nScan0 + REML_MAX_DOUBLE);
    const scoreBuf = new Float64Array(nScan0 + REML_MAX_DOUBLE);

    const nUActive = unitSd === 0.0 ? 1 : 3;
    const nQActive = m === 1 ? 1 : nQGrid;
    const totalNodes = nUActive * nRho * nQActive * nYb;

    const outRawWt = new Float64Array(totalNodes);
    const outEst = new Float64Array(totalNodes);
    const outSe = new Float64Array(totalNodes);
    const outCiLo = new Float64Array(totalNodes);
    const outCiHi = new Float64Array(totalNodes);
    const outTau2 = new Float64Array(totalNodes);
    const outQ = new Float64Array(totalNodes);
    const outI2 = new Float64Array(totalNodes);
    const outPiLo = new Float64Array(totalNodes);
    const outPiHi = new Float64Array(totalNodes);
    const outWShare = new Float64Array(totalNodes);

    let cursor = 0;
    let rawWeightSum = 0.0;

    for (let a = 0; a < 3; a++) {
      if (unitSd === 0.0 && a !== 1) continue;
      const uWt = unitSd === 0.0 ? 1.0 : uWeight[a];
      const uVal = Math.exp(medLu + unitSd * uNode[a]);

      let wfSum = 0.0, wf2 = 0.0, wf3 = 0.0;
      for (let j = 0; j < m; j++) {
        vNew[j] = uVal / nNew[j];
        wf[j] = 1.0 / vNew[j];
        wfSum += wf[j];
        wf2 += wf[j] * wf[j];
        wf3 += wf[j] * wf[j] * wf[j];
      }
      const cNew = wfSum - wf2 / wfSum;
      const wAll = wSum + wfSum;
      const cAll = wAll - (w2Sum + wf2) / wAll;
      const between = wSum * wfSum / wAll;
      const scaleUpd = (K - 1) / cAll;

      for (let r = 0; r < nRho; r++) {
        const outerWt = uWt * wRho[r];
        const tau2 = tau2Grid[r];

        let swTrue = 0.0, swyTrue = 0.0;
        for (let i = 0; i < k; i++) {
          const wtI = 1.0 / (vi[i] + tau2);
          swTrue += wtI;
          swyTrue += wtI * yi[i];
        }
        const var0 = 1.0 / swTrue;
        const y0 = swyTrue * var0;
        const z0 = y0 / Math.sqrt(var0);

        let pwSum = 0.0;
        for (let j = 0; j < nMix; j++) {
          pw[j] = mixP[j] * dnorm(z0, 0.0, sdPrior[j]);
          pwSum += pw[j];
        }
        let meanBar = 0.0, maxSd = 0.0, lo = Infinity, hi = -Infinity;
        for (let j = 0; j < nMix; j++) {
          pw[j] /= pwSum;
          meanJ[j] = y0 * shrink[j];
          sdJ[j] = Math.sqrt(var0 * shrink[j] + 1.0 / wfSum + tau2 * wf2 / (wfSum * wfSum));
          meanBar += meanJ[j];
          if (sdJ[j] > maxSd) maxSd = sdJ[j];
          lo = Math.min(lo, meanJ[j] - 4.0 * discScale * sdJ[j]);
          hi = Math.max(hi, meanJ[j] + 4.0 * discScale * sdJ[j]);
        }
        meanBar /= nMix;

        for (let i = 0; i < nCentre; i++) yb[i] = meanBar + centreNodes[i] * maxSd;
        for (let i = 0; i < nTail; i++) yb[nCentre + i] = lo + tailNodes[i] * (hi - lo);
        yb.sort();

        edges[0] = yb[0] - 0.5 * (yb[1] - yb[0]);
        for (let i = 1; i < nYb; i++) edges[i] = 0.5 * (yb[i - 1] + yb[i]);
        edges[nYb] = yb[nYb - 1] + 0.5 * (yb[nYb - 1] - yb[nYb - 2]);

        for (let i = 0; i <= nYb; i++) {
          const uEdge = edges[i];
          let cVal = 0.0;
          for (let j = 0; j < nMix; j++) {
            cVal += pw[j] * ((1.0 - discShare) * pnorm(uEdge, meanJ[j], sdJ[j]) +
                             discShare * pnorm(uEdge, meanJ[j], discScale * sdJ[j]));
          }
          cdf[i] = cVal;
        }
        for (let i = 0; i < nYb; i++) wy[i] = cdf[i + 1] - cdf[i];

        let devSum = 1.0;
        if (m === 1) {
          qNewArr[0] = 0.0;
          wqArr[0] = 1.0;
          dev[0] = 0.0;
        } else {
          const eQ = (m - 1) + cNew * tau2;
          const cNewQuad = wf2 - 2.0 * wf3 / wfSum + (wf2 * wf2) / (wfSum * wfSum);
          const vQ = 2.0 * (m - 1) + 4.0 * cNew * tau2 + 2.0 * cNewQuad * (tau2 * tau2);
          const shapeQ = (eQ * eQ) / vQ;
          const scaleQ = vQ / eQ;
          for (let qi = 0; qi < nQGrid; qi++) {
            qNewArr[qi] = qgamma(((qi + 1) - 0.5) / nQGrid, shapeQ, scaleQ);
            wqArr[qi] = 1.0 / nQGrid;
          }
          let wf2S = 0.0;
          for (let j = 0; j < m; j++) wf2S += (wf[j] * wf[j]) * (vNew[j] + tau2);
          const term3 = wf2S / (wfSum * wfSum);
          devSum = 0.0;
          for (let j = 0; j < m; j++) {
            const sJ = vNew[j] + tau2;
            dev[j] = sJ * (1.0 - 2.0 * wf[j] / wfSum) + term3;
            devSum += wf[j] * dev[j];
          }
        }

        if (estimatorCode === 1) {
          for (let s = 0; s < nScan0; s++) {
            const tS = scaleUpd * REML_MULTS[s];
            scanT0[s] = tS;
            let swB = 0.0, sw2B = 0.0, swyB = 0.0;
            const rowOff = s * k;
            for (let i = 0; i < k; i++) {
              const wi = 1.0 / (vi[i] + tS);
              bwScan[rowOff + i] = wi;
              swB += wi;
              sw2B += wi * wi;
              swyB += wi * yi[i];
            }
            let nw = 0.0, nw2 = 0.0, nw2Dev = 0.0;
            for (let j = 0; j < m; j++) {
              const wnj = 1.0 / (vNew[j] + tS);
              nw += wnj;
              const wnj2 = wnj * wnj;
              nw2 += wnj2;
              if (m > 1) nw2Dev += wnj2 * dev[j];
            }
            bwyScan[s] = swyB;
            newWScan[s] = nw;
            newW2Scan[s] = nw2;
            const wtS = swB + nw;
            wTotScan[s] = wtS;
            cTotScan[s] = wtS - (sw2B + nw2) / wtS;
            rat2Scan[s] = m > 1 ? (nw2Dev / devSum) : 0.0;
          }
        }

        for (let qi = 0; qi < nQActive; qi++) {
          const qVal = qNewArr[qi];
          const wqVal = wqArr[qi];

          for (let yiIdx = 0; yiIdx < nYb; yiIdx++) {
            const ybVal = yb[yiIdx];
            const nodeWt = outerWt * wy[yiIdx] * wqVal;
            const dFixed = ybVal - yFixed;
            const qUpd = q + between * (dFixed * dFixed) + qVal;
            const i2Upd = qUpd > 0.0 ? Math.max(0.0, (qUpd - (K - 1)) / qUpd) : 0.0;

            let tau2Upd = Math.max(0.0, (qUpd - (K - 1)) / cAll);
            if (!classic && estimatorCode === 1) {
              for (let s = 0; s < nScan0; s++) {
                scanBuf[s] = scanT0[s];
                const estS = (bwyScan[s] + newWScan[s] * ybVal) / wTotScan[s];
                const rowOff = s * k;
                let ss2B = 0.0;
                for (let i = 0; i < k; i++) {
                  const d = yi[i] - estS;
                  const wi = bwScan[rowOff + i];
                  ss2B += (wi * wi) * (d * d);
                }
                const dn = ybVal - estS;
                scoreBuf[s] = ss2B + qVal * rat2Scan[s] + newW2Scan[s] * (dn * dn) - cTotScan[s];
              }

              const nodeScore = function (t2) {
                let swB = 0.0, sw2B = 0.0, swyB = 0.0;
                for (let i = 0; i < k; i++) {
                  const wi = 1.0 / (vi[i] + t2);
                  swB += wi;
                  sw2B += wi * wi;
                  swyB += wi * yi[i];
                }
                let nw = 0.0, nw2 = 0.0, nw2Dev = 0.0;
                for (let j = 0; j < m; j++) {
                  const wnj = 1.0 / (vNew[j] + t2);
                  nw += wnj;
                  const wnj2 = wnj * wnj;
                  nw2 += wnj2;
                  if (m > 1) nw2Dev += wnj2 * dev[j];
                }
                const wt = swB + nw;
                const est = (swyB + nw * ybVal) / wt;
                let ss2B = 0.0;
                for (let i = 0; i < k; i++) {
                  const wi = 1.0 / (vi[i] + t2);
                  const d = yi[i] - est;
                  ss2B += (wi * wi) * (d * d);
                }
                const dn = ybVal - est;
                const rat2 = m > 1 ? (nw2Dev / devSum) : 0.0;
                return ss2B + qVal * rat2 + nw2 * (dn * dn) - (wt - (sw2B + nw2) / wt);
              };

              const nodeLoglik = function (t2) {
                let swB = 0.0, swyB = 0.0, logB = 0.0;
                for (let i = 0; i < k; i++) {
                  const wi = 1.0 / (vi[i] + t2);
                  swB += wi;
                  swyB += wi * yi[i];
                  logB += Math.log(wi);
                }
                let nw = 0.0, logN = 0.0, nwDev = 0.0;
                for (let j = 0; j < m; j++) {
                  const wnj = 1.0 / (vNew[j] + t2);
                  nw += wnj;
                  logN += Math.log(wnj);
                  if (m > 1) nwDev += wnj * dev[j];
                }
                const wt = swB + nw;
                const est = (swyB + nw * ybVal) / wt;
                let ss1B = 0.0;
                for (let i = 0; i < k; i++) {
                  const wi = 1.0 / (vi[i] + t2);
                  const d = yi[i] - est;
                  ss1B += wi * (d * d);
                }
                const dn = ybVal - est;
                const rat1 = m > 1 ? (nwDev / devSum) : 0.0;
                return 0.5 * (logB + logN - Math.log(wt) - ss1B - qVal * rat1 - nw * (dn * dn));
              };

              tau2Upd = solveRemlGlobal(scaleUpd, scanBuf, scoreBuf, nScan0, nodeScore, nodeLoglik);
            }

            let swB = 0.0, swyB = 0.0;
            for (let i = 0; i < k; i++) {
              const wi = 1.0 / (vi[i] + tau2Upd);
              swB += wi;
              swyB += wi * yi[i];
            }
            let nw = 0.0, nwDev = 0.0;
            for (let j = 0; j < m; j++) {
              const wnj = 1.0 / (vNew[j] + tau2Upd);
              nw += wnj;
              if (m > 1) nwDev += wnj * dev[j];
            }
            const wTot = swB + nw;
            const estUpd = (swyB + nw * ybVal) / wTot;
            const seWald = 1.0 / Math.sqrt(wTot);

            const useHksj = !classic && ((intervalCode === 1) || (intervalCode === 2 && K > 2 && tau2Upd > 0.0));
            let seActive = seWald;
            let crit = zCrit;
            if (!classic && intervalCode !== 0 && useHksj) {
              let ssB = 0.0;
              for (let i = 0; i < k; i++) {
                const wi = 1.0 / (vi[i] + tau2Upd);
                const d = yi[i] - estUpd;
                ssB += wi * (d * d);
              }
              const dn = ybVal - estUpd;
              const rat1 = m > 1 ? (nwDev / devSum) : 0.0;
              const ss = ssB + qVal * rat1 + nw * (dn * dn);
              const qHk = ss / (K - 1);
              const qEff = hksjTruncate ? Math.max(1.0, qHk) : qHk;
              seActive = Math.sqrt(qEff / wTot);
              crit = tCrit;
            }

            const half = crit * seActive;
            let piLo = NaN, piHi = NaN;
            if (piMode === 0) {
              const piHalf = crit * Math.sqrt(tau2Upd + seActive * seActive);
              piLo = estUpd - piHalf;
              piHi = estUpd + piHalf;
            } else if (K >= 3) {
              const piHalf = tPiHts * Math.sqrt(tau2Upd + seActive * seActive);
              piLo = estUpd - piHalf;
              piHi = estUpd + piHalf;
            }

            outRawWt[cursor] = nodeWt;
            outEst[cursor] = estUpd;
            outSe[cursor] = seActive;
            outCiLo[cursor] = estUpd - half;
            outCiHi[cursor] = estUpd + half;
            outTau2[cursor] = tau2Upd;
            outQ[cursor] = qUpd;
            outI2[cursor] = i2Upd;
            outPiLo[cursor] = piLo;
            outPiHi[cursor] = piHi;
            outWShare[cursor] = nw / wTot;
            rawWeightSum += nodeWt;
            cursor++;
          }
        }
      }
    }

    const outWt = new Float64Array(totalNodes);
    let pCi = 0.0, pPi = 0.0;
    const baseExclCi = base.excludes_threshold;
    const baseExclPi = base.pi_excludes_threshold;
    let anyPiNa = baseExclPi === null;

    for (let idx = 0; idx < totalNodes; idx++) {
      outWt[idx] = outRawWt[idx] / rawWeightSum;
      const exclCi = (outCiLo[idx] > decisionThreshold) || (outCiHi[idx] < decisionThreshold);
      if (exclCi !== baseExclCi) pCi += outRawWt[idx];
      if (!anyPiNa) {
        if (Number.isNaN(outPiLo[idx])) anyPiNa = true;
        else {
          const exclPi = (outPiLo[idx] > decisionThreshold) || (outPiHi[idx] < decisionThreshold);
          if (exclPi !== baseExclPi) pPi += outRawWt[idx];
        }
      }
    }

    return {
      baseline: base,
      n_nodes: totalNodes,
      weight: outWt,
      raw_weight: outRawWt,
      estimate: outEst,
      se: outSe,
      ci_lo: outCiLo,
      ci_hi: outCiHi,
      tau2: outTau2,
      q: outQ,
      i2: outI2,
      pi_lo: outPiLo,
      pi_hi: outPiHi,
      new_weight_share: outWShare,
      tail_mass_trimmed: Math.max(0.0, 1.0 - rawWeightSum),
      p_ci_change: Math.min(1.0, Math.max(0.0, pCi)),
      p_pi_change: anyPiNa ? null : Math.min(1.0, Math.max(0.0, pPi)),
      k_prev: k, k_new: m, n_prev: nPrev, n_new_total: nNewTotal,
      outcome
    };
  }

  /* -------------------- Phase 2: GRADE & Santesso Engine -------------------- */

  function computeOis(outcomeType, baselineRisk, rrr, midSdRatio, alpha, power, defaultCont) {
    const zA = qnorm(1.0 - alpha / 2.0);
    const zB = qnorm(power);
    if (outcomeType === "continuous") {
      if (midSdRatio === null || midSdRatio === undefined) return defaultCont;
      return Math.ceil(4.0 * Math.pow(zA + zB, 2) / (midSdRatio * midSdRatio));
    }
    if (baselineRisk === null || baselineRisk === undefined || Number.isNaN(baselineRisk)) {
      return NaN;
    }
    const p0 = baselineRisk;
    const p1 = Math.max(1e-8, Math.min(1.0 - 1e-8, p0 * (1.0 - rrr)));
    const pBar = 0.5 * (p0 + p1);
    const num = Math.pow(
      zA * Math.sqrt(2.0 * pBar * (1.0 - pBar)) +
      zB * Math.sqrt(p0 * (1.0 - p0) + p1 * (1.0 - p1)),
      2
    );
    return Math.ceil(2.0 * (num / Math.pow(p0 - p1, 2)));
  }

  function transformScalar(x, measure, p0) {
    if (Number.isNaN(x)) return NaN;
    if (p0 !== null && p0 !== undefined && !Number.isNaN(p0) &&
        (measure === "RR" || measure === "OR" || measure === "HR" || measure === "IRR")) {
      const r = Math.exp(x);
      if (measure === "RR" || measure === "IRR") return Math.min(1.0, p0 * r) - p0;
      if (measure === "OR") return (r * p0) / (1.0 - p0 + r * p0) - p0;
      if (measure === "HR") return (1.0 - Math.pow(1.0 - p0, r)) - p0;
    }
    return x;
  }

  // R round-to-even (IEC 60559)
  function roundEven(x) {
    const fl = Math.floor(x);
    const diff = x - fl;
    if (Math.abs(diff - 0.5) < 1e-12) {
      return (fl % 2 === 0) ? fl : fl + 1;
    }
    return Math.round(x);
  }

  function santessoKey(certainty, magnitude, direction) {
    if (certainty === "very_low") return "very_low:uncertain";
    const eff = (magnitude === "trivial" || direction === "trivial")
      ? "trivial"
      : (magnitude + "_" + direction);
    return certainty + ":" + eff;
  }

  function formatSantessoStatement(cert, mag, dir, intervention, outcomeLabel, lang) {
    const es = lang === "es";
    const intv = intervention || (es ? "La intervención" : "The intervention");
    const outc = outcomeLabel || (es ? "el desenlace" : "the outcome");
    if (cert === "very_low") {
      return es
        ? `La evidencia es muy incierta sobre el efecto de ${intv} en ${outc}.`
        : `The evidence is very uncertain about the effect of ${intv} on ${outc}.`;
    }
    if (mag === "trivial" || dir === "trivial") {
      if (cert === "high") return es ? `${intv} produce poca o ninguna diferencia en ${outc}.` : `${intv} results in little to no difference in ${outc}.`;
      if (cert === "moderate") return es ? `${intv} probablemente produce poca o ninguna diferencia en ${outc}.` : `${intv} probably results in little to no difference in ${outc}.`;
      return es ? `${intv} puede producir poca o ninguna diferencia en ${outc}.` : `${intv} may result in little to no difference in ${outc}.`;
    }
    if (!es) {
      const nounDir = dir === "decrease" ? "reduction" : "increase";
      const verbHigh = dir === "decrease" ? "reduces" : "increases";
      const verbInf = dir === "decrease" ? "reduce" : "increase";
      if (cert === "high") {
        if (mag === "large") return `${intv} results in a large ${nounDir} in ${outc}.`;
        if (mag === "moderate") return `${intv} ${verbHigh} ${outc}.`;
        return `${intv} ${verbHigh} ${outc} slightly.`;
      }
      if (cert === "moderate") {
        if (mag === "large") return `${intv} probably results in a large ${nounDir} in ${outc}.`;
        if (mag === "moderate") return `${intv} probably ${verbHigh} ${outc}.`;
        return `${intv} probably ${verbHigh} ${outc} slightly.`;
      }
      if (mag === "large") return `${intv} may result in a large ${nounDir} in ${outc}.`;
      if (mag === "moderate") return `${intv} may ${verbInf} ${outc}.`;
      return `${intv} may ${verbInf} ${outc} slightly.`;
    }
    const artNoun = dir === "decrease" ? "una gran reducción" : "un gran aumento";
    const verbPres = dir === "decrease" ? "reduce" : "aumenta";
    const verbInf = dir === "decrease" ? "reducir" : "aumentar";
    if (cert === "high") {
      if (mag === "large") return `${intv} produce ${artNoun} en ${outc}.`;
      if (mag === "moderate") return `${intv} ${verbPres} ${outc}.`;
      return `${intv} ${verbPres} ligeramente ${outc}.`;
    }
    if (cert === "moderate") {
      if (mag === "large") return `${intv} probablemente produce ${artNoun} en ${outc}.`;
      if (mag === "moderate") return `${intv} probablemente ${verbPres} ${outc}.`;
      return `${intv} probablemente ${verbPres} ligeramente ${outc}.`;
    }
    if (mag === "large") return `${intv} puede producir ${artNoun} en ${outc}.`;
    if (mag === "moderate") return `${intv} puede ${verbInf} ${outc}.`;
    return `${intv} puede ${verbInf} ligeramente ${outc}.`;
  }

  function normalizeProfile(prof) {
    const cert = prof.certainty || "high";
    const startCert = prof.start_certainty || "high";
    const rob = prof.risk_of_bias || 0;
    const inc = prof.inconsistency || 0;
    const ind = prof.indirectness || 0;
    const imp = prof.imprecision || 0;
    const pub = prof.publication_bias || 0;
    return {
      certainty: cert,
      tier_index: GRADE_TIERS.indexOf(cert) + 1,
      start_certainty: startCert,
      start_index: GRADE_TIERS.indexOf(startCert) + 1,
      domains: { risk_of_bias: rob, inconsistency: inc, indirectness: ind, imprecision: imp, publication_bias: pub },
      fixed_penalty: ind + pub,
      mid_lower: prof.mid_lower !== undefined ? prof.mid_lower : null,
      mid_upper: prof.mid_upper !== undefined ? prof.mid_upper : null,
      magnitude_moderate: prof.magnitude_moderate !== undefined ? prof.magnitude_moderate : null,
      magnitude_large: prof.magnitude_large !== undefined ? prof.magnitude_large : null,
      equivalence_margin: prof.equivalence_margin !== undefined ? prof.equivalence_margin : null,
      ois: prof.ois !== undefined ? prof.ois : null,
      baseline_risk: prof.baseline_risk !== undefined ? prof.baseline_risk : null,
      desirable_direction: prof.desirable_direction || "lower"
    };
  }

  function evaluateGradeStates(estVec, ciLoVec, ciHiVec, piLoVec, piHiVec, i2Vec, nTotVal, wShareVec, measure, profile, rules, target, robMode) {
    const n = estVec.length;
    const p0 = profile.baseline_risk;
    const isRatio = RATIO_MEASURES.has(measure);
    const hasAbsRd = (measure === "RD") || (p0 !== null && !Number.isNaN(p0) && (measure === "RR" || measure === "OR" || measure === "HR" || measure === "IRR"));
    const sDir = profile.desirable_direction === "higher" ? 1.0 : -1.0;

    const hasExplicitMid = profile.mid_lower !== null && profile.mid_upper !== null;
    let useMid = target === "auto" ? (hasExplicitMid || hasAbsRd || measure === "SMD") : (target === "mid");

    const mult = rules.magnitude_mid_multipliers;
    const rfb = rules.magnitude_ratio_fallback;
    const hasUserMag = hasExplicitMid && profile.magnitude_moderate !== null && profile.magnitude_large !== null;

    let tBen, tHarm, modBen, modHarm, lgBen, lgHarm, magSource;
    if (hasExplicitMid) {
      if (profile.desirable_direction === "lower") {
        tBen = Math.abs(profile.mid_lower);
        tHarm = Math.abs(profile.mid_upper);
      } else {
        tBen = Math.abs(profile.mid_upper);
        tHarm = Math.abs(profile.mid_lower);
      }
      if (hasUserMag) {
        modBen = modHarm = profile.magnitude_moderate;
        lgBen = lgHarm = profile.magnitude_large;
        magSource = "user";
      } else {
        modBen = mult.moderate * tBen; modHarm = mult.moderate * tHarm;
        lgBen = mult.large * tBen; lgHarm = mult.large * tHarm;
        magSource = "default_mid_multipliers";
      }
    } else if (hasAbsRd) {
      tBen = tHarm = rules.magnitude_rd.small;
      modBen = modHarm = rules.magnitude_rd.moderate;
      lgBen = lgHarm = rules.magnitude_rd.large;
      magSource = "default_rd_table";
    } else if (measure === "SMD") {
      tBen = tHarm = rules.magnitude_smd.small;
      modBen = modHarm = rules.magnitude_smd.moderate;
      lgBen = lgHarm = rules.magnitude_smd.large;
      magSource = "default_smd_table";
    } else if (isRatio) {
      tBen = tHarm = Math.abs(Math.log(rfb.mid_rr));
      modBen = modHarm = Math.abs(Math.log(rules.imprecision.large_effect_rr));
      lgBen = lgHarm = Math.abs(Math.log(rfb.large_rr));
      magSource = "default_ratio_fallback";
    } else {
      if (useMid && !hasExplicitMid) useMid = false;
      tBen = tHarm = 0.0;
      modBen = modHarm = Infinity;
      lgBen = lgHarm = Infinity;
      magSource = "none";
    }
    if (!useMid) {
      magSource = isRatio ? "default_ratio_fallback" : "null_target_fixed";
    }

    const eqMargin = profile.equivalence_margin;
    const oisReq = (profile.ois !== null && !Number.isNaN(profile.ois))
      ? profile.ois
      : ((measure === "RR" || measure === "OR" || measure === "HR" || measure === "IRR" || measure === "RD")
          ? computeOis("binary", p0, rules.imprecision.ois_rrr, null, rules.imprecision.ois_alpha, rules.imprecision.ois_power, 800)
          : computeOis("continuous", null, 0.25, null, rules.imprecision.ois_alpha, rules.imprecision.ois_power, rules.imprecision.continuous_default_ois));

    const tierIdx = new Int32Array(n);
    const certArr = new Array(n);
    const magArr = new Array(n);
    const dirArr = new Array(n);
    const zoneArr = new Array(n);
    const keyArr = new Array(n);
    const impArr = new Int32Array(n);
    const incArr = new Int32Array(n);
    const impReasonArr = new Array(n);
    const incReasonArr = new Array(n);
    const midPosCode = new Int32Array(n);

    const logLargeRr = Math.abs(Math.log(rules.imprecision.large_effect_rr));
    const logRfbLarge = Math.abs(Math.log(rfb.large_rr));
    const limRatio = measure === "OR" ? rules.imprecision.or_ci_ratio_two_levels : rules.imprecision.rr_ci_ratio_two_levels;
    const frac2 = rules.imprecision.continuous_ois_two_levels_fraction;
    const maxImpDown = rules.imprecision.max_downgrade;
    const maxIncDown = rules.inconsistency.max_downgrade;
    const maxStatDown = rules.inconsistency.max_combined_stat_downgrade;
    const baseRob = profile.domains.risk_of_bias;

    for (let i = 0; i < n; i++) {
      const dEst = transformScalar(estVec[i], measure, p0);
      const dCiA = transformScalar(ciLoVec[i], measure, p0);
      const dCiB = transformScalar(ciHiVec[i], measure, p0);
      const dPiA = Number.isNaN(piLoVec[i]) ? NaN : transformScalar(piLoVec[i], measure, p0);
      const dPiB = Number.isNaN(piHiVec[i]) ? NaN : transformScalar(piHiVec[i], measure, p0);

      const uEst = sDir * dEst;
      const uCiLo = Math.min(sDir * dCiA, sDir * dCiB);
      const uCiHi = Math.max(sDir * dCiA, sDir * dCiB);
      const uPiLo = Number.isNaN(dPiA) ? NaN : Math.min(sDir * dPiA, sDir * dPiB);
      const uPiHi = Number.isNaN(dPiB) ? NaN : Math.max(sDir * dPiA, sDir * dPiB);

      // Fair CI MID-crossing position code: bitmask of CI relation to [-tHarm, +tBen]
      if (useMid) {
        const b1 = uCiLo >= tBen ? 2 : (uCiHi > tBen ? 1 : 0);
        const b2 = uCiHi <= -tHarm ? 2 : (uCiLo < -tHarm ? 1 : 0);
        midPosCode[i] = b1 * 4 + b2;
      } else if (eqMargin !== null) {
        const inEq = (uCiLo >= -eqMargin && uCiHi <= eqMargin) ? 1 : 0;
        const excl0 = (uCiLo > 0 || uCiHi < 0) ? 2 : 0;
        midPosCode[i] = inEq + excl0;
      } else {
        midPosCode[i] = uCiLo > 0 ? 1 : (uCiHi < 0 ? -1 : 0);
      }

      const rawDir = Math.abs(dEst) < 1e-12 ? "trivial" : (dEst < 0 ? "decrease" : "increase");
      let tZone, magCat;
      if (useMid) {
        tZone = uEst >= tBen ? "important_benefit" : (uEst <= -tHarm ? "important_harm" : "little_or_no_difference");
        magCat = tZone === "little_or_no_difference"
          ? "trivial"
          : ((uEst >= lgBen || uEst <= -lgHarm) ? "large" : ((uEst >= modBen || uEst <= -modHarm) ? "moderate" : "small"));
      } else {
        tZone = uEst > 0 ? "non_null_benefit" : (uEst < 0 ? "non_null_harm" : "little_or_no_difference");
        if (isRatio) {
          const absLog = Math.abs(estVec[i]);
          magCat = absLog === 0 ? "trivial" : (absLog >= logRfbLarge ? "large" : (absLog >= logLargeRr ? "moderate" : "small"));
        } else {
          magCat = uEst === 0 ? "trivial" : "moderate";
        }
      }

      let impPen = 0;
      let impReason = "none";
      let noCross = false;

      if (useMid) {
        const inBen = tZone === "important_benefit";
        const inHarm = tZone === "important_harm";
        const inTriv = tZone === "little_or_no_difference";

        const cross1 = (inBen && uCiLo < tBen && uCiLo >= -tHarm) ||
                       (inHarm && uCiHi > -tHarm && uCiHi <= tBen) ||
                       (inTriv && ((uCiHi > tBen) !== (uCiLo < -tHarm)));
        const cross2 = (inBen && uCiLo < -tHarm) ||
                       (inHarm && uCiHi > tBen) ||
                       (inTriv && ((uCiHi > tBen && uCiLo < -tHarm) || uCiHi > modBen || uCiLo < -modHarm));
        const cross3 = (maxImpDown >= 3) && (
                       (inBen && uCiLo < -lgHarm) ||
                       (inHarm && uCiHi > lgBen) ||
                       (inTriv && ((uCiHi > lgBen && uCiLo < -tHarm) || (uCiLo < -lgHarm && uCiHi > tBen))));

        if (cross1) { impPen = -1; impReason = "ci_crosses_one_mid"; }
        if (cross2) { impPen = -2; impReason = "ci_crosses_two_mids"; }
        if (cross3) { impPen = -3; impReason = "ci_crosses_three_thresholds"; }
        noCross = !(cross1 || cross2 || cross3) && !inTriv;
      } else {
        const crossNull = (uCiLo <= 0) && (uCiHi >= 0);
        const oppImp = (uEst >= 0 && tHarm > 0 && uCiLo < -tHarm) ||
                       (uEst < 0 && tBen > 0 && uCiHi > tBen);
        if (crossNull && !oppImp) { impPen = -1; impReason = "ci_crosses_null"; }
        if (crossNull && oppImp) { impPen = -2; impReason = "ci_crosses_null_and_opposite_important"; }
        noCross = !crossNull;
        if (eqMargin !== null && uCiLo >= -eqMargin && uCiHi <= eqMargin) {
          impPen = 0;
          impReason = "ci_within_equivalence_zone";
          tZone = "little_or_no_difference";
          magCat = "trivial";
          noCross = false;
        }
      }

      if (noCross) {
        const isLarge = isRatio
          ? (Math.abs(estVec[i]) >= logLargeRr)
          : ((hasAbsRd || measure === "SMD" || hasExplicitMid) ? (uEst >= lgBen || uEst <= -lgHarm) : false);
        if (isLarge) {
          if (isRatio) {
            const ciRatio = Math.exp(ciHiVec[i] - ciLoVec[i]);
            if (ciRatio >= limRatio) {
              impPen = -2; impReason = "large_effect_wide_ci_ratio";
            } else if (!Number.isNaN(oisReq) && nTotVal !== null && nTotVal < oisReq) {
              impPen = -1; impReason = "large_effect_below_ois";
            }
          } else if (!Number.isNaN(oisReq) && nTotVal !== null) {
            if (nTotVal < frac2 * oisReq) {
              impPen = -2; impReason = "large_effect_far_below_ois";
            } else if (nTotVal < oisReq) {
              impPen = -1; impReason = "large_effect_below_ois";
            }
          }
        }
      }
      if (impPen < -maxImpDown) impPen = -maxImpDown;

      let incPen = 0;
      let incReason = "none";
      if (maxIncDown > 0) {
        let piCrosses = true;
        if (rules.inconsistency.require_pi_cross_threshold) {
          if (Number.isNaN(uPiLo)) piCrosses = false;
          else if (useMid) {
            const inBen = tZone === "important_benefit";
            const inHarm = tZone === "important_harm";
            const inTriv = tZone === "little_or_no_difference";
            piCrosses = (inBen && uPiLo < tBen) ||
                        (inHarm && uPiHi > -tHarm) ||
                        (inTriv && (uPiHi > tBen || uPiLo < -tHarm));
          } else {
            piCrosses = (uPiLo <= 0) && (uPiHi >= 0);
          }
        }
        if (i2Vec[i] >= rules.inconsistency.i2_serious && piCrosses) {
          incPen = -1; incReason = "high_i2_and_pi_crosses_threshold";
        }
        if (maxIncDown >= 2 && i2Vec[i] >= rules.inconsistency.i2_very_serious && piCrosses) {
          const spansOpp = useMid ? (uPiHi > tBen && uPiLo < -tHarm) : (tBen > 0 && uPiHi > tBen && uPiLo < -tHarm);
          if (spansOpp) { incPen = -2; incReason = "very_high_i2_and_pi_spans_opposites"; }
        }
      }

      const statPen = Math.max(-maxStatDown, impPen + incPen);
      let robPen = baseRob;
      if (robMode === "optimistic_new") {
        robPen = roundEven(baseRob * (1.0 - wShareVec[i]));
      } else if (robMode === "pessimistic_new") {
        robPen = roundEven(baseRob * (1.0 - wShareVec[i]) - 2.0 * wShareVec[i]);
      }

      const totalPen = profile.fixed_penalty + robPen + statPen;
      const tIdx = Math.max(1, Math.min(4, profile.start_index + totalPen));
      const cert = GRADE_TIERS[tIdx - 1];

      tierIdx[i] = tIdx;
      certArr[i] = cert;
      magArr[i] = magCat;
      dirArr[i] = rawDir;
      zoneArr[i] = tZone;
      keyArr[i] = santessoKey(cert, magCat, rawDir);
      impArr[i] = impPen;
      incArr[i] = incPen;
      impReasonArr[i] = impReason;
      incReasonArr[i] = incReason;
    }

    return {
      certainty: certArr,
      tier_index: tierIdx,
      target_zone: zoneArr,
      magnitude: magArr,
      direction: dirArr,
      statement_key: keyArr,
      imprecision: impArr,
      imprecision_reason: impReasonArr,
      inconsistency: incArr,
      inconsistency_reason: incReasonArr,
      mid_pos_code: midPosCode,
      ois: oisReq,
      used_mid: useMid,
      magnitude_source: magSource,
      thresholds: { small_ben: tBen, small_harm: tHarm, mod_ben: modBen, lg_ben: lgBen }
    };
  }

  function surveilOutcome(opts) {
    const t0 = typeof performance !== "undefined" ? performance.now() : Date.now();
    const profile = normalizeProfile(opts.profile || {});
    const profileId = opts.rules_profile || "default";
    const rules = PROFILES[profileId] || PROFILES.default;
    const target = opts.target || "auto";
    const robMode = opts.rob_mode || "status_quo";
    const lang = opts.lang || "es";
    const qualFired = Array.isArray(opts.qualitative_fired)
      ? opts.qualitative_fired
      : (typeof opts.qualitative_fired === "string" && opts.qualitative_fired.length > 0 ? [opts.qualitative_fired] : []);

    const baseline = opts.baseline || analyseMeta(opts);
    const proj = projectUpdate({
      baseline,
      n_new: opts.n_new || []
    });

    const bEval = evaluateGradeStates(
      Float64Array.of(baseline.estimate),
      Float64Array.of(baseline.ci_lo),
      Float64Array.of(baseline.ci_hi),
      Float64Array.of(baseline.pi_lo),
      Float64Array.of(baseline.pi_hi),
      Float64Array.of(baseline.i2),
      baseline.n_total,
      Float64Array.of(0),
      baseline.measure, profile, rules, target, "status_quo"
    );

    const baseCert = bEval.certainty[0];
    const baseIdx = bEval.tier_index[0];
    const baseKey = bEval.statement_key[0];
    const baseZone = bEval.target_zone[0];
    const baseMidPos = bEval.mid_pos_code[0];
    const baseStmt = formatSantessoStatement(
      baseCert, bEval.magnitude[0], bEval.direction[0],
      opts.intervention, opts.outcome_label, lang
    );

    const nNodes = proj.n_nodes;
    const nTotUpd = proj.n_prev + proj.n_new_total;
    const wt = proj.weight;

    function runMode(rmode) {
      const ev = evaluateGradeStates(
        proj.estimate, proj.ci_lo, proj.ci_hi, proj.pi_lo, proj.pi_hi,
        proj.i2, nTotUpd, proj.new_weight_share,
        baseline.measure, profile, rules, target, rmode
      );
      let pHigh = 0, pMod = 0, pLow = 0, pVlow = 0;
      let pRet = 0, pUp = 0, pDown = 0, pInc = 0;
      let pStmt = 0, pZone = 0, pAny = 0, pMidCi = 0;
      const keyWeights = Object.create(null);
      const keyFirstRow = Object.create(null);

      for (let i = 0; i < nNodes; i++) {
        const w = wt[i];
        const c = ev.certainty[i];
        if (c === "high") pHigh += w;
        else if (c === "moderate") pMod += w;
        else if (c === "low") pLow += w;
        else pVlow += w;

        const ti = ev.tier_index[i];
        if (ti > baseIdx) pUp += w;
        else if (ti < baseIdx) pDown += w;
        else if (c === "very_low") pInc += w;
        else pRet += w;

        const kStr = ev.statement_key[i];
        if (kStr !== baseKey) pStmt += w;
        if (ev.target_zone[i] !== baseZone) pZone += w;
        if (ti !== baseIdx || kStr !== baseKey) pAny += w;
        if (ev.mid_pos_code[i] !== baseMidPos) pMidCi += w;

        if (keyWeights[kStr] === undefined) {
          keyWeights[kStr] = w;
          keyFirstRow[kStr] = i;
        } else {
          keyWeights[kStr] += w;
        }
      }

      const sumCert = pHigh + pMod + pLow + pVlow;
      const sumTrans = pRet + pUp + pDown + pInc;
      let topKey = baseKey, topW = -1;
      for (const kStr of Object.keys(keyWeights)) {
        if (keyWeights[kStr] > topW) {
          topW = keyWeights[kStr];
          topKey = kStr;
        }
      }
      const topRow = keyFirstRow[topKey] || 0;
      const modalStmt = formatSantessoStatement(
        ev.certainty[topRow], ev.magnitude[topRow], ev.direction[topRow],
        opts.intervention, opts.outcome_label, lang
      );

      return {
        p_certainty: { high: pHigh / sumCert, moderate: pMod / sumCert, low: pLow / sumCert, very_low: pVlow / sumCert },
        p_transition: { RETAIN: pRet / sumTrans, UPGRADE: pUp / sumTrans, DOWNGRADE: pDown / sumTrans, INCONCLUSIVE: pInc / sumTrans },
        p_statement_change: pStmt,
        p_zone_change: pZone,
        p_any_grade_shift: pAny,
        p_mid_ci_change: pMidCi,
        modal_statement: modalStmt,
        modal_share: topW
      };
    }

    const primary = runMode(robMode);
    const sqRes = robMode === "status_quo" ? primary : runMode("status_quo");
    const optRes = robMode === "optimistic_new" ? primary : runMode("optimistic_new");

    let meanWNew = 0.0;
    for (let i = 0; i < nNodes; i++) meanWNew += wt[i] * proj.new_weight_share[i];

    const ceilIdx = Math.max(1, Math.min(4, profile.start_index + profile.fixed_penalty));
    const ceilCert = GRADE_TIERS[ceilIdx - 1];

    // Applicability guard
    const flags = [];
    const nNewArr = opts.n_new === undefined || opts.n_new === null
      ? []
      : (typeof opts.n_new === "number" ? [opts.n_new] : Array.from(opts.n_new));
    if (baseline.k < 3) flags.push("few_studies");
    if (baseline.measure === "MD" && profile.mid_lower === null) flags.push("missing_contextual_mid");
    if (!(baseline.measure === "OR" || baseline.measure === "RR" || baseline.measure === "SMD") && nNewArr.length > 0) {
      flags.push("outside_validated_measure");
    }
    if (nNewArr.length > 10) flags.push("large_candidate_batch");
    const sizeRatio = nNewArr.length >= 2 ? (Math.max(...nNewArr) / Math.min(...nNewArr)) : 1.0;
    if (sizeRatio > 15) flags.push("extreme_size_ratio");
    if (proj.tail_mass_trimmed > 0.01) flags.push("excessive_tail_truncation");

    const blocking = new Set(["few_studies", "missing_contextual_mid", "extreme_size_ratio", "excessive_tail_truncation"]);
    const isLimited = flags.some(f => blocking.has(f));

    const pDownInc = primary.p_transition.DOWNGRADE + primary.p_transition.INCONCLUSIVE;
    let verdict = "[RETAIN]";
    if (qualFired.length > 0) {
      verdict = "[CRITICAL_SHIFT]";
    } else if (isLimited) {
      verdict = "[LIMITED_APPLICABILITY]";
    } else if (primary.p_statement_change >= rules.surveillance.p_critical) {
      verdict = "[CRITICAL_SHIFT]";
    } else if (primary.p_statement_change >= rules.surveillance.p_prioritize || pDownInc >= rules.surveillance.p_prioritize) {
      verdict = "[PRIORITIZE_UPDATE]";
    } else if (primary.p_statement_change >= rules.surveillance.p_monitor) {
      verdict = "[MONITOR]";
    }

    const elapsedMs = (typeof performance !== "undefined" ? performance.now() : Date.now()) - t0;

    return {
      editorial_verdict: verdict,
      is_limited: isLimited,
      applicability_flags: flags,
      elapsed_ms: elapsedMs,
      n_nodes: nNodes,
      baseline: {
        k: baseline.k,
        n_total: baseline.n_total,
        measure: baseline.measure,
        estimate: baseline.estimate,
        se: baseline.se,
        ci_lo: baseline.ci_lo,
        ci_hi: baseline.ci_hi,
        pi_lo: baseline.pi_lo,
        pi_hi: baseline.pi_hi,
        tau2: baseline.tau2,
        i2: baseline.i2,
        interval_used: baseline.interval_used,
        certainty: baseCert,
        statement: baseStmt,
        imprecision: bEval.imprecision[0],
        imprecision_reason: bEval.imprecision_reason[0],
        inconsistency: bEval.inconsistency[0],
        inconsistency_reason: bEval.inconsistency_reason[0],
        ois: bEval.ois,
        used_mid: bEval.used_mid,
        magnitude_source: bEval.magnitude_source
      },
      prediction: {
        p_statement_change: primary.p_statement_change,
        p_any_grade_shift: primary.p_any_grade_shift,
        p_zone_change: primary.p_zone_change,
        p_mid_ci_change: primary.p_mid_ci_change,
        p_statistical_ci_change: proj.p_ci_change,
        p_statistical_pi_change: proj.p_pi_change,
        p_certainty: primary.p_certainty,
        p_transition: primary.p_transition,
        certainty_baseline: baseCert,
        statement_baseline: baseStmt,
        modal_statement_updated: primary.modal_statement,
        modal_statement_share: primary.modal_share,
        tail_mass_trimmed: proj.tail_mass_trimmed,
        k_prev: proj.k_prev,
        k_new: proj.k_new,
        n_prev: proj.n_prev,
        n_new_total: proj.n_new_total,
        rob_bounds: {
          ceiling_certainty: ceilCert,
          mean_new_weight_share: meanWNew,
          p_upgrade_status_quo: sqRes.p_transition.UPGRADE,
          p_upgrade_optimistic_rob: optRes.p_transition.UPGRADE,
          p_statement_change_optimistic_rob: optRes.p_statement_change
        }
      },
      thresholds: rules.surveillance
    };
  }

  function createInlineWorker() {
    if (typeof Worker === "undefined" || typeof Blob === "undefined" || typeof URL === "undefined") {
      return null;
    }
    const workerSrc = "(" + initGradetrigeKernel.toString() + ")(self);\n" +
      "self.onmessage = function(ev) {\n" +
      "  const msg = ev.data;\n" +
      "  try {\n" +
      "    if (msg.cmd === 'surveil_batch') {\n" +
      "      const baseMeta = self.GradetrigeEngine.analyseMeta(msg.main);\n" +
      "      const main = self.GradetrigeEngine.surveilOutcome(Object.assign({}, msg.main, { baseline: baseMeta }));\n" +
      "      const curve = (msg.curveNs || []).map(function(nVal) {\n" +
      "        const nNew = Array(msg.mCount).fill(nVal);\n" +
      "        const r = self.GradetrigeEngine.surveilOutcome(Object.assign({}, msg.main, { baseline: baseMeta, n_new: nNew }));\n" +
      "        return { n: nVal, pGrade: r.prediction.p_statement_change, pMidCi: r.prediction.p_mid_ci_change, pNullCi: r.prediction.p_statistical_ci_change };\n" +
      "      });\n" +
      "      self.postMessage({ id: msg.id, ok: true, main: main, curve: curve });\n" +
      "    } else {\n" +
      "      const res = self.GradetrigeEngine.surveilOutcome(msg.opts);\n" +
      "      self.postMessage({ id: msg.id, ok: true, result: res });\n" +
      "    }\n" +
      "  } catch (err) {\n" +
      "    self.postMessage({ id: msg.id, ok: false, error: String(err && err.message ? err.message : err) });\n" +
      "  }\n" +
      "};\n";
    try {
      const url = URL.createObjectURL(new Blob([workerSrc], { type: "application/javascript" }));
      return new Worker(url);
    } catch (_e) {
      return null;
    }
  }

  const api = {
    PRIORS,
    PROFILES,
    qnorm,
    pnorm,
    qt,
    qgamma,
    analyseMeta,
    projectUpdate,
    computeOis,
    evaluateGradeStates,
    surveilOutcome,
    createInlineWorker
  };

  if (typeof module !== "undefined" && module.exports) {
    module.exports = api;
  }
  if (root) {
    root.GradetrigeEngine = api;
  }
})(typeof globalThis !== "undefined" ? globalThis : (typeof self !== "undefined" ? self : this));
