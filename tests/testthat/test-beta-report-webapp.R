test_that("launch_web_app locates bundled zero-install browser app and shinylive entry parses", {
  app_p <- launch_web_app(open = FALSE)
  expect_true(file.exists(app_p))
  html_txt <- paste(readLines(app_p, warn = FALSE), collapse = "\n")
  expect_match(html_txt, "Ejemplo 1:")
  expect_match(html_txt, "Ejemplo 2:")
  expect_match(html_txt, "Ejemplo 3:")
  expect_match(html_txt, "<dialog")
  expect_false(grepl("\\balert\\s*\\(|\\bconfirm\\s*\\(", html_txt))

  sl_p <- system.file("shinylive", "app.R", package = "gradetrige")
  expect_true(nzchar(sl_p) && file.exists(sl_p))
  expect_silent(parse(file = sl_p))
})

test_that("render_triage_report generates HTML, DOCX, and PDF via Quarto when installed", {
  skip_on_cran()
  skip_if(!nzchar(Sys.which("quarto")), "Quarto CLI not installed")

  base <- analyse_meta(
    yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
    sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
    ni = c(180, 240, 90, 130, 310),
    measure = "RR"
  )
  prof <- grade_profile("low", risk_of_bias = -1L, imprecision = -1L,
                        baseline_risk = 0.15, mid_lower = -0.01, mid_upper = 0.01)
  surv <- surveil_outcome(base, n_new = 600, profile = prof, lang = "es")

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
