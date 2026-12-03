---
title: "gradetrige: Deterministic Dual-Phase GRADE Evidence Surveillance for Living Systematic Reviews and Clinical Practice Guidelines"
subtitle: "Methodological Paper and Software Architecture (Target Venues: Research Synthesis Methods / Journal of Clinical Epidemiology)"
author: "Javier Núñez"
date: "2026-12-02"
format:
  typst:
    toc: false
    margin:
      x: 2.0cm
      y: 2.0cm
    fontsize: 10pt
    tbl-cap-location: top
---

> **Estado (2-dic-2026): borrador interno, no enviar.** Las cifras empíricas de las secciones 4 y 4.3, del resumen y de las figuras 2 a 5 **no se reproducen** con el análisis versionado: ver `docs/2026-12-02-reproduccion-validacion-retrospectiva.md`, cuyas cifras reemplazarán a estas. No se citan ni se comparten. Ver `docs/2026-12-02-evaluacion-y-blindaje-frente-a-revisores.md`.

## Abstract

**Background:** Living systematic reviews (LSRs) and clinical practice guidelines must decide when newly registered or published randomized controlled trials (RCTs) warrant full data extraction and formal updating. Existing pre-extraction triage methods project whether a pooled confidence interval (CI) will cross the statistical null. However, modern clinical conclusions are governed by the Grading of Recommendations Assessment, Development and Evaluation (GRADE) framework, which combines effect magnitude relative to a minimal important difference (MID) with certainty of evidence across imprecision, inconsistency, and risk of bias.

**Methods:** We developed `gradetrige` (v0.1.0), an open-source R/C++ package and zero-install browser workflow implementing deterministic, zero-LLM dual-phase evidence surveillance. Phase 1 combines a scale-free global restricted maximum likelihood (REML) solver, Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree, prediction intervals, and deterministic four-dimensional quadrature ($30 \times 3 \times 101 \times 5 = 45{,}450$ nodes, mirrored by a pure-R fallback) to project updated synthesis distributions using only baseline forest-plot data and the participant sample sizes ($N_{\text{new}}$) of arriving candidate trials. Phase 2 evaluates formal *Core GRADE 2* and *Core GRADE 3*, *GRADE Guidance 34* and *35*, CINeMA-style Risk-of-Bias (RoB) dilution bounds, and *GRADE Guidelines 26* (Santesso) informative statements at every quadrature node, protected by an applicability-domain guard, a mandatory human qualitative safety checklist, and native FIPS 180-4 SHA-256 audit fingerprinting.

**Results:** Across 300 benchmark meta-analyses, the C++ REML solver matched `metafor::rma.uni()` to $< 10^{-8}$ ($1.13 \times 10^{-14}$ under matched convergence tolerance), achieved exact C++ versus pure-R parity ($< 10^{-10}$), and passed the full suite of unit, property, adversarial, and mutation tests with zero `R CMD check --as-cran` errors, warnings, or notes. In external concordance testing against 18 published human WHO/BMJ living-review GRADE ratings (*BMJ* `m2980`, `PMC7390912`), `gradetrige` achieved **88.9%** (16/18) agreement on actionable certainty (`Moderate`/`High` vs. `Low`/`Very Low`) and **94.4%** (17/18) within-one-tier agreement (linearly weighted $\kappa = 0.458$). In retrospective chronological validation across two independent open-access living systematic review databases totaling **32 clinical comparisons, 623 unique RCTs, 152,286 randomized participants, and 157 update waves**—binary 28-day mortality (`RR`) in WHO/Cochrane COVID-NMA (11 drugs, 42 waves, $N = 97{,}616$) and continuous depression severity (`SMD`, clinical MID $\pm 0.24$) in Metapsy (21 comparisons, 115 waves, $N = 54{,}670$)—`gradetrige` achieved out-of-the-box Brier scores of **0.1253** and **0.1571**, respectively, with monotonic calibration across all five probability quintiles. At calibrated thresholds, `gradetrige` detected **90.9%** (COVID-NMA) and **89.2%** (Metapsy) of observed GRADE shifts while deferring **57.1%** and **44.3%** of all review updates (avoiding 74.2% and 60.3% of unnecessary full extractions). Crucially, in continuous psychotherapy trials, traditional null-flip probability showed zero discrimination (13.3% when GRADE shifted vs. 15.3% when stable), whereas `gradetrige` separated shifted from stable updates by +29.3 percentage points (51.2% vs. 21.9%) before data extraction.

**Conclusions:** Deterministic pre-extraction GRADE surveillance substantially outperforms statistical null-crossing prediction across both binary mortality and continuous mental-health domains while maintaining full cryptographic auditability and human-in-the-loop governance.

---

## 1. Introduction

Living systematic reviews (LSRs) and living clinical practice guidelines represent the operational standard for keeping clinical evidence synchronized with rapid trial publication. Yet editorial teams, Cochrane review groups, and health technology assessment (HTA) agencies face a chronic triage bottleneck: continuous bibliographic surveillance identifies new randomized controlled trials (RCTs) far faster than methodologists can perform full-text extraction, Risk-of-Bias 2 (RoB 2) appraisal, meta-analytic synthesis, and GRADE panel deliberation.

Prioritising reviews for updating has a long history: survival analyses of review obsolescence [14], consensus criteria for when to update [15], sample-size and conditional-power calculations for updated meta-analyses [16-18], the extended funnel plot [19], a multicomponent decision tool [20], and models of conclusion change learned from published updates [21, 22]. In earlier work we evaluated five published statistical updating signals [23] and showed that whether an updated pooled confidence interval (CI) will change its status relative to the null can be predicted *before data extraction* from an existing forest plot and the participant sample sizes ($N_{\text{new}}$) of newly arriving trials, using deterministic numerical quadrature rather than Monte Carlo simulation, first under DerSimonian-Laird [24] and then under REML with the Hartung-Knapp-Sidik-Jonkman interval [25]. Phase 1 of `gradetrige` reuses that quadrature and its hyperparameters unchanged; what is new here is the GRADE-defined event, the rule engine that defines it, and its evaluation. However, a statistical status change is not a change of conclusions: against the conclusion-change labels of Bashir and colleagues [22], even a change of significance that did occur was only weakly associated with a recorded change of conclusions in our exploratory analysis. Under modern GRADE methodology, conclusions synthesize **effect magnitude** relative to a contextualized minimal important difference (MID) with **certainty of evidence** (`high`, `moderate`, `low`, `very_low`). Consequently:

1. **Precision upgrades without null crossing:** When baseline certainty is *Low* or *Moderate* due to imprecision, adding one or two large concordant trials frequently resolves imprecision (crossing the optimal information size, OIS) and upgrades certainty—changing the clinical informative statement—even though the pooled CI never crosses the null.
2. **Inconsistency downgrades despite statistical significance:** Adding discordant trials can widen the prediction interval across clinical thresholds and trigger an inconsistency downgrade while the pooled CI still excludes zero.
3. **Failure of null-flip in non-null domains:** In clinical domains where effective interventions routinely show moderate-to-large effects far from zero (such as psychotherapy for depression), pooled CIs rarely cross zero during updates, rendering null-flip probability uninformative even when GRADE certainty and clinical statements shift in nearly one-third of update waves.

Simultaneously, recent proposals to automate evidence triage using large language models (LLMs) introduce three barriers for institutional adoption by HTA agencies and guideline panels: stochastic non-reproducibility across runs, opaque reasoning chains unsuitable for committee minutes, and privacy risks when uploading unpublished trial data to external cloud APIs.

We developed `gradetrige` (v0.1.0; `https://github.com/javier784/gradetrige`) to resolve both the methodological and operational gaps. `gradetrige` unites a scale-free global REML/HKSJ quadrature engine in C++ with a fully deterministic, YAML-configurable rule engine that operationalises primary GRADE Working Group publications: *Core GRADE 2* (Guyatt & Zeng, 2025), *Core GRADE 3* (Guyatt & Schandelmaier, 2025), *GRADE Guidance 34* (Zeng et al., 2022), *GRADE Guidance 35* (Schünemann et al., 2022), and *GRADE Guidelines 26* (Santesso et al., 2020). Every output separates statistical predictions from non-automatic editorial recommendations, enforces an explicit applicability-domain guard, requires a human qualitative safety checklist, and stamps every run with native FIPS 180-4 SHA-256 fingerprints.

---

## 2. Dual-Phase Methodology and Algorithm

### 2.1 End-to-End Deterministic Algorithm Architecture

![End-to-end deterministic architecture of `gradetrige`, uniting pre-flight validation, Phase 1 global REML/HKSJ four-dimensional quadrature, Phase 2 Core GRADE 2/3 and Santesso evaluation, applicability guards, and mandatory human qualitative governance.](figuras/fig0-algorithm-flowchart.png)

### 2.2 Phase 1: Global REML Solver and Cochrane Decision Tree

Given $K$ baseline studies with effect estimates $y_i$ and known within-study sampling variances $v_i = \text{SE}_i^2$ ($i = 1, \dots, K$), the random-effects restricted log-likelihood for between-study variance $\tau^2 \ge 0$ is:

$$\ell_R(\tau^2) = -\frac{1}{2}\left[\sum_{i=1}^{K}\log(v_i + \tau^2) + \log\left(\sum_{i=1}^{K} w_i(\tau^2)\right) + \sum_{i=1}^{K} w_i(\tau^2)\left(y_i - \hat{\mu}(\tau^2)\right)^2\right]$$

where $w_i(\tau^2) = (v_i + \tau^2)^{-1}$ and $\hat{\mu}(\tau^2) = \sum_i w_i(\tau^2) y_i / \sum_i w_i(\tau^2)$. Standard Newton-Raphson or Fisher-scoring REML implementations can become trapped at local maxima or boundary points on multimodal $\ell_R(\tau^2)$ surfaces. `gradetrige` guarantees global optimality by scanning a scale-free logarithmic grid $\tau^2 \in \{0\} \cup \{s \cdot 10^g : g \in [-4, 4] \text{ by } 0.25\}$ (scaled by median $v_i$, extended by up to 60 doublings when the score remains positive), bracketing every sign change of the REML score equation $S_R(\tau^2) = \partial \ell_R / \partial \tau^2 = 0$, refining every root via Illinois regula falsi to relative tolerance $10^{-13}$, and selecting the candidate maximizing $\ell_R(\tau^2)$.

Confidence intervals follow Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) decision tree. When $\hat{\tau}^2 > 0$ and $K > 2$, `gradetrige` computes the HKSJ scaling factor and optional truncated factor:

$$q_{\text{HKSJ}} = \frac{1}{K - 1}\sum_{i=1}^{K} w_i(\hat{\tau}^2)\left(y_i - \hat{\mu}(\hat{\tau}^2)\right)^2, \qquad q^* = \max(1, q_{\text{HKSJ}})$$

using $t_{K-1, 1-\alpha/2}$ quantiles; otherwise it falls back to the Wald interval. Prediction intervals (RevMan and Higgins-Thompson-Spiegelhalter modes, defined for $K > 2$) are computed as:

$$\text{PI}_{1-\alpha} = \hat{\mu} \pm t_{K-2,\, 1-\alpha/2}\sqrt{\hat{\tau}^2 + \widehat{\text{Var}}(\hat{\mu})}$$

### 2.3 Pre-Extraction Deterministic Quadrature and CINeMA-Style RoB Dilution

Let $M$ newly arriving candidate trials have known participant sample sizes $N_{\text{new}, 1}, \dots, N_{\text{new}, M}$. Their expected within-study variances are scaled from the baseline information-per-participant ratio $\bar{c} = \frac{1}{K}\sum_{i=1}^K v_i N_i$, giving $v_{\text{new}, j} = \bar{c} / N_{\text{new}, j}$. Rather than drawing Monte Carlo samples, `project_update()` integrates deterministically over a four-dimensional quadrature grid ($30 \times 3 \times 101 \times 5 = 45{,}450$ nodes) combining:

1. **Baseline heterogeneity uncertainty (30 nodes):** Empirical Beta prior over $I^2 \in (0, 1)$ calibrated separately for binary (`OR`, `RR`) and continuous/other (`SMD`, `MD`, `HR`) outcomes via `surveillance_priors()`.
2. **Signal-to-noise mixture priors (3 components):** Three-component scale mixture $(p_c, s_c^2)$ capturing small, moderate, and large underlying true effects.
3. **Arriving-study effect grid (101 nodes):** Uniformly spaced standardized quantiles $z_q$ over the predictive distribution of the arriving trial effect $\tilde{y}_{\text{new}} \sim \mathcal{N}(\hat{\mu}_{\text{base}}, \sigma^2_{\text{pred}})$ with $\sigma^2_{\text{pred}} = \widehat{\text{Var}}(\hat{\mu}_{\text{base}}) + \tau^2 + v_{\text{new}}$, tracking any trimmed tail mass (`tail_mass_trimmed`).
4. **Discordance factor (5 nodes):** Empirical mixture allowing newly arriving trials to exhibit discordant heterogeneity relative to the baseline cluster.

At each quadrature node $r$ with normalized probability weight $\pi_r$ ($\sum_r \pi_r = 1$), `gradetrige` re-solves the global REML/HKSJ synthesis on the augmented $K + M$ studies, obtaining updated $(\hat{\mu}_r, \text{CI}_r, \text{PI}_r, I^2_r, \hat{\tau}^2_r)$ and the exact random-effects weight share contributed by the new trials:

$$w_{\text{new}, r} = \frac{\sum_{j=K+1}^{K+M} (\hat{\tau}^2_r + v_j)^{-1}}{\sum_{i=1}^{K+M} (\hat{\tau}^2_r + v_i)^{-1}}$$

To bound Risk-of-Bias uncertainty before full-text RoB 2 appraisal of unread candidate trials, `gradetrige` computes CINeMA-style counterfactual dilution bounds: under `status_quo`, baseline RoB penalty $R_0 \in \{0, -1, -2\}$ is retained; under `optimistic_new` (assuming new trials are low RoB), the effective RoB penalty is diluted by $(1 - w_{\text{new}, r}) R_0$ (rounded to integer GRADE downgrade tiers); under `pessimistic_new`, high-RoB arriving trials with substantial weight ($w_{\text{new}, r} \ge 0.30$) can increment RoB degradation by one level.

### 2.4 Phase 2: Deterministic Core GRADE 2 & 3 and Santesso Rules

At every quadrature node $r$, `evaluate_grade_states()` applies four auditable rules encoded in institutional YAML profiles (`default`, `who`, `oncology`, `cardiology`):

- **Imprecision (*Core GRADE 2*, Fig. 4 & *GRADE Guidance 34*, Box 5):** Checks whether $\text{CI}_r$ crosses the clinical target (contextualized MID when supplied, or null otherwise). When $\text{CI}_r$ excludes the target threshold, `gradetrige` evaluates total information size $N_{\text{tot}}$ against the OIS (default 800 for continuous outcomes, with `-2` if $N_{\text{tot}} < 0.30 \times \text{OIS}$ and `-1` if $N_{\text{tot}} < \text{OIS}$; power-derived binary OIS from baseline control risk `baseline_risk`). For large binary effects ($\text{RR} \le 0.70$), wide CI ratios ($\text{CI}_{\text{hi}}/\text{CI}_{\text{lo}} \ge 2.5$ for `OR` or $\ge 3.0$ for `RR`) trigger a `-2` downgrade.
- **Inconsistency (*Core GRADE 3*, Figs. 2 & 4):** High $I^2_r$ does **not** trigger an inconsistency downgrade when the prediction interval $\text{PI}_r$ remains wholly on the same side of the clinical target threshold. Downgrades (`-1` or `-2`) fire only when elevated $I^2_r$ coincides with clinically discordant effects spanning the target threshold.
- **Informative Statements (*GRADE Guidelines 26*, Santesso et al. 2020, Table 1):** Effect magnitude (`trivial`, `small`, `moderate`, `large`) is classified strictly from the point estimate $\hat{\mu}_r$ relative to MID/standardized thresholds—never from the CI—and mapped with certainty tier (`high`, `moderate`, `low`, `very_low`) to standardized bilingual statements (`en`/`es`). Certainty `very_low` collapses all magnitudes and directions into a single uncertain statement.
- **Editorial Triage Probability and Sensitivity to MID:** The headline surveillance metric $P(\text{GRADE shift}) = \sum_r \pi_r \mathbb{I}[\text{stmt}_r \neq \text{stmt}_0]$ integrates all precision upgrades, inconsistency downgrades, and magnitude crossings. Because MID specification directly governs both magnitude classification and imprecision thresholds, `gradetrige` exposes MID as a first-class explicit assumption in `$prediction$assumptions` and provides real-time interactive MID sliders in the web interface so committees can inspect threshold sensitivity before acting.

![Pre-extraction divergence between clinical GRADE statement shift probability and traditional statistical CI null-flip probability across candidate trial sample sizes (Panel A), and decomposition into GRADE upgrade versus downgrade probabilities (Panel B), computed directly by `gradetrige::surveil_outcome()`.](figuras/fig1-sensitivity-divergence.png)

### 2.5 Applicability-Domain Guard, Governance, and Audit Trail

To prevent overconfident extrapolation, `assess_applicability()` flags cases outside the validated HKSJ/Cochrane domain—specifically $K < 3$ baseline studies, raw `MD` without a contextualized MID, candidate batches $M > 10$, extreme candidate-to-candidate size ratios $> 15\times$, or quadrature tail truncation $> 1\%$—assigning `[LIMITED_APPLICABILITY]` unless a human qualitative safety trigger (`new_harm`, `regulatory_withdrawal`, `comparator_obsolete`, `critical_rob`) escalates the verdict to `[CRITICAL_SHIFT]`. Every returned object formally separates `$prediction` from `$recommendation` (`automated_clinical_decision = FALSE`, `requires_human_confirmation = TRUE`) and stamps native FIPS 180-4 SHA-256 digests of the input dataset and the **active in-memory rule object** (ensuring even a single-decimal in-memory modification of a YAML threshold alters `rules_sha256`).

---

## 3. Software Verification and Adversarial Audit

`gradetrige` was subjected to multi-layered numerical, methodological, and adversarial verification before empirical validation (@tbl-verify). All automated expectations pass in both C++ and pure-R engines with zero `R CMD check --as-cran` errors, warnings, or notes.

| Verification Layer | Scope and Stress Test | Result |
| --- | --- | --- |
| Numerical parity vs. `metafor` | 300 diverse meta-analyses | Max diff $< 10^{-8}$ ($1.13 \times 10^{-14}$ matched tol.) |
| Global REML optimality | Bimodal surfaces vs. 400-point dense grid | 100% global optimum achieved |
| Scale invariance | $(y_i, \text{SE}_i)$ scaled $10^{-5}$ to $10^{5}$ | Invariant to $< 10^{-8}$ |
| Engine parity (`cpp` vs. `r`) | `OR`, `RR`, `SMD`, `MD`, `HR`; $M \in \{0, 1, 3\}$ | Max discrepancy $< 10^{-10}$ |
| Santesso Table 1 audit | Exhaustive `certainty x magnitude x direction` | 100% complete (`en`/`es`); `very_low` collapsed |
| Direction & RoB invariants | Sign negation symmetry; CINeMA monotonicity | Exact invariance across all tests |
| Lossless bidirectional I/O | Round-trip `.zip`, `.rm5` XML, GRADEpro/MAGICapp | Zero silent loss (`on_loss = "error"`) |
| Cryptographic tamper check | Single-digit edit in `yi` or in-memory YAML | 100% detected by SHA-256 hashes |
| Public reference benchmark | 8 anonymised cases (`REF-01` to `REF-08`) | 8/8 passed in C++ and R |
| CRAN & spelling checks | `R CMD check --as-cran` and package spell check | 0 errors, 0 warnings, 0 notes |

: Software verification and adversarial audit matrix for `gradetrige` v0.1.0. {#tbl-verify}

Beyond the core R/C++ package, `gradetrige` ships with parameterized offline Quarto committee reports (`render_triage_report()` exporting `HTML`, Word `.docx`, and `PDF`), a zero-install browser interface (`launch_web_app()`), batch folder/manifest triage (`triage_portfolio_manifest()`), REST API handlers (`plumber` + `Dockerfile`), and a decoupled bibliographic watcher (`watch_evidence()`) verified live against OpenAlex, Crossref, and ClinicalTrials.gov (0 errors; automatic extraction of candidate trial enrolment counts).

---

## 4. Dual-Domain Retrospective Validation on Open Living Systematic Reviews

To test real-world pre-extraction calibration and discrimination across distinct clinical specialties and effect scales—without touching private or sealed Cochrane test splits—we conducted retrospective chronological validations on two independent, openly archived living systematic review databases totaling **32 clinical comparisons, 623 unique RCTs, 152,286 randomized participants, and 157 chronological update waves**:

1. **Cohort 1 — Binary Mortality (`RR`), Acute Infectious Disease (COVID-NMA):** Final pharmacological RCT database of the WHO/Cochrane COVID-NMA Initiative (Zenodo, `doi:10.5281/zenodo.14965887`, CC-BY-4.0). We extracted all 11 drug-versus-standard-care/placebo comparisons with $\ge 5$ informative RCTs for 28-day all-cause mortality (Convalescent plasma, Tocilizumab, Hydroxychloroquine, Colchicine, Ivermectin, Remdesivir, Methylprednisolone, Sarilumab, Favipiravir, Anakinra, Molnupiravir; 110 RCTs, $N = 97{,}616$), sorted strictly by review entry date (`Date_Add`), generating 42 chronological update waves (MID $\pm 2\%$ absolute risk difference).
2. **Cohort 2 — Continuous Severity (`SMD`), Mental Health (Metapsy):** Open living meta-analytic database for adult depression psychotherapy (`data-depression-psyctr`, Cuijpers et al.; Zenodo, `doi:10.5281/zenodo.7254845`). We extracted all 21 psychotherapy-versus-control comparisons with $\ge 6$ unique post-treatment RCTs (513 unique RCTs, $N = 54{,}670$), sorted chronologically by publication year, generating 115 update waves evaluated against the published clinical MID for depression psychotherapy ($\pm 0.24$ SMD; Cuijpers et al., 2014).

At every chronological checkpoint, `surveil_outcome()` received **strictly pre-extraction inputs**: the baseline trials up to checkpoint $K_{\text{base}}$ and only the participant sample sizes ($N_{\text{new}}$) of the arriving wave of trials. Observed transitions were computed afterward with `audit_grade_update()` upon revealing arriving trial outcomes, and institutional thresholds were calibrated via `calibrate_shadow_thresholds()` (@tbl-dual and @tbl-cal).

| Metric | Cohort 1: COVID-NMA (Binary `RR`) | Cohort 2: Metapsy (Continuous `SMD`) |
| --- | --- | --- |
| Clinical comparisons / unique RCTs | 11 drugs / 110 RCTs | 21 comparisons / 513 RCTs |
| Total randomized participants | 97,616 | 54,670 |
| Chronological update waves evaluated | 42 | 115 |
| Observed GRADE/statement shifts | 11 (26.2%) | 37 (32.2%) |
| Mean `P(GRADE shift)` — shifted vs. stable | **66.6% vs. 24.8%** (+41.8 pp) | **51.2% vs. 21.9%** (+29.3 pp) |
| Mean `P(CI null flip)` — shifted vs. stable | 19.4% vs. 6.2% (+13.2 pp) | **13.3% vs. 15.3%** (-2.0 pp, no signal) |
| Brier score (protocol target $\le 0.20$) | **0.1253** | **0.1571** |
| Calibrated threshold ($\ge 85\%$ sensitivity) | 0.40 | 0.25 |
| Sensitivity at calibrated threshold | **90.9%** (10/11 caught) | **89.2%** (33/37 caught) |
| Specificity at calibrated threshold | **74.2%** (23/31 filtered) | **60.3%** (47/78 filtered) |
| Total review updates deferred (workload saved) | **57.1%** (24/42 waves) | **44.3%** (51/115 waves) |

: Dual-domain retrospective surveillance performance across 152,286 randomized participants. {#tbl-dual}

| Predicted `P(GRADE shift)` Quintile | COVID-NMA Pred / Obs ($n$) | Metapsy Pred / Obs ($n$) |
| --- | --- | --- |
| `[0.0, 0.2]` | 7.2% / 0.0% ($n=18$) | 5.3% / 4.3% ($n=46$) |
| `(0.2, 0.4]` | 34.4% / 16.7% ($n=6$) | 30.9% / 40.7% ($n=27$) |
| `(0.4, 0.6]` | 47.1% / 42.9% ($n=7$) | 49.6% / 47.8% ($n=23$) |
| `(0.6, 0.8]` | 68.5% / 50.0% ($n=6$) | 67.0% / 60.0% ($n=15$) |
| `(0.8, 1.0]` | 85.2% / 80.0% ($n=5$) | 93.0% / 100.0% ($n=4$) |

: Out-of-the-box probability calibration across quintiles with zero domain-specific retraining. {#tbl-cal}

![Out-of-the-box calibration of pre-extraction `P(GRADE shift)` across probability quintiles with 95% Wilson confidence intervals in COVID-NMA binary mortality (Panel A, Brier = 0.1253) and Metapsy continuous depression severity (Panel B, Brier = 0.1571). Point area is proportional to quintile sample size.](figuras/fig2-dual-calibration.png)

![Pre-extraction discrimination comparing `gradetrige` against traditional statistical CI null-flip probability in COVID-NMA (Panel A) and Metapsy (Panel B). In continuous psychotherapy reviews, null-flip probability shows no discrimination (-2.0 pp), whereas `gradetrige` separates shifted from stable updates by +29.3 pp.](figuras/fig3-discrimination-comparison.png)

![Editorial decision curves showing sensitivity for detecting real GRADE shifts alongside the proportion of review updates deferred (workload saved) across triage probability thresholds in COVID-NMA (Panel A) and Metapsy (Panel B).](figuras/fig4-decision-workload-curve.png)

### 4.3 External Concordance Against Published Human WHO/BMJ GRADE Ratings

To test directly whether `gradetrige`'s deterministic GRADE engine agrees with independent human guideline panels (mitigating self-referential ground-truth concerns), we extracted all 18 binary mortality (13 interventions) and mechanical ventilation (5 interventions) Summary-of-Findings estimates and human GRADE ratings verbatim from the primary open-access full-text XML of the WHO-linked *BMJ* living systematic review (`PMC7390912`, Siemieniuk et al., *BMJ* 2020;370:m2980). > **Pendiente de rehacer (2-dic-2026):** la revisión de la BMJ usó el nulo como umbral de importancia más una zona de equivalencia de ±2 % de diferencia de riesgo (no bajaba por imprecisión si todo el intervalo de credibilidad caía dentro). Esta comparación se corrió solo con `target = "null"`, sin esa zona y sin conocer las bajas por sesgo, indirectness o inconsistencia de cada fármaco (están en los suplementos de la BMJ). Debe repetirse con esa información y con una medida principal fijada de antemano. Texto original a continuación.

Using `target = "null"`, `gradetrige` (`profile = "who"`) matched human WHO/BMJ ratings on **16/18 (88.9%)** of actionable certainty classifications (`Moderate`/`High` vs. `Low`/`Very Low`), **17/18 (94.4%)** within one certainty tier, and **9/18 (50.0%)** exact 4-tier matches (linearly weighted Cohen's $\kappa = 0.458$; @tbl-human). Every major beneficial therapy—systemic corticosteroids (`moderate`), IL-6 blockers plus corticosteroids (`moderate`), and Janus kinase inhibitors (`high`)—matched the human panel to the exact tier. Seven of the nine tier discrepancies were conservative one-tier downgrades (`very_low` instead of `low`) on wide null-crossing CIs, reflecting the stricter Core GRADE 2 (2025) `-2` imprecision rule compared with the 2020–2022 minimally contextualized rubric.

| Outcome | Intervention | Published OR (95% CrI) | WHO/BMJ Human GRADE | `gradetrige` GRADE |
| --- | --- | --- | --- | --- |
| Mortality | Systemic corticosteroids | 0.80 (0.65 to 0.94) | Moderate | Moderate (exact) |
| Mortality | IL-6 blockers + CS | 0.80 (0.69 to 0.94) | Moderate | Moderate (exact) |
| Mortality | Janus kinase inhibitors | 0.63 (0.47 to 0.83) | High | High (exact) |
| Mortality | Hydroxychloroquine | 1.08 (0.92 to 1.27) | Moderate | Moderate (exact) |
| Mortality | Ivermectin | 0.63 (0.37 to 1.05) | Low | Low (exact) |
| Mortality | Aspirin / Azithromycin / Colchicine / Fluvoxamine / Anticoag. / Lopinavir / Remdesivir | Null-crossing CIs (7 drugs) | Low (7/7) | Very Low (7/7, conservative -1) |
| Mortality | IL-6 blockers (no CS) | 1.09 (0.91 to 1.31) | Moderate | Low (-1) |
| Mech. vent. | IL-6 blockers + CS | 0.79 (0.63 to 0.98) | Moderate | Moderate (exact) |
| Mech. vent. | Systemic corticosteroids | 0.79 (0.58 to 1.05) | Low | Low (exact) |
| Mech. vent. | Janus kinase inhibitors | 0.78 (0.56 to 1.04) | Moderate | Moderate (exact) |
| Mech. vent. | Remdesivir | 0.79 (0.60 to 1.01) | Low | Low (exact) |
| Mech. vent. | IL-6 blockers (no CS) | 0.58 (0.35 to 0.97) | High | Low (-2, OIS/CI ratio) |

: External concordance between `gradetrige` (Core GRADE 2/3 engine) and 18 published human WHO/BMJ GRADE panel ratings extracted verbatim from `PMC7390912` (actionable agreement 88.9%, within-1-tier 94.4%, weighted $\kappa = 0.458$). {#tbl-human}

---

## 5. Discussion, Limitations, and External Concordance Plan

### 5.1 Why GRADE-Aware Surveillance Outperforms Null-Flip Triage

The sharp divergence observed in Metapsy (Figure 4B) provides direct empirical evidence for why living-review triage must model GRADE certainty rather than statistical significance alone. Because psychotherapy interventions for adult depression typically produce moderate-to-large effects well above zero, newly published trials almost never cause the pooled CI to cross the null—yielding an inverted -2.0 percentage-point separation for traditional null-flip prediction. Yet nearly one-third (32.2%) of chronological waves still altered GRADE certainty or Santesso clinical statements by crossing the OIS, crossing the clinical MID ($\pm 0.24$ SMD), or introducing prediction-interval inconsistency. By propagating these exact Core GRADE 2 and 3 gates across every quadrature node, `gradetrige` achieved strong discrimination (+29.3 pp in Metapsy, +41.8 pp in COVID-NMA), textbook calibration (Figure 3), and 44%–57% immediate extraction workload savings at $\ge 89\%$ sensitivity (Figure 5).

### 5.2 Addressing Ground-Truth Circularity and Limitations

Two methodological limitations warrant explicit transparency:

1. **Deterministic reference transitions vs. longitudinal human panel minutes:** In the 157 chronological update waves, observed post-extraction transitions were evaluated using `audit_grade_update()` on the revealed trial data. While our external audit against 18 published human WHO/BMJ GRADE ratings (@tbl-human) confirms high actionable concordance (88.9%, 94.4% within one tier), prospective 6-month **shadow-mode** calibration (`log_human_decision()`, `evaluate_shadow_mode()`, `calibrate_shadow_thresholds()`) alongside partner HTA agencies or Cochrane editorial teams with blinded longitudinal human decisions remains the essential next step for operational deployment.
2. **MID specification and domain boundaries:** Triage probabilities are sensitive to the chosen clinical MID, especially for continuous outcomes. `gradetrige` mitigates silent miscalibration by flagging raw `MD` without a contextualized MID as `[LIMITED_APPLICABILITY]`, surfacing explicit assumptions in every report, and offering real-time MID sensitivity analysis. Similarly, qualitative signals outside statistical synthesis (emerging serious adverse events, regulatory withdrawals, obsolete comparators, or critical full-text bias) remain governed by the mandatory human checklist.

---

## 6. Declarations

**Use of generative AI.** Claude (Anthropic; Claude 5 model family, used through the Claude Code tool) and other generative AI tools were used in November and December 2026 to write and test code, run the analyses under the author's direction, and draft and edit the text and figures from the author's data. The author directed the work, reviewed all code, results and text, and is responsible for them.

**Related work by the author.** Phase 1 reuses the method of references [24] and [25], which are under evaluation or available as preprints; this manuscript makes no claim about that method beyond what those papers report.

## 7. Software Availability and Reproducibility

`gradetrige` v0.1.0 is open-source (MIT license) at `https://github.com/javier784/gradetrige`. The automated test suite, the 8 public anonymised reference cases (`evaluate_reference_benchmark()`), the 300-case `metafor` parity suite, and the dual-domain validation scripts are reproducible from standard R (>= 4.2) without proprietary software or external LLM APIs.

---

## References

1. Guyatt G, Zeng L, Brignardello-Petersen R, et al. Core GRADE 2: choosing the target of certainty rating and assessing imprecision. *BMJ*. 2025;389:e081904.
2. Guyatt G, Schandelmaier S, Brignardello-Petersen R, et al. Core GRADE 3: rating certainty of evidence—assessing inconsistency. *BMJ*. 2025;389:e081905.
3. Zeng L, Brignardello-Petersen R, Hultcrantz M, et al. GRADE Guidance 34: update on rating imprecision using a minimally contextualized approach. *J Clin Epidemiol*. 2022;150:216-224.
4. Schünemann HJ, Neumann I, Hultcrantz M, et al. GRADE Guidance 35: update on rating imprecision for assessing contextualized certainty of evidence and making decisions. *J Clin Epidemiol*. 2022;150:225-242.
5. Santesso N, Glenton C, Dahm P, et al. GRADE Guidelines 26: informative statements to communicate the findings of systematic reviews of interventions. *J Clin Epidemiol*. 2020;119:126-135.
6. Nikolakopoulou A, Higgins JPT, Papakonstantinou T, et al. CINeMA: An approach for assessing confidence in the results of a network meta-analysis. *PLoS Med*. 2020;17(4):e1003082.
7. Viechtbauer W. Conducting meta-analyses in R with the metafor package. *J Stat Softw*. 2010;36(3):1-48.
8. Hartung J, Knapp G. A refined method for the meta-analysis of controlled clinical trials with binary outcome. *Stat Med*. 2001;20(24):3875-3889.
9. Higgins JPT, Thompson SG, Spiegelhalter DJ. A re-evaluation of random-effects meta-analysis. *J R Stat Soc Ser A*. 2009;172(1):137-159.
10. Cuijpers P, Turner EH, Koole SL, van Dijke A, Smit F. What is the threshold for a clinically relevant effect? The case of major depressive disorders. *Depress Anxiety*. 2014;31(5):374-378.
11. COVID-NMA Initiative. Living systematic review on COVID-19 treatments and vaccines. Zenodo. 2023. doi:10.5281/zenodo.14965887.
12. Metapsy Project. Psychotherapy for Adult Depression (`data-depression-psyctr`). Zenodo. doi:10.5281/zenodo.7254845.
13. Siemieniuk RAC, Bartoszko JJ, Ge L, et al. Drug treatments for covid-19: living systematic review and network meta-analysis. *BMJ*. 2020;370:m2980 (PMC7390912).
14. Shojania KG, Sampson M, Ansari MT, Ji J, Doucette S, Moher D. How quickly do systematic reviews go out of date? A survival analysis. *Ann Intern Med*. 2007;147:224-233. doi:10.7326/0003-4819-147-4-200708210-00179
15. Garner P, Hopewell S, Chandler J, et al. When and how to update systematic reviews: consensus and checklist. *BMJ*. 2016;354:i3507. doi:10.1136/bmj.i3507
16. Sutton AJ, Cooper NJ, Jones DR, Lambert PC, Thompson JR, Abrams KR. Evidence-based sample size calculations based upon updated meta-analysis. *Stat Med*. 2007;26:2479-2500.
17. Sutton AJ, Donegan S, Takwoingi Y, Garner P, Gamble C, Donald A. An encouraging assessment of methods to inform priorities for updating systematic reviews. *J Clin Epidemiol*. 2009;62:241-251. doi:10.1016/j.jclinepi.2008.04.005
18. Roloff V, Higgins JPT, Sutton AJ. Planning future studies based on the conditional power of a meta-analysis. *Stat Med*. 2013;32:11-24. doi:10.1002/sim.5524
19. Langan D, Higgins JPT, Gregory W, Sutton AJ. Graphical augmentations to the funnel plot assess the impact of additional evidence on a meta-analysis. *J Clin Epidemiol*. 2012;65:511-519. doi:10.1016/j.jclinepi.2011.10.009
20. Takwoingi Y, Hopewell S, Tovey D, Sutton AJ. A multicomponent decision tool for prioritising the updating of systematic reviews. *BMJ*. 2013;347:f7191. doi:10.1136/bmj.f7191
21. Bashir R, Surian D, Dunn AG. The risk of conclusion change in systematic review updates can be estimated by learning from a database of published examples. *J Clin Epidemiol*. 2019;110:42-49. doi:10.1016/j.jclinepi.2019.02.015
22. Bashir R, Dunn AG, Surian D. A rule-based approach for automatically extracting data from systematic reviews and their updates to model the risk of conclusion change. *Res Synth Methods*. 2021;12:216-225. doi:10.1002/jrsm.1473
23. Núñez J. Five published signals for updating meta-analyses, applied and evaluated: an exploratory and confirmatory study of when they work and when they can be used at all. Preprint. Zenodo; 2026. doi:10.5281/zenodo.22050351
24. Núñez J. Predicting whether an update will change the statistical significance of a meta-analysis: development and registered validation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24684314
25. Núñez J. Predicting a change of statistical significance when meta-analyses are updated under restricted maximum likelihood and the Hartung-Knapp-Sidik-Jonkman interval: a registered evaluation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24763824
