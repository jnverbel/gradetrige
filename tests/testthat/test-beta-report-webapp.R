test_that("launch_web_app locates bundled zero-install browser app and shinylive entry parses", {
  app_p <- launch_web_app(open = FALSE)
  expect_true(file.exists(app_p))
  eng_p <- file.path(dirname(app_p), "engine.js")
  expect_true(file.exists(eng_p))
  html_txt <- paste(readLines(app_p, warn = FALSE), collapse = "\n")
  expect_match(html_txt, "engine\\.js")
  expect_match(html_txt, "btn-dl-tpl")
  expect_match(html_txt, "in-nnew-list")
  expect_match(html_txt, "<dialog")
  expect_false(grepl("Ejemplo 1:", html_txt, fixed = TRUE))
  expect_false(grepl("\\balert\\s*\\(|\\bconfirm\\s*\\(", html_txt))
  expect_false(grepl("border-left\\s*:", html_txt))

  sl_p <- system.file("shinylive", "app.R", package = "gradetrige")
  expect_true(nzchar(sl_p) && file.exists(sl_p))
  expect_silent(parse(file = sl_p))
})

test_that("browser engine.js matches C++ surveil_outcome to < 1e-8 and catches mutations", {
  skip_if(!nzchar(Sys.which("node")), "Node.js CLI not installed")

  app_p <- launch_web_app(open = FALSE)
  eng_p <- normalizePath(file.path(dirname(app_p), "engine.js"), mustWork = TRUE)

  cases <- list(
    list(
      name = "RR_with_p0_mid_M2",
      yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
      sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
      ni = c(180, 240, 90, 130, 310),
      n_new = c(600, 750),
      measure = "RR",
      profile = list(certainty = "low", risk_of_bias = -1L, imprecision = -1L,
                     baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01,
                     desirable_direction = "lower"),
      rules_profile = "default", target = "auto", rob_mode = "status_quo",
      qualitative_fired = character(0)
    ),
    list(
      name = "SMD_Metapsy_M1_who_opt",
      yi = c(-0.55, -0.78, -0.48, -0.92, -0.62, -0.70),
      sei = c(0.16, 0.17, 0.14, 0.22, 0.15, 0.19),
      ni = c(120, 95, 140, 80, 110, 105),
      n_new = c(300),
      measure = "SMD",
      profile = list(certainty = "moderate", risk_of_bias = -1L,
                     mid_lower = -0.24, mid_upper = 0.24,
                     desirable_direction = "lower"),
      rules_profile = "who", target = "auto", rob_mode = "optimistic_new",
      qualitative_fired = character(0)
    ),
    list(
      name = "OR_null_equiv_M3_oncology_pess",
      yi = c(-0.12, 0.04, -0.08, 0.02),
      sei = c(0.09, 0.11, 0.08, 0.10),
      ni = c(500, 420, 610, 480),
      n_new = c(400, 550, 320),
      measure = "OR",
      profile = list(certainty = "high", risk_of_bias = 0L, baseline_risk = 0.13,
                     equivalence_margin = 0.02, desirable_direction = "lower"),
      rules_profile = "oncology", target = "null", rob_mode = "pessimistic_new",
      qualitative_fired = character(0)
    ),
    list(
      name = "REF07_qualitative_override",
      yi = c(-0.02, 0.01, -0.01, 0.02, 0.00),
      sei = c(0.05, 0.05, 0.05, 0.05, 0.05),
      ni = c(700, 720, 710, 690, 700),
      n_new = c(200),
      measure = "SMD",
      profile = list(certainty = "high", mid_lower = -0.20, mid_upper = 0.20,
                     desirable_direction = "lower"),
      rules_profile = "default", target = "auto", rob_mode = "status_quo",
      qualitative_fired = c("new_harm")
    ),
    list(
      name = "REF08_limited_k2",
      yi = c(-0.40, -0.25),
      sei = c(0.22, 0.25),
      ni = c(160, 140),
      n_new = c(200),
      measure = "OR",
      profile = list(certainty = "moderate", imprecision = -1L,
                     baseline_risk = 0.20, desirable_direction = "lower"),
      rules_profile = "cardiology", target = "auto", rob_mode = "status_quo",
      qualitative_fired = character(0)
    )
  )

  r_out <- lapply(cases, function(cs) {
    b <- analyse_meta(cs$yi, cs$sei, ni = cs$ni, measure = cs$measure)
    pr <- do.call(grade_profile, cs$profile)
    rl <- load_grade_rules(cs$rules_profile)
    ql <- if ("new_harm" %in% cs$qualitative_fired) {
      qualitative_checklist(new_harm = TRUE)
    } else {
      qualitative_checklist()
    }
    s <- surveil_outcome(b, n_new = cs$n_new, profile = pr, rules = rl,
                         target = cs$target, rob_mode = cs$rob_mode,
                         qualitative = ql, lang = "es", engine = "cpp")
    list(
      est = b$estimate, se = b$se, tau2 = b$tau2,
      ci_lo = b$ci_lo, ci_hi = b$ci_hi, i2 = b$i2,
      p_stmt = s$prediction$p_statement_change,
      p_ci = s$prediction$p_statistical_ci_change,
      p_cert = as.list(s$prediction$p_certainty),
      p_trans = as.list(s$prediction$p_transition),
      w_new = s$prediction$rob_bounds$mean_new_weight_share,
      verdict = s$editorial_verdict,
      stmt_base = s$statement_baseline
    )
  })

  tf_json <- tempfile(fileext = ".json")
  tf_js <- tempfile(fileext = ".js")
  tf_mut1 <- tempfile(fileext = ".js")
  tf_mut2 <- tempfile(fileext = ".js")
  on.exit(unlink(c(tf_json, tf_js, tf_mut1, tf_mut2)), add = TRUE)

  jsonlite::write_json(list(cases = cases, r_out = r_out), tf_json, digits = 16, auto_unbox = TRUE)

  src_txt <- paste(readLines(eng_p, warn = FALSE), collapse = "\n")
  writeLines(sub("const qHk = ss / (K - 1);", "const qHk = ss / K;", src_txt, fixed = TRUE), tf_mut1)
  writeLines(sub("shrink[j] = mixS2[j] / (mixS2[j] + 1.0);", "shrink[j] = 1.0;", src_txt, fixed = TRUE), tf_mut2)

  runner <- sprintf("
const fs = require('fs');
const data = JSON.parse(fs.readFileSync(%s, 'utf8'));
function maxDiscrepancy(modPath) {
  delete require.cache[require.resolve(modPath)];
  const eng = require(modPath);
  let mx = 0;
  for (let i = 0; i < data.cases.length; i++) {
    const cs = data.cases[i];
    const ro = data.r_out[i];
    const jr = eng.surveilOutcome(Object.assign({}, cs, { lang: 'es' }));
    const pairs = [
      [ro.est, jr.baseline.estimate], [ro.se, jr.baseline.se],
      [ro.tau2, jr.baseline.tau2], [ro.ci_lo, jr.baseline.ci_lo],
      [ro.ci_hi, jr.baseline.ci_hi], [ro.i2, jr.baseline.i2],
      [ro.p_stmt, jr.prediction.p_statement_change],
      [ro.p_ci, jr.prediction.p_statistical_ci_change],
      [ro.p_cert.high, jr.prediction.p_certainty.high],
      [ro.p_cert.moderate, jr.prediction.p_certainty.moderate],
      [ro.p_cert.low, jr.prediction.p_certainty.low],
      [ro.p_cert.very_low, jr.prediction.p_certainty.very_low],
      [ro.p_trans.RETAIN, jr.prediction.p_transition.RETAIN],
      [ro.p_trans.UPGRADE, jr.prediction.p_transition.UPGRADE],
      [ro.p_trans.DOWNGRADE, jr.prediction.p_transition.DOWNGRADE],
      [ro.w_new, jr.prediction.rob_bounds.mean_new_weight_share]
    ];
    for (const [a, b] of pairs) {
      const d = Math.abs(a - b);
      if (d > mx) mx = d;
    }
    if (modPath === %s) {
      if (ro.verdict !== jr.editorial_verdict) throw new Error('Verdict mismatch on ' + cs.name);
      if (ro.stmt_base !== jr.baseline.statement) throw new Error('Statement mismatch on ' + cs.name);
      const sumC = jr.prediction.p_certainty.high + jr.prediction.p_certainty.moderate +
                   jr.prediction.p_certainty.low + jr.prediction.p_certainty.very_low;
      if (Math.abs(sumC - 1.0) > 1e-12) throw new Error('p_certainty sum != 1');
    }
  }
  return mx;
}
const dExact = maxDiscrepancy(%s);
const dMut1  = maxDiscrepancy(%s);
const dMut2  = maxDiscrepancy(%s);
console.log(JSON.stringify({ exact: dExact, mut_hksj: dMut1, mut_shrink: dMut2 }));
", shQuote(tf_json), shQuote(eng_p), shQuote(eng_p), shQuote(tf_mut1), shQuote(tf_mut2))

  writeLines(runner, tf_js)
  out_line <- system2("node", tf_js, stdout = TRUE)
  res <- jsonlite::fromJSON(tail(out_line, 1))
  expect_lt(res$exact, 1e-8)
  expect_gt(res$mut_hksj, 1e-4)
  expect_gt(res$mut_shrink, 1e-3)
})

test_that("render_triage_report generates HTML, DOCX, and PDF via Quarto when installed", {
  skip_on_cran()
  skip_if(!nzchar(Sys.which("quarto")), "Quarto CLI not installed")
  skip_if_not_installed("knitr")
  skip_if_not_installed("rmarkdown")

  base <- analyse_meta(
    yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
    sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
    ni = c(180, 240, 90, 130, 310),
    measure = "RR"
  )
  prof <- grade_profile("low", risk_of_bias = -1L, imprecision = -1L,
                        baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01)
  surv <- surveil_outcome(base, n_new = 600, profile = prof, lang = "es")

  with_mocked_bindings(
    expect_error(render_triage_report(surv, tempfile(fileext = ".html")), "requires the R package.*rmarkdown"),
    missing_report_packages = function() "rmarkdown"
  )

  out_dir <- tempfile("gradetrige_qmd_test_")
  dir.create(out_dir, recursive = TRUE)
  on.exit(unlink(out_dir, recursive = TRUE), add = TRUE)

  r_html <- render_triage_report(surv, file.path(out_dir, "report.html"), format = "html")
  expect_s3_class(r_html, "gradetrige_report")
  expect_true(file.exists(r_html$path))
  expect_gt(file.info(r_html$path)$size, 1000)
  expect_identical(nchar(r_html$sha256), 64L)

  r_docx <- render_triage_report(surv, file.path(out_dir, "report.docx"), format = "docx")
  expect_true(file.exists(r_docx$path))
  expect_gt(file.info(r_docx$path)$size, 1000)

  r_pdf <- render_triage_report(surv, file.path(out_dir, "report.pdf"), format = "pdf")
  expect_true(file.exists(r_pdf$path))
  expect_gt(file.info(r_pdf$path)$size, 1000)
})
