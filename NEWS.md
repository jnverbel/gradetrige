# gradetrige 0.1.0

* Initial release of `gradetrige` for deterministic dual-phase GRADE evidence
  surveillance:
  * Global REML maximiser, Cochrane HKSJ decision tree, prediction intervals,
    and deterministic quadrature in C++ (`Rcpp`) with a pure-R fallback.
  * Core GRADE 2 & 3, GRADE Guidance 34 & 35, and GRADE Guidelines 26
    (Santesso) deterministic rule engine with institutional YAML profiles.
  * Bidirectional RevMan Web (`.zip`, `.csv`), RevMan 5 (`.rm5`), GRADEpro
    GDT (`.csv`), and MAGICapp (`.json`) import/export with field-loss guards.
  * Applicability-domain guard (`[LIMITED_APPLICABILITY]`), separated
    prediction vs. non-automatic editorial recommendation blocks, SHA-256 audit
    fingerprinting, and portable editorial bundles.
  * Parameterized Quarto committee reports (`render_triage_report()`),
    zero-install browser web interface (`launch_web_app()`), portfolio manifest
    surveillance (`triage_portfolio_manifest()`), REST API handlers
    (`handle_triage_single()`, `handle_triage_portfolio()`), and decoupled open
    bibliographic monitoring (`watch_evidence()`).
