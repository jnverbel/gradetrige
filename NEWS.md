# gradetrige (development version)

## Behaviour changes

* Profiles `who` and `oncology`: `inconsistency$max_downgrade` goes from 2 to 1. Core GRADE 3
  (Guyatt et al., BMJ 2025;389:e081905) found compelling reason to rate down
  twice for inconsistency "sufficiently unusual that it need not concern users
  of Core GRADE". Outcomes that previously lost two levels for inconsistency
  under these profiles now lose one.

## New features

* `grade_profile(equivalence_margin = )`: under `target = "null"`, a
  confidence interval entirely within the margin is not rated down for
  imprecision and states little or no difference (null threshold plus an
  equivalence zone, as in the BMJ living network meta-analysis of drug
  treatments for covid-19, Siemieniuk et al., BMJ 2020;370:m2980).

* `inconsistency$method` in rule profiles selects `"i2_pi"` (default,
  unchanged) or `"core_grade3"`, a deterministic operationalisation of the
  Core GRADE 3 forest-plot criteria (non-overlapping study intervals and
  point estimates on opposite sides of the threshold of certainty rating,
  at most one level). It needs study-level effects, so it works in
  `rate_grade_outcome()` and `audit_grade_update()`; `surveil_outcome()`
  raises an error with this method.
* `grade_profile()` gains `magnitude_moderate` and `magnitude_large` for
  thresholds agreed by the review team (GRADE 26, section 4.3).
* The thresholds that were hard-coded in the engine now live in the rule
  YAML and are validated: `magnitude_mid_multipliers` (2.5 and 5 times the
  MID) and `magnitude_ratio_fallback` (RR 0.80 and 0.50). Default results do
  not change. When they are used, `$prediction$assumptions$warnings` explains
  it and `$applicability$assumption_flags` contains
  `"default_magnitude_thresholds"` (this mark does not change
  `applicability$status`).
* Rule specifications written for schema 1.0.0 still load: the new keys are
  filled with the previous values and a warning lists them.

## Bug fixes

* `render_triage_report()` names the missing R package when `knitr` or
  `rmarkdown` is not installed, instead of failing with an empty Quarto
  message. Both packages are now in `Suggests`.

## Documentation

* The engine is described as a deterministic operationalisation of the GRADE
  guidance rather than as a direct application, and the risk-of-bias bound is
  described for what it does (dilution by the weight share of new studies,
  rounded to whole levels, inspired by CINeMA).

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
