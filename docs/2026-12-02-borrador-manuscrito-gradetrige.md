---
title: "Projecting GRADE Conclusion Changes Before Trial Extraction: Method, Internal Coherence, and Limits Against Human Ratings"
author: "Javier Núñez"
date: "2026-12-07"
format:
  typst:
    toc: false
    margin:
      x: 2.0cm
      y: 2.0cm
    fontsize: 10pt
    tbl-cap-location: top
---

Independent researcher, Colombia. ORCID 0009-0003-9770-4986. Correspondence: jnverbel@gmail.com

Preprint, version 1, 7 December 2026. Not peer reviewed.

## Abstract

**Background:** Pre-extraction updating signals for systematic reviews project whether new trials flip statistical significance, whereas GRADE conclusions combine effect magnitude against a minimal important difference (MID) with multi-domain certainty.

**Methods:** We projected GRADE statement changes from baseline studies and arriving sample sizes by deterministic quadrature under REML/HKSJ. Across 966 waves with changes defined by the same rules applied after extraction (internal coherence), we compared the projection with confidence-interval (CI) MID-crossing. Against human ratings, we tested post-extraction imprecision concordance in the *BMJ* COVID-19 living network meta-analysis and pre-extraction discrimination of certainty changes in Cochrane reviews. Analyses were not externally registered.

**Results:** Against rule-defined changes, the projection exceeded CI MID-crossing in three continuous cohorts (AUC differences +0.067 to +0.159) but not in binary COVID-19 mortality (+0.023, 95% CI −0.044 to +0.112). *BMJ* imprecision agreement was 95.9% (always rating down: 90.5%). In 138 held-out Cochrane outcomes (48 changes; 20 outcomes added after results for the first 118 were known), AUC was 0.611 (0.510 to 0.712). This missed the prespecified success criterion (lower bound above 0.60) and the 50-event minimum, and did not exceed CI-change projection (0.615) or the participant ratio (0.602). Calibration was poor (slope 0.080), and agreement with authors' updated certainty was 32.6% (linear κ 0.149).

**Conclusions:** Projecting GRADE rules before extraction is feasible and anticipates the rules' own output better than threshold crossing in continuous outcomes. We found no evidence that it predicts human certainty changes better than simpler signals; prospective evaluation is needed before use.

**Keywords:** GRADE; certainty of evidence; living systematic reviews; systematic review updating; meta-analysis; minimal important difference.

---

## 1. Introduction

Living systematic reviews (LSRs) and living clinical practice guidelines aim to keep clinical recommendations synchronized with emerging randomized controlled trials (RCTs), yet face a structural triage bottleneck: candidate trials accumulate faster than review teams can extract full texts, assess Risk of Bias 2 (RoB 2), update syntheses, and convene GRADE panels.

Quantitative signals to prioritize review updates have progressed from survival models of review obsolescence [14] and consensus checklists [15] to sample-size and conditional-power methods [16–18], extended funnel plots [19], multicomponent updating equations [20], and machine-learned models of conclusion change [21, 22]. Most recently, Alharbi and Stevenson [36] fine-tuned language models on 3,326 Cochrane review-update pairs to predict conclusion change from the review abstract and the abstracts of the new publications (test AUC 0.704, against 0.636 for a reimplementation of [22]); that task starts once the new trials' reported findings can be read, whereas ours uses only their sample sizes. Related methods show how an additional trial could alter a meta-analysis [19] or the economic decision built on it [38], or support evidence-based sample sizes for future trials [39]. Notably, when Sutton et al. [17] evaluated simulation-based updating power—alongside noting how the criterion reverses for already-significant meta-analyses and proposing prediction from the existing review alone as future work—they explicitly cautioned that statistical significance is an arbitrary criterion for updating decisions. Subsequent empirical studies confirmed that null-hypothesis flips poorly track clinical conclusion changes [22, 23]. In prior work we showed that whether an updated pooled confidence interval (CI) will change position relative to zero can be computed deterministically *before trial extraction* from baseline study estimates and arriving sample sizes ($N_{\text{new}}$), first under DerSimonian-Laird [24] and then under restricted maximum likelihood (REML) with Cochrane's Hartung-Knapp-Sidik-Jonkman (HKSJ) rule [25].

Extending pre-extraction projection from statistical significance to GRADE conclusions [1–5] is not a trivial change of scalar cut-off from zero to a minimal important difference ($\pm\delta_{\text{MID}}$). A threshold-shifted CI indicator depends only on the marginal updated CI endpoints, whereas a GRADE conclusion is a **discrete, multivariate, non-monotone functional** of the augmented synthesis $(\hat{\mu}_{K+M}, \text{CI}_{K+M}, \hat{\tau}^2_{K+M}, \text{PI}_{K+M}, N_{K+M}, w_{\text{new}})$. Adding large concordant trials can shift a GRADE statement *upward* by crossing the optimal information size (OIS) without altering CI boundaries relative to zero or $\pm\delta_{\text{MID}}$; conversely, adding discordant trials can shift certainty *downward* by widening the prediction interval ($\text{PI}_{K+M}$) across clinical thresholds while $\text{CI}_{K+M}$ still excludes zero. Moreover, human GRADE ratings themselves exhibit substantial inter-rater variability—especially on imprecision ($\kappa = 0.18\text{--}0.21$ [30]; overall trained-rater reliability $0.66\text{--}0.72$ [29]), with only 13% of Cochrane reviews stating explicit imprecision thresholds (author-vs.-handbook $\kappa = 0.43$ [31]), automated rating tools reaching $\kappa \approx 0.44$ or $F_1 \approx 0.50$ against independent raters [32, 33], and expert certainty ratings poorly predicting future effect stability ($C\text{-index } 0.56\text{--}0.58$ [34]).

Two further lines of work frame the contribution. First, rule-based rating of *existing* evidence is advancing quickly: the GRADE Working Group is developing GRADErater, an official tool built on expert-validated decision rules [37], and semi-automated rules have been applied within living network meta-analyses [40]. We do not propose a competing rating standard; our rules are one operationalisation, and the question here is whether such rules can be projected *before* new results are extracted. Second, certainty usually does not change when Cochrane reviews are updated: it was unchanged in 68.2% of 151 updated reviews [42] and in 71% of 7,461 updated questions [43], and changed more often when it was initially low or very low [41]. In our searches (last run 6 December 2026; not a systematic review) we found no published method that projects GRADE certainty or statements from the sample sizes of unextracted trials.

Here we introduce a joint pre-extraction predictive formulation for multi-domain GRADE transitions, measure how much the GRADE decision gates add, beyond a threshold-matched CI MID-crossing comparator on the same predictive distribution, when anticipating the rules' own post-extraction output, and evaluate the approach against human ratings across 966 chronological waves (internal rule coherence), 173 *BMJ* living network meta-analysis (LNMA) human ratings (post-extraction rule fidelity), and 284 longitudinal Cochrane *Summary of Findings* updates (146 development and 138 held-out binary outcomes; the held-out set, called "confirmatory" in the plan and file names, yielded 48 certainty changes against a prespecified minimum of 50 and is therefore reported descriptively). Open-source implementation details (`gradetrige` v0.1.0), governance guards, and numerical verification are provided in Appendix D.

---

## 2. Statistical and Decision-Theoretic Methodology

### 2.1 Joint Pre-Extraction Predictive Distribution Under Global REML and HKSJ

Consider $K$ baseline trials with effect estimates $y_i$, within-study sampling variances $v_i = \text{SE}_i^2$, and participant totals $N_i$ ($i = 1, \dots, K$). Under the random-effects model, the restricted log-likelihood for between-study variance $\tau^2 \ge 0$ is:

$$\ell_R(\tau^2) = -\frac{1}{2}\left[\sum_{i=1}^{K}\log(v_i + \tau^2) + \log\left(\sum_{i=1}^{K} w_i(\tau^2)\right) + \sum_{i=1}^{K} w_i(\tau^2)\left(y_i - \hat{\mu}(\tau^2)\right)^2\right]$$

where $w_i(\tau^2) = (v_i + \tau^2)^{-1}$ and $\hat{\mu}(\tau^2) = \sum_i w_i(\tau^2) y_i / \sum_i w_i(\tau^2)$. Because $\ell_R(\tau^2)$ can be multimodal in small or discordant meta-analyses, local derivative solvers occasionally converge to interior sub-optima. We locate the global maximizer $\hat{\tau}^2$ by scanning a scale-free logarithmic grid $\tau^2 \in \{0\} \cup \{s \cdot 10^g : g \in [-4, 4] \text{ by } 0.25\}$ ($s = \text{median}(v_i)$, extended by up to 60 doublings if $\partial\ell_R/\partial\tau^2 > 0$), bracketing every sign change of the score equation, refining all roots via Illinois regula falsi to relative tolerance `1e-13`, and evaluating $\ell_R$ directly at every candidate root and $\tau^2 = 0$. Following Cochrane's decision tree as implemented in RevMan [8, 25], when $\hat{\tau}^2 > 0$ and $K > 2$ we apply by default the untruncated HKSJ variance factor with $t_{K-1}$ quantiles (offering optional lower truncation $\max(1, q_{\text{HKSJ}})$ via `hksj_truncate = TRUE`), falling back to Wald intervals otherwise:

$$q_{\text{HKSJ}} = \frac{1}{K - 1}\sum_{i=1}^{K} w_i(\hat{\tau}^2)\left(y_i - \hat{\mu}(\hat{\tau}^2)\right)^2, \qquad \text{SE}_{\text{HKSJ}} = \sqrt{\frac{q_{\text{HKSJ}}}{\sum_{i=1}^{K} w_i(\hat{\tau}^2)}}$$

For $K > 2$, the $(1-\alpha)$ prediction interval is $\text{PI}_{1-\alpha} = \hat{\mu} \pm t_{K-2,\, 1-\alpha/2}(\hat{\tau}^2 + \widehat{\text{Var}}(\hat{\mu}))^{1/2}$ [9].

When bibliographic surveillance identifies $M$ arriving candidate trials with known sample sizes $\mathbf{N}_{\text{new}} = (N_{\text{new},1}, \dots, N_{\text{new},M})$ prior to full-text data extraction, expected within-study sampling variances are approximated from the baseline information-per-participant constant $\bar{c} = \frac{1}{K}\sum_{i=1}^K v_i N_i$ as $v_{\text{new}, j} = \bar{c} / N_{\text{new}, j}$ (aggregated into an information-equivalent variance $v_{\text{new,eq}} = (\sum_{j=1}^M v_{\text{new},j}^{-1})^{-1}$ for batched candidates). Rather than relying on Monte Carlo simulation, we evaluate the joint predictive distribution $\Pi(\cdot \mid \mathcal{D}_K, \mathbf{N}_{\text{new}})$ over a deterministic four-dimensional product grid of $30 \times 3 \times 101 \times 5 = \text{45,450}$ quadrature nodes [24, 25] parameterized by frozen empirical priors estimated once on the 2019 Cochrane development split [26] (full derivation and exact parameter values in Appendix B): (1) a 30-node Beta prior on true $I^2$ updated with Cochran's $Q$ via the Biggerstaff-Tweedie gamma likelihood [27]; (2) a 3-component normal scale mixture shrinking the pooled signal-to-noise ratio [28]; (3) a 101-node quantile grid over the standardized predictive effect; and (4) a 5-node discordant-trial variance-inflation mixture. At every node $r \in \{1, \dots, \text{45,450}\}$ with normalized quadrature weight $\pi_r$, global REML/HKSJ estimation is re-solved on the augmented $K + M$ synthesis, yielding the joint vector $\boldsymbol{\theta}_r = (\hat{\mu}_r, \text{CI}_r, \hat{\tau}^2_r, I^2_r, \text{PI}_r, N_{K+M}, w_{\text{new}, r})$, where $w_{\text{new}, r}$ is the random-effects weight share of the arriving trials.

### 2.2 Multi-Gate GRADE Functional and Threshold-vs.-Rule Decomposition

Let $\mathcal{T}$ denote the clinical decision threshold set—either symmetric/asymmetric MID boundaries $[\delta_{-}, \delta_{+}]$ on the absolute risk difference (derived from baseline control risk $p_0$ for `RR`/`OR`) or `SMD` scale, or $\{0\}$ (with optional equivalence zone $[-\epsilon, +\epsilon]$ [13]) when judged against the null. At each quadrature node $r$, a deterministic mapping $g(\boldsymbol{\theta}_r; \mathcal{P}_0)$ assigns an updated certainty tier $C_r \in \{\text{high}, \text{moderate}, \text{low}, \text{very\_low}\}$ and *GRADE Guidelines 26* informative statement $S_r$ [5] from baseline profile $\mathcal{P}_0$ (rule-by-rule provenance against primary GRADE guidance in Appendix A):

1. **Imprecision gate (*Core GRADE 2* [1], *GRADE Guidance 34* [3]):** Rates down $-1$ if $\text{CI}_r$ crosses one boundary of $\mathcal{T}$ and $-2$ if $\text{CI}_r$ spans both clinically important benefit and harm. When $\text{CI}_r$ excludes $\mathcal{T}$, information sufficiency is tested against the OIS: power-derived two-arm binary OIS ($\alpha = 0.05$, $\beta = 0.20$, relative risk reduction 25% from $p_0$) or the *Core GRADE 2* continuous rule of thumb ($\text{OIS} = 800$, i.e., 400 per arm [1, p. 6]), rating down $-2$ if $N_{K+M} < 0.30\,\text{OIS}$ and $-1$ if $N_{K+M} < \text{OIS}$. For large binary effects ($\text{RR} \le 0.70$ or $\ge 1.43$), $\text{CI}_{\text{hi}}/\text{CI}_{\text{lo}} \ge 2.5$ (`OR`) or $\ge 3.0$ (`RR`) triggers $-2$. Without $p_0$, a flagged relative fallback (default `RR` $0.80 / 1.25$) is applied.
2. **Inconsistency gate and the pre-extraction vs. post-extraction trade-off (*Core GRADE 3* [2]):** *Core GRADE 3* discourages rigid $I^2$ cut-offs in favour of visual forest-plot overlap of individual study CIs and point estimates on opposite sides of $\mathcal{T}$. We operationalise those exact forest-plot criteria (`core_grade3`) for single-outcome rating and post-extraction auditing. However, because pre-extraction quadrature summarizes $M$ arriving trials at the synthesis level without generating $M$ separate study-level CIs, pre-extraction projection necessarily uses a synthesis-level surrogate (`i2_pi`) that rates down $-1$ only when *both* $I^2_r \ge 0.50$ and $\text{PI}_r$ spans $\mathcal{T}$ (capped at $-1$ per *Core GRADE 3*).
3. **Counterfactual RoB dilution and *GRADE 26* magnitude tiers:** Baseline RoB penalty $R_0 \in \{0, -1, -2\}$ is held fixed under `status_quo`, diluted to $\text{round}((1 - w_{\text{new},r}) R_0)$ under `optimistic_new`, or incremented by $-1$ if $w_{\text{new},r} \ge 0.30$ under `pessimistic_new` (an own rounding heuristic distinct from CINeMA's contribution matrix [6]). Effect magnitude (`trivial`, `small`, `moderate`, `large`) is classified from $\hat{\mu}_r$ against user-supplied cut-offs or flagged defaults ($2.5\times$ and $5\times$ MID) and paired with $C_r$ (`very_low` collapsed) to form statement $S_r$ [5].

Crucially, evaluating three functionals on the **exact same quadrature weights** $\{\pi_r\}$ separates threshold shifting from GRADE decision gates:

$$p_{\text{null-CI}} = \sum_{r=1}^{\text{45,450}} \pi_r \, \mathbb{I}\left(\text{pos}(\text{CI}_r, \{0\}) \neq \text{pos}(\text{CI}_0, \{0\})\right), \qquad p_{\text{MID-CI}} = \sum_{r=1}^{\text{45,450}} \pi_r \, \mathbb{I}\left(\text{pos}(\text{CI}_r, \mathcal{T}) \neq \text{pos}(\text{CI}_0, \mathcal{T})\right),$$

$$p_{\text{GRADE}} = \sum_{r=1}^{\text{45,450}} \pi_r \, \mathbb{I}\left(S_r \neq S_0\right), \qquad p_{\Delta C} = 1 - \sum_{r=1}^{\text{45,450}} \pi_r \, \mathbb{I}\left(C_r = C_0\right),$$

where $\text{pos}(\text{CI}, \mathcal{T})$ encodes which boundaries of $\mathcal{T}$ lie below, inside, or above $\text{CI}$. Any discrimination gain of $p_{\text{GRADE}}$ over $p_{\text{null-CI}}$ decomposes additively into a **threshold effect** $\text{AUC}(p_{\text{MID-CI}}) - \text{AUC}(p_{\text{null-CI}})$ and an **intrinsic GRADE-gate effect** $\text{AUC}(p_{\text{GRADE}}) - \text{AUC}(p_{\text{MID-CI}})$ (@fig-diverge). Theory predicts that when baseline information already satisfies $N_K \gg \text{OIS}$ and $\text{PI}_0$ is stable, $p_{\text{GRADE}}$ collapses onto $p_{\text{MID-CI}}$; conversely, when $N_K < \text{OIS}$ or heterogeneity spans clinical thresholds, the OIS, PI, and magnitude gates carry substantial additional signal. Numerical parity against `metafor::rma.uni()` [7] (`< 1e-8` across 300 meta-analyses), C++ vs. R equivalence (`< 1e-10`), and single-core runtime (median 0.34 s per 45,450-node projection) are detailed in Appendix D.

![Pre-extraction divergence between multi-gate GRADE statement shift probability ($p_{\text{GRADE}}$) and statistical CI null-flip probability ($p_{\text{null-CI}}$) across candidate trial sample sizes (Panel A), and decomposition into GRADE upgrade versus downgrade probabilities (Panel B).](figuras/fig1-sensitivity-divergence.png){#fig-diverge}

---

## 3. Empirical Evaluation

All empirical confidence intervals use a single cluster-bootstrap seed (`20261202`, 2,000 replicates clustered by drug, comparison, or Cochrane review). We distinguish four evaluation layers: (3.1) internal pre-extraction rule coherence on COVID-NMA and Metapsy against both $p_{\text{null-CI}}$ and the fair comparator $p_{\text{MID-CI}}$; (3.2) post-extraction concordance against human panel imprecision ratings in the *BMJ* COVID-19 LNMA; (3.3) longitudinal pre-extraction discrimination against human certainty changes in Cochrane *Summary of Findings* tables; and (3.4) out-of-sample multi-discipline expansion (711 waves/updates) and MID sensitivity sweeps.

**Timing of plans and data access.** None of these analyses was externally registered. A general protocol for Sections 3.2 and 3.3 was committed to version control on 2 December 2026, before any engine output was computed on the human-labelled sets. Three qualifications apply. (i) *BMJ*: the panel's published ratings had already been extracted and read when the protocol was written, and the equivalence-margin option had been added to the engine after that extraction, to represent the panel's published rule. (ii) Cochrane source: the protocol planned to read certainty from abstracts; during development this was replaced by *Summary of Findings* tables, with a separate plan dated 5 December. That plan states that it was written before the held-out labels were opened, but it first entered version control in the same commit as the held-out results, so the repository cannot independently verify the order. (iii) Amendment: after the results for the first 118 held-out outcomes (39 changes) were known, the plan was amended to add a fourth, full-text PDF origin because the 50-event minimum had not been reached. The amendment states that the 20 added outcomes had not been opened when it was written; it too was first committed together with the results. The engine rules, comparators, and both configurations were unchanged.

### 3.1 Internal Coherence and Threshold-vs.-Rule Decomposition (COVID-NMA and Metapsy)

We reconstructed 255 chronological updating waves from two open living-review archives:

1. **COVID-NMA (`RR`, 28-day all-cause mortality [11]):** 9 drug comparisons vs. placebo/standard care with $\ge 5$ RCTs (97 unique RCTs, $N =$ 65,449), ordered by `Date_Add`, yielding **62 waves** (12 post-extraction rule shifts, 19.4%; clinical MID $\pm 2\%$ absolute RD).
2. **Metapsy (`SMD`, adult depression psychotherapy [12]):** 21 comparisons with $\ge 6$ post-treatment RCTs (466 unique RCTs, $N =$ 54,822), ordered by publication year against the published clinical MID ($\pm 0.24$ `SMD` [10]), yielding **193 waves** (60 shifts, 31.1%).

Because the reference transition here is evaluated post-extraction by the deterministic rule engine (`audit_grade_update()`), high absolute AUCs reflect internal pre-extraction coherence rather than agreement with human panels; the primary methodological test is therefore the paired contrast $p_{\text{GRADE}} - p_{\text{MID-CI}}$ (@tbl-dual, @tbl-cal, and Figures 2–4).

| Metric (95% cluster-bootstrap CI) | Cohort 1: COVID-NMA (Binary `RR`) | Cohort 2: Metapsy (Continuous `SMD`) |
| --- | --- | --- |
| Clinical comparisons / unique RCTs / $N$ | 9 drugs / 97 RCTs / 65,449 | 21 comparisons / 466 RCTs / 54,822 |
| Chronological waves / rule-defined shifts | 62 / 12 (19.4%) | 193 / 60 (31.1%) |
| Multi-gate GRADE projection ($p_{\text{GRADE}}$) AUC | **0.932** (0.697 to 0.996) | **0.848** (0.778 to 0.904) |
| $p_{\text{GRADE}}$ Brier / ref Brier / BSS | 0.091 / 0.156 / **0.415** (−0.208 to 0.661) | 0.141 / 0.214 / **0.344** (0.207 to 0.461) |
| $p_{\text{GRADE}}$ calibration intercept / slope | −0.580 / 1.675 | 0.019 / 0.860 |
| Leave-one-comparison-out sens. / spec. / deferred | 75.0% / 86.0% / 74.2% | 83.3% / 66.9% / 51.3% |
| Fair comparator: **CI MID-crossing** ($p_{\text{MID-CI}}$) AUC | **0.908** (0.708 to 0.980) | **0.740** (0.687 to 0.792) |
| Fair comparator: **CI MID-crossing** ($p_{\text{MID-CI}}$) BSS | 0.352 (−0.073 to 0.541) | 0.111 (−0.011 to 0.212) |
| Comparator: CI null-flip ($p_{\text{null-CI}}$) AUC | 0.761 (0.559 to 0.868) | 0.639 (0.552 to 0.711) |
| Comparator: CI null-flip ($p_{\text{null-CI}}$) BSS | 0.027 (−0.258 to 0.188) | −0.148 (−0.287 to −0.052) |
| Comparator AUC: participant ratio / study ratio | 0.788 (0.605–0.944) / 0.673 (0.487–0.779) | 0.642 (0.539–0.738) / 0.672 (0.587–0.749) |
| **Intrinsic GRADE-gate gain ($\Delta\text{AUC}$ vs. $p_{\text{MID-CI}}$)** | +0.023 (−0.044 to +0.112) | **+0.109** (+0.034 to +0.164) |
| Total gain ($\Delta\text{AUC}$ vs. $p_{\text{null-CI}}$) | +0.171 (−0.050 to +0.355) | **+0.210** (+0.126 to +0.297) |
| $\Delta\text{AUC}$ vs. participant / study ratio | +0.143 (−0.113–0.304) / **+0.258** (0.121–0.373) | **+0.206** (0.088–0.303) / **+0.177** (0.088–0.257) |

: Pre-extraction internal coherence and threshold-vs.-rule decomposition across 255 chronological waves (`seed = 20261202`). {#tbl-dual}

The empirical decomposition confirms the theoretical prediction of Section 2.2. In COVID-NMA, where platform trials rapidly push cumulative $N$ past the binary OIS, shifting the CI threshold from zero to $\pm 2\%$ RD accounts for nearly the entire improvement ($0.761 \to 0.908$; GRADE gates add $+0.023$, 95% CI $-0.044$ to $+0.112$). In Metapsy psychotherapy, where moderate-sized trials accumulate away from zero under substantial heterogeneity, threshold shifting raises AUC by $+0.101$ ($0.639 \to 0.740$) and the OIS, PI inconsistency, and magnitude gates contribute an additional statistically significant **+0.109 AUC** ($+0.034$ to $+0.164$) and $+0.233$ BSS ($0.111 \to 0.344$). Calibration across fixed 0.20 predicted-probability bins was close to ideal in Metapsy (intercept $0.019$, slope $0.860$) but under-dispersed in COVID-NMA (intercept $-0.580$, slope $1.675$) due to sparse events ($12/62$; @tbl-cal).

| Fixed Predicted-Probability Bin | COVID-NMA Mean Pred / Obs ($n$) | Metapsy Mean Pred / Obs ($n$) |
| --- | --- | --- |
| `[0.0, 0.2]` | 5.5% / 0.0% ($n = 33$) | 5.5% / 4.8% ($n = 83$) |
| `(0.2, 0.4]` | 29.4% / 18.2% ($n = 11$) | 27.4% / 30.8% ($n = 39$) |
| `(0.4, 0.6]` | 46.3% / 16.7% ($n = 6$) | 50.7% / 43.6% ($n = 39$) |
| `(0.6, 0.8]` | 67.2% / 80.0% ($n = 10$) | 67.6% / 78.9% ($n = 19$) |
| `(0.8, 1.0]` | 85.1% / 50.0% ($n = 2$) | 89.6% / 92.3% ($n = 13$) |

: Pre-extraction probability calibration across fixed 0.20 predicted-probability bins. {#tbl-cal}

![Pre-extraction probability calibration across fixed 0.20 probability bins with 95% Wilson intervals in COVID-NMA (Panel A, intercept −0.580, slope 1.675) and Metapsy (Panel B, intercept 0.019, slope 0.860).](figuras/fig2-dual-calibration.png)

![Pre-extraction AUC decomposition comparing multi-gate `gradetrige` ($p_{\text{GRADE}}$) against fair CI MID-crossing ($p_{\text{MID-CI}}$), CI null-flip ($p_{\text{null-CI}}$), participant ratio, and study ratio in COVID-NMA (Panel A) and Metapsy (Panel B).](figuras/fig3-discrimination-comparison.png)

![Editorial decision curves displaying sensitivity for rule-defined GRADE shifts alongside the proportion of waves deferred across triage probability thresholds in COVID-NMA (Panel A) and Metapsy (Panel B).](figuras/fig4-decision-workload-curve.png)

### 3.2 Post-Extraction Concordance With Explicit Human Panel Rules (*BMJ* Living NMA)

To verify whether our imprecision gate reproduces human panel judgements *post-extraction* when the panel's quantitative rule is stated, we evaluated archived supplements of versions 1, 2, 4, and 5 of the *BMJ* COVID-19 LNMA (Siemieniuk et al. [13]; version 3 had no archived supplement) using `target = "null"`, `equivalence_margin = 0.02` ($\pm 2\%$ RD equivalence zone), derived baseline risks (mortality: 330/1,000 in v1–v2, 130/1,000 in v4–v5; mechanical ventilation: 116/1,000), and the panel's published non-imprecision downgrades. Because network credible intervals are already estimated and non-imprecision domains are taken from the supplement, this test measures **post-extraction imprecision rule fidelity**, not pre-extraction forecasting or multi-domain rating (@tbl-bmj).

| Subset ($n$) | Human imprecision base rate | 2×2 counts (TP / TN / FP / FN) | Exact agreement / PABAK | Cohen's $\kappa$ (95% CI) | 4-tier certainty linear $\kappa$ (95% CI) | Imprecision levels (0–3) linear $\kappa$ |
| --- | --- | --- | --- | --- | --- | --- |
| **Primary: v1, v2, v4** (74) | 90.5% (67/74) | 65 / 6 / 1 / 2 | **95.9%** / **0.919** | 0.778 (0.000 to 1.000) | 0.607 (0.367 to 0.771) | 0.571 (0.194 to 0.764) |
| Sensitivity: v5 (99) | 93.9% (93/99) | 92 / 5 / 1 / 1 | 98.0% / 0.960 | 0.823 (0.260 to 1.000) | 0.591 (0.389 to 0.746) | 0.327 (0.038 to 0.531) |
| Combined (173) | 92.5% (160/173) | 157 / 11 / 2 / 3 | 97.1% / 0.942 | 0.799 (0.469 to 0.944) | 0.598 (0.419 to 0.738) | 0.434 (0.139 to 0.627) |

: Post-extraction imprecision concordance against published *BMJ* living NMA human ratings (cluster bootstrap by drug). {#tbl-bmj}

Because 90.5% ($67/74$) of primary comparisons were rated down for imprecision by the panel, a trivial "always rate down" rule already reaches 90.5% raw agreement and makes unadjusted $\kappa$ imprecise (95% CI $0.000$ to $1.000$). The critical check is specificity on the non-imprecise comparisons: the rule spared **6/7 (85.7%)** primary comparisons ($11/13 = 84.6\%$ combined) while identifying $65/67$ ($97.0\%$) imprecise comparisons (prevalence- and bias-adjusted $\kappa$ [PABAK] $= 0.919$). Linear $\kappa$ across 0–3 imprecision levels was lower ($0.571$ primary, $0.327$ in v5) because the *BMJ* methods fixed a threshold for rating down once, leaving $-2$ vs. $-3$ to panel judgement [3, 13]. Across 18 consecutive version pairs with supplements in both versions, certainty transitions agreed with published text transitions in $13/18$ ($72.2\%$) and supplement transitions in $15/18$ ($83.3\%$).

### 3.3 Longitudinal Pre-Extraction Validation in Cochrane *Summary of Findings* Tables

To test pre-extraction anticipation of longitudinal human GRADE revisions, we linked consecutive binary Cochrane meta-analyses (`RR` or `OR`) to *Summary of Findings* (SoF) certainty tiers and domain footnotes across four origins: 2019 CDSR snapshot updates (`snapshot`), post-2019 RevMan pairs (`post_2019`), pre-2019 year-reconstructed pairs (`reconstructed`), and consecutive 2013+ full-text PDF pairs verified against printed RevMan totals (`pdf`). The first three origins were analysed first and yielded 118 held-out outcomes with 39 certainty changes, below the prespecified 50-event minimum. **With those results known**, we amended the plan to add `pdf` pairs (20 further outcomes, 9 changes; Section 3, *Timing of plans and data access*). The resulting four-origin set has **138 outcomes with 48 changes** across 74 reviews, still two events short. Under the protocol, a set with fewer than 50 events is descriptive and its hypotheses are not tested; we therefore report estimates and intervals without confirmatory claims, and give the three-origin and `pdf` results separately.

In the **development set**, our primary evaluation analysed 146 of 147 eligible outcomes (one `pdf` outcome had $< 2$ estimable baseline studies after excluding double-zero trials; 63 certainty changes; 44 two-domain changes among 127 outcomes with complete footnotes), while candidate-rule tuning compared eight configurations on the 145 outcomes with $\ge 2$ estimable studies in both versions. **Selection-rule sensitivity:** under our pre-specified unweighted average $(\text{AUC}_{\text{two-domain}} + \kappa_{\text{imprecision, base}})/2$, relative fallback `rr_075` ranked first ($0.395 = [0.637 + 0.153]/2$) ahead of default `rd_1pct` ($0.382 = [0.677 + 0.088]/2$). Because AUC has chance at $0.5$ whereas $\kappa$ has chance at $0$, chance-rescaling via $((2\,\text{AUC}_{\text{two-domain}} - 1) + \kappa_{\text{imprecision, base}})/2$ reverses this order in favour of `rd_1pct` ($0.221$ vs. $0.213$); carrying `rd_1pct` as primary and `rr_075` as secondary into the confirmatory set therefore bracketed both extremes. We also queried Google's single-pass probabilistic classifier `gemini-decision-1` [35] with matched structured JSON inputs (Appendix C; @tbl-cochrane and Figure 5).

| Set and Pre-Extraction Predictor | Outcomes / Events | Overall Certainty Change AUC (95% CI) | $\Delta\text{AUC}$ vs. `rd_1pct` (95% CI) | Two-Domain Change AUC (95% CI) | Brier / BSS |
| --- | --- | --- | --- | --- | --- |
| **Development, 4 origins** (`rd_1pct`, default) | 146 / 63 | **0.631** (0.537 to 0.720) | — | **0.672** (0.563 to 0.768) | 0.284 / −0.157 |
| Development, 4 origins (`rr_075`, $n = 145$) | 145 / 63 | 0.589 | — | 0.637 | — |
| Development, 4 origins ($p_{\text{null-CI}}$) | 146 / 63 | 0.579 (0.474 to 0.667) | +0.052 (−0.014 to +0.128) | 0.632 (0.516 to 0.742) | — |
| Development, 4 origins (participant ratio) | 146 / 63 | 0.593 (0.495 to 0.689) | +0.038 (−0.071 to +0.149) | 0.664 (0.530 to 0.773) | — |
| Development, 4 origins (baseline certainty, post hoc) | 146 / 63 | 0.608 (0.515 to 0.695) | +0.023 (−0.112 to +0.160) | — | — |
| Development, 4 origins (`gemini-decision-1`) | 146 / 63 | 0.561 (0.459 to 0.661) | +0.070 (−0.034 to +0.182) | 0.638 (0.515 to 0.746) | 0.267 / −0.086 |
| **Confirmatory, 4 origins** (`rd_1pct`, primary) | 138 / 48 | **0.611** (0.510 to 0.712) | — | 0.559 (0.458 to 0.663) | 0.259 / −0.140 |
| **Confirmatory, 4 origins** (`rr_075`, secondary) | 138 / 48 | **0.648** (0.567 to 0.732) | — | 0.574 (0.466 to 0.676) | — |
| Confirmatory, 4 origins ($p_{\text{null-CI}}$) | 138 / 48 | 0.615 (0.513 to 0.718) | −0.004 (−0.082 to +0.075) | 0.598 (0.496 to 0.699) | — |
| Confirmatory, 4 origins (participant ratio) | 138 / 48 | 0.602 (0.486 to 0.704) | +0.010 (−0.108 to +0.128) | 0.630 (0.509 to 0.741) | — |
| Confirmatory, 4 origins (study ratio) | 138 / 48 | 0.593 (0.481 to 0.697) | +0.018 (−0.071 to +0.118) | — | — |
| Confirmatory, 4 origins (baseline certainty, post hoc) | 138 / 48 | 0.529 (0.423 to 0.632) | +0.082 (−0.047 to +0.211) | — | — |
| Confirmatory, 4 origins (`gemini-decision-1`) | 138 / 48 | 0.551 (0.438 to 0.657) | +0.060 (−0.059 to +0.185) | 0.604 (0.480 to 0.726) | 0.236 / −0.039 |

: Pre-extraction discrimination of human GRADE certainty changes in Cochrane *Summary of Findings* tables ($\Delta\text{AUC} > 0$ favours `rd_1pct`; in development, `rd_1pct` two-domain AUC is 0.672 on $n = 146$ and 0.677 on the $n = 145$ subset with $\ge 2$ estimable studies in both versions). {#tbl-cochrane}

![Confirmatory Cochrane *Summary of Findings* validation across four origins ($n = 138$, 48 human certainty changes): Panel A compares `rr_075` and `rd_1pct` against statistical comparators and `gemini-decision-1`; Panel B disaggregates `rd_1pct` AUC by case origin.](figuras/fig5-cochrane-confirmatory.png)

Five findings stand out in the held-out set:

- **The prespecified success criteria were not met:** Discrimination was modest (`rd_1pct` AUC $0.611$, 95% CI $0.510$ to $0.712$; `rr_075` $0.648$, $0.567$ to $0.732$), and neither lower confidence bound exceeded the prespecified $0.60$ (in the three-origin subset analysed before the amendment, $n = 118$, 39 changes: `rd_1pct` $0.657$ [$0.562\text{--}0.761$], `rr_075` $0.691$ [$0.603\text{--}0.781$]). No paired difference excluded zero: the projection did not exceed $p_{\text{null-CI}}$ ($-0.004$, $-0.082$ to $+0.075$), the participant ratio ($+0.010$, $-0.108$ to $+0.128$), the study ratio ($+0.018$, $-0.071$ to $+0.118$), or `gemini-decision-1` ($+0.060$, $-0.059$ to $+0.185$).
- **Baseline certainty alone (post hoc):** Because low-certainty evidence has been reported to change more often than high-certainty evidence [41], we added the authors' baseline certainty as a single-variable comparator after the results were known, with the direction fixed from that report (lower certainty, more change) and no fitting. Certainty changed in 34/61 low or very low and 29/85 moderate or high outcomes in development (55.7% vs. 34.1%), but in 22/62 and 26/76 in the held-out set (35.5% vs. 34.2%), where its AUC was $0.529$ ($0.423$ to $0.632$). The paired difference favoured the projection but included zero ($+0.082$, $-0.047$ to $+0.211$).
- **Extraction audit of the `pdf` origin and non-statistical revisions:** In the `pdf` origin ($n = 20$ confirmatory, 9 events, AUC $0.394$ [$0.137\text{--}0.716$]; $n = 25$ development, 13 events, AUC $0.474$), even post-extraction observed CI changes yielded AUC $0.510$ and $0.538$. A dedicated extraction audit confirmed that $20/20$ confirmatory and $26/26$ extracted development `pdf` cases ($25$ analysed after the single double-zero baseline exclusion above) had valid positive arm counts reproducing printed RevMan pooled estimates and unique SoF rows within $\pm 0.011$; however, **5/8 (62.5%)** confirmatory and **9/13 (69.2%)** development `pdf` certainty shifts with complete footnotes had *zero change* in rated imprecision or inconsistency (driven solely by RoB, indirectness, or reassessment; across all 138 confirmatory cases, $18/44$ [$40.9\%$] shifts were purely non-statistical). While $n = 20$ is too small to pinpoint an origin-specific ceiling, this audit makes PDF count-parsing errors an unlikely explanation; the share of non-statistical revisions is a plausible one, which we did not test.
- **Calibration and agreement on updated certainty:** Predicted probabilities were poorly calibrated (intercept $0.759$, 95% CI $0.038$ to $1.525$; slope $0.080$, $-0.005$ to $0.248$, where 1 is ideal; BSS $-0.140$, $-0.347$ to $0.041$) and should not be read as absolute risks in this setting. When the engine rated the updated evidence *after* extraction, its certainty level matched the authors' in only 32.6% of outcomes (25.8% to 39.0%; linear $\kappa = 0.149$, $0.046$ to $0.246$).
- **Domain concordance:** Across 132 confirmatory outcomes with footnotes, linear $\kappa$ with Cochrane authors was moderate for inconsistency ($0.490$ baseline, $87.1\%$ exact; $0.525$ updated) and low for imprecision ($0.099 / 0.119$ under `rd_1pct`; $0.136 / 0.167$ under `rr_075`), in line with the author-vs.-handbook disagreement on imprecision reported by Castellini et al. [31].

### 3.4 Out-of-Sample Multi-Discipline Expansion and MID Sensitivity

To test whether internal coherence generalises across clinical specialties without prior-estimation leakage, we evaluated **711 additional out-of-sample waves and update pairs** across five cohorts, strictly excluding the `development` partition used to fit Phase 1 priors and the 150 Cochrane feasibility reviews: (i) 15 open-licence Metapsy mental-health conditions excluding adult depression (80 comparisons, 479 waves, `SMD`, MID $\pm 0.24$), (ii) 130 out-of-sample multi-discipline Cochrane continuous updates across 62 reviews (`SMD`, MID $\pm 0.20$), and COVID-NMA (iii) serious/any adverse events (`RR`, MID $\pm 5\%$), (iv) clinical improvement (`RR`, MID $\pm 5\%$), and (v) time to clinical recovery (`HR`, null target). As in Section 3.1, the reference change is defined by the engine's own rules, so "out-of-sample" refers to the data used to fit the priors, not to human judgement. Across both continuous cohorts, $p_{\text{GRADE}}$ discriminated rule-defined changes better than **both** $p_{\text{null-CI}}$ and the fair comparator $p_{\text{MID-CI}}$ (@tbl-expanded and Figure 6A).

| Out-of-Sample Cohort (Measure) | Groups / Waves (Shifts) | $p_{\text{GRADE}}$ AUC (95% CI) | $p_{\text{MID-CI}}$ AUC | $p_{\text{null-CI}}$ AUC | $\Delta\text{AUC}$ vs. $p_{\text{MID-CI}}$ (95% CI) | $\Delta\text{AUC}$ vs. $p_{\text{null-CI}}$ (95% CI) |
| --- | --- | --- | --- | --- | --- | --- |
| Metapsy 15 open conditions (`SMD`) | 80 / 479 (138) | **0.858** (0.823 to 0.889) | 0.700 (0.640 to 0.757) | 0.543 (0.483 to 0.605) | **+0.159** (+0.106 to +0.216) | **+0.315** (+0.245 to +0.379) |
| Cochrane out-of-sample (`SMD`) | 62 / 130 (65) | **0.767** (0.669 to 0.848) | 0.701 (0.594 to 0.794) | 0.613 (0.497 to 0.719) | **+0.067** (+0.007 to +0.139) | **+0.154** (+0.040 to +0.273) |
| COVID-NMA adverse events (`RR`) | 9 / 55 (14) | **0.800** (0.667 to 0.914) | 0.815 (0.687 to 0.925) | 0.612 (0.459 to 0.751) | −0.016 (−0.135 to +0.068) | **+0.187** (+0.056 to +0.346) |
| COVID-NMA improvement (`RR`) | 6 / 33 (7) | **0.819** (0.744 to 0.935) | 0.824 (0.748 to 0.917) | 0.591 (0.197 to 0.837) | −0.005 (−0.103 to +0.065) | +0.228 (−0.074 to +0.697) |
| COVID-NMA time-to-recovery (`HR`) | 6 / 14 (7) | **0.837** (0.423 to 1.000) | 0.378 (0.106 to 0.778) | 0.378 (0.106 to 0.778) | +0.459 (−0.083 to +0.756) | +0.459 (−0.083 to +0.756) |

: Out-of-sample multi-discipline internal coherence comparing $p_{\text{GRADE}}$ against fair CI MID-crossing ($p_{\text{MID-CI}}$) and CI null-flip ($p_{\text{null-CI}}$; `seed = 20261202`). {#tbl-expanded}

Across MID sensitivity sweeps (`seed = 20261202`; @tbl-mid and Figures 6B–6C), $p_{\text{GRADE}}$ preserved a statistically significant **+0.093 to +0.129 AUC** advantage over $p_{\text{MID-CI}}$ across every Metapsy `SMD` cut-off ($\pm 0.15$ to $\pm 0.50$), whereas misspecifying the *BMJ* equivalence margin from $\pm 2\%$ to $\pm 5\%$ reduced human imprecision agreement from 95.9% to 79.7%.

| Cohort & Threshold | Shifts / $n$ | $p_{\text{GRADE}}$ AUC or Agreement | $p_{\text{MID-CI}}$ AUC or PABAK | $\Delta\text{AUC}$ vs. $p_{\text{MID-CI}}$ (95% CI) | $\Delta\text{AUC}$ vs. $p_{\text{null-CI}}$ (95% CI) |
| --- | --- | --- | --- | --- | --- |
| COVID-NMA (`RR`) MID ±1% | 16 / 62 | 0.876 (0.675 to 0.932) | 0.772 (0.509 to 0.905) | +0.105 (−0.008 to +0.283) | **+0.173** (+0.037 to +0.372) |
| COVID-NMA (`RR`) MID ±2% (base) | 12 / 62 | 0.932 (0.697 to 0.996) | 0.908 (0.708 to 0.980) | +0.023 (−0.044 to +0.112) | +0.171 (−0.050 to +0.355) |
| COVID-NMA (`RR`) MID ±3% | 15 / 62 | 0.874 (0.647 to 0.944) | 0.881 (0.700 to 0.944) | −0.007 (−0.073 to +0.016) | **+0.244** (+0.077 to +0.387) |
| COVID-NMA (`RR`) MID ±5% | 13 / 62 | 0.896 (0.673 to 0.955) | 0.890 (0.597 to 0.950) | +0.006 (−0.037 to +0.103) | **+0.233** (+0.104 to +0.477) |
| Metapsy (`SMD`) MID ±0.15 | 65 / 193 | 0.902 (0.846 to 0.943) | 0.773 (0.691 to 0.845) | **+0.129** (+0.069 to +0.198) | **+0.178** (+0.112 to +0.259) |
| Metapsy (`SMD`) MID ±0.20 | 58 / 193 | 0.861 (0.781 to 0.919) | 0.768 (0.678 to 0.841) | **+0.093** (+0.033 to +0.174) | **+0.179** (+0.103 to +0.272) |
| Metapsy (`SMD`) MID ±0.24 (base) | 60 / 193 | 0.848 (0.778 to 0.904) | 0.740 (0.687 to 0.792) | **+0.109** (+0.034 to +0.164) | **+0.210** (+0.126 to +0.297) |
| Metapsy (`SMD`) MID ±0.30 | 52 / 193 | 0.873 (0.817 to 0.909) | 0.776 (0.670 to 0.844) | **+0.097** (+0.042 to +0.172) | **+0.198** (+0.112 to +0.308) |
| Metapsy (`SMD`) MID ±0.50 | 49 / 193 | 0.808 (0.733 to 0.881) | 0.686 (0.582 to 0.787) | **+0.122** (+0.044 to +0.214) | **+0.207** (+0.127 to +0.312) |
| *BMJ* human ($n = 74$) none / ±1% / ±2% | — | Agreement 95.9% (65 TP, 6 TN) | PABAK 0.919 ($\kappa = 0.778$) | — | — |
| *BMJ* human ($n = 74$) ±3% / ±5% | — | Agreement 91.9% / 79.7% | PABAK 0.838 / 0.595 | — | — |

: Sensitivity of discrimination and human imprecision concordance across MID and equivalence-margin thresholds (`seed = 20261202`). {#tbl-mid}

![Out-of-sample expanded validation across 711 waves/updates (Panel A) and separate-axis MID sensitivity sweeps in Metapsy `SMD` (Panel B) and COVID-NMA `RD` (Panel C), comparing `gradetrige` ($p_{\text{GRADE}}$) against CI MID-crossing ($p_{\text{MID-CI}}$) and CI null-flip ($p_{\text{null-CI}}$).](figuras/fig6-mid-sensitivity-and-expanded.png)

---

## 4. Discussion and Limitations

### 4.1 What the Projection Anticipates, and What It Does Not

Decomposing pre-extraction surveillance against a threshold-matched CI MID-crossing comparator alongside human GRADE benchmarks identifies three distinct regimes:

1. **Moderate-information continuous syntheses with explicit MIDs (rule-defined changes only):** Replacing zero with $\pm\delta_{\text{MID}}$ explains roughly half of the gain over null-crossing, while integrating OIS, prediction-interval inconsistency, and magnitude gates over the joint predictive synthesis adds a statistically significant **+0.067 to +0.159 AUC** across adult depression, 15 additional mental-health conditions, and out-of-sample Cochrane continuous reviews. Because the predictor and the reference share the same gates, some advantage over a comparator without them is expected; the result quantifies how much of the rules' output is predictable before extraction, not clinical value. Conversely, in high-information binary networks where cumulative $N$ rapidly exceeds the OIS (COVID-NMA), $p_{\text{MID-CI}}$ alone captures almost the entire signal.
2. **Post-extraction fidelity to explicit panel rules:** When a guideline panel specifies its quantitative imprecision threshold (*BMJ* LNMA $\pm 2\%$ equivalence zone), our imprecision gate reproduced 95.9%–98.0% of binary ratings, sparing 6/7 non-imprecise primary comparisons despite a 90.5% base rate (PABAK $0.919$). This supports post-extraction fidelity to a stated imprecision rule, not pre-extraction forecasting; in the broader literature, trained-rater GRADE reliability is $0.66\text{--}0.72$ [29] while domain-level imprecision $\kappa$ is $0.18\text{--}0.21$ [30] and automated tools achieve $\kappa \approx 0.44$ or $F_1 \approx 0.50$ against independent raters [32, 33].
3. **Historical binary Cochrane updates:** Where reviews are judged against the null with unstated imprecision criteria [31] and frequent non-statistical revisions (40.9% of confirmatory shifts involved zero change in rated imprecision or inconsistency), default `rd_1pct` (AUC $0.611$) did no better than $p_{\text{null-CI}}$ ($0.615$) or the participant ratio ($0.602$). Published models of conclusion change report AUCs of $0.64$ to $0.71$ [21, 36], and expert certainty ratings predicted effect stability with a $C$-index of $0.56\text{--}0.58$ [34]; outcomes, inputs, and samples differ, so these figures give context rather than a ranking. Point estimates favoured the statistical projection over `gemini-decision-1` ($+0.060$ confirmatory, $+0.070$ development), but confidence intervals spanned zero ($-0.059$ to $+0.185$) and `gemini-decision-1` is designed for bounded routing/policy decisions rather than multi-step quantitative synthesis [35].

Accordingly, the projection should not be used to predict author behaviour in reviews governed by implicit rules. Its candidate use is triage in living reviews and guidelines that apply explicit MIDs and stated OIS and inconsistency rules, a setting in which we have shown internal coherence but not yet agreement with human decisions made before extraction. That setting is not universal: in a survey of reviews using GRADE, 59% of Cochrane and 31.5% of non-Cochrane reviews used thresholds, and about half of those with an identifiable threshold used the MID [44]. If an official rule set such as GRADErater [37] is adopted, the same projection could be run over those rules instead of ours.

### 4.2 Limitations

1. **Internal coherence vs. prospective human pre-extraction validation:** Sections 3.1 and 3.4 evaluate internal coherence against rule-defined post-extraction shifts, Section 3.2 is post-extraction, and Section 3.3 showed no advantage over $p_{\text{null-CI}}$ or the participant ratio, poor calibration (slope $0.080$, BSS $-0.140$), and low agreement on updated certainty ($\kappa = 0.149$). Prospective **shadow-mode** evaluation alongside living-guideline panels applying Core GRADE 2/3 in real time remains essential before operational adoption.
2. **Pre-extraction inconsistency surrogate:** Because quadrature nodes do not generate $M$ separate study-level CIs, pre-extraction projection relies on `i2_pi` rather than *Core GRADE 3* forest-plot overlap rules (`core_grade3`, used post-extraction).
3. **No external registration, and a data-dependent extension:** No analysis was registered externally. The Cochrane *Summary of Findings* plan and its amendment entered version control together with their results, and the fourth origin was added after the first 118 held-out outcomes had been analysed. The set reached 48 events against a minimum of 50 and is descriptive.
4. **LLM comparator scope:** `gemini-decision-1` evaluates a single-pass probabilistic classifier without chain-of-thought reasoning or full GRADE manuals in context; frontier reasoning models remain to be benchmarked.

---

## 5. Declarations, Data, and Code Availability

**Use of generative AI.** Generative AI assistants (Claude, Anthropic; Gemini, Google) were used in November and December 2026 to write and test code, execute analyses under the author's direction, and draft and edit text. `gemini-decision-1` (Google) was evaluated as a comparator in Section 3.3. The author directed the work, verified all code, data, results, and text, and takes full responsibility for them.

**Funding.** This work received no specific grant from any funding agency, commercial or not-for-profit sectors.

**Competing interests.** The author declares none.

**Ethics.** The study used published aggregate data; no ethical approval was required.

**Related work by the author.** Phase 1 reuses the deterministic quadrature grid and frozen priors of preprints [24, 25], documented in self-contained form in Appendix B.

**Code and data availability.** The open-source R/C++ package `gradetrige` (v0.1.0, MIT license), all analysis scripts (`analysis/00-descargar.R` to `analysis/29-sensibilidad-mid.R`, including `analysis/26b-auditoria-origen-pdf.R`, and `analysis/34-cochrane-certeza-base.R`, retaining Spanish development filenames documented in `analysis/README.md`), curated *BMJ* LNMA tables (`analysis/fuentes/bmj-lnma-*.csv`, adapted from [13] under CC BY-NC 4.0, not MIT), and all aggregated outputs and SHA-256 run logs (`analysis/resultados/`) are available at `https://github.com/jnverbel/gradetrige`. Raw COVID-NMA [11] and Metapsy [12] archives are fetched automatically from Zenodo (`analysis/00-descargar.R`); Cochrane pairs are reconstructible from the CC-BY-4.0 CDSR deposit of Schwab et al. [26], Europe PMC, and the Wiley TDM API without redistributing copyrighted review text or PDFs.

---

## Appendix A: Rule-by-Rule Provenance Against Primary GRADE Guidance

`gradetrige` operationalises Core GRADE 2 (CG2 [1]), Core GRADE 3 (CG3 [2]), GRADE Guidance 34 (G34 [3]), GRADE Guidance 35 (G35 [4]), and GRADE Guidelines 26 (G26 [5]) in `inst/rules/profile_default.yaml`. Rules are classified as **Literal**, **Operationalisation** (converting a guidance "consider" or range into a deterministic threshold), or **Own decision** (flagged in `$prediction$assumptions$warnings`).

| Domain / Rule | Primary Guidance Source | Default Implementation | Provenance Class |
| --- | --- | --- | --- |
| Target selection (`target = "auto"`) | CG2 p. 1–3: null allowed; focus on absolute effects | MID if supplied, $p_0$ present, or `SMD`; else null | Operationalisation (auto-choice own decision) |
| CI crosses 1 threshold | CG2 Fig. 4, p. 4: rate down 1 level | Imprecision $-1$ | Literal |
| CI spans benefit and harm | CG2 p. 1 / Fig. 4: usually / consider $-2$ | Automatic $-2$ when CI crosses both MID boundaries | Operationalisation |
| Null equivalence margin | *BMJ* m2980 [13] rule | No downgrade when entire CI lies within $\pm$`equivalence_margin` | Literal (when enabled) |
| Large effect & CI ratio | CG2 Fig. 4 & p. 6; G34 Box 5 | OIS check at $\text{RR} \le 0.70$ or $\ge 1.43$; $-2$ if CI ratio $\ge 2.5$ (`OR`) or $\ge 3.0$ (`RR`) | Operationalisation ($1.43$ upper bound own decision) |
| Binary & continuous OIS | CG2 p. 6: $\alpha = 0.05$, $\beta = 0.20$, RRR 25%; *"400 patients per group (total sample size 800)"* | Power-based binary OIS; continuous default $\text{OIS} = 800$; $N < \text{OIS} \to -1$ | Literal (CG2 p. 6 rule of thumb) |
| Severe OIS deficit ($< 30\%$ OIS) | G34 §4.2 (30%–50% range); CG2 Fig. 4 | Automatic $-2$ when $N_{K+M} < 0.30\,\text{OIS}$ | Operationalisation |
| Ratio fallback without $p_0$ | CG2 requires absolute MID | Configurable relative fallback `RR` $0.80 / 1.25$ (flagged) | Own decision |
| Inconsistency (`i2_pi`, pre-extraction) | CG3 p. 5 discourages fixed $I^2$ rules | $-1$ only when $I^2 \ge 0.50$ AND prediction interval spans target | Own decision (pre-extraction surrogate) |
| Inconsistency (`core_grade3`, audit) | CG3 Fig. 2 & 4: non-overlapping CIs on opposite sides | $-1$ when $\ge 1$ non-overlapping pair spans target AND $\ge 1/3$ opposite | Operationalisation ($1/3$ share own decision) |
| Inconsistency cap | CG3 p. 5–6: rarely justify $-2$ | Capped at $-1$ across all bundled profiles | Literal |
| Pre-extraction RoB bounds | Inspired by CINeMA [6] | `optimistic_new`: $\text{round}((1 - w_{\text{new}}) R_0)$; `pessimistic_new`: $-1$ if $w_{\text{new}} \ge 0.30$ | Own decision |
| Magnitude & G26 statements | G26 Table 1 & Box 1 | Point estimate vs. user MID or $2.5\times / 5\times$ MID (flagged); `very_low` collapsed | Literal (mapping); own decision (default multiples) |

: Rule-by-rule mapping against primary GRADE guidance. {#tbl-appa}

---

## Appendix B: Self-Contained Derivation and Parameters of Phase 1 Empirical Priors

All Phase 1 hyperparameters in `surveillance_priors()` (`R/priors.R`) were estimated once on the random 50% `development` partition of the 2019 Cochrane Database of Systematic Reviews snapshot compiled by Schwab, Kreiliger, and Held (2021; CC-BY-4.0 [26]), separately for binary log-ratio meta-analyses and continuous/other meta-analyses with $K \ge 3$ studies, and held strictly frozen across all downstream analyses:

1. **Between-study heterogeneity prior (`i2_beta`):** True heterogeneity $I^2 = \tau^2 / (\tau^2 + \bar{v})$ follows a $\text{Beta}(a, b)$ prior updated on a 30-node midpoint grid over $(0, 1)$ with baseline Cochran's $Q$ ($K - 1$ df) via the Biggerstaff-Tweedie gamma approximation [27]; $(a, b)$ were estimated by marginal maximum likelihood of $Q$ across development meta-analyses.
2. **Signal-to-noise shrinkage prior (`snr_mix`):** Following van Zwet, Schwab, and Senn (2021) [28], true pooled $z_{\text{true}} = \mu / \text{SE}(\hat{\mu}_{\text{base}})$ follows a zero-mean three-component normal mixture $\sum_{c=1}^3 p_c \mathcal{N}(0, s_c^2)$ fitted by expectation-maximization to $z_{\text{obs}} \sim \sum_c p_c \mathcal{N}(0, s_c^2 + 1)$ in the development split, shrinking predictive trial means by component posterior weights and factors $s_c^2 / (s_c^2 + 1)$.
3. **Discordant arriving-trial mixture (`discordant`):** Standardized predictive residuals of held-out latest trials in development meta-analyses were modelled as $(1 - \epsilon)\mathcal{N}(0, \sigma^2_{\text{pred}}) + \epsilon \mathcal{N}(0, \lambda \sigma^2_{\text{pred}})$ discretized over 5 variance-inflation nodes ($\epsilon = 0.0203$, $\lambda = 4.9283$).

| Prior Component | Mathematical Role | Binary (`OR`, `RR`, `RD`) | Continuous / Other (`SMD`, `MD`, `HR`) |
| --- | --- | --- | --- |
| `i2_beta` $(a, b)$ | $\text{Beta}(a, b)$ prior on true $I^2$ updated with Cochran's $Q$ [27] | (1.1026, 3.0494) | (1.2258, 1.1782) |
| `snr_mix` weights $p$ | Mixture weights on pooled SNR shrinkage prior [28] | (0.4834, 0.4678, 0.0488) | (0.7581, 0.2382, 0.0037) |
| `snr_mix` variances $s^2$ | Component variances of pooled SNR shrinkage prior | (0.4974, 6.6303, 44.7131) | (3.7690, 18.9742, 252.0824) |
| `discordant` $(\epsilon, \lambda)$ | Outlier weight and predictive-variance multiplier | (0.0203, 4.9283) | (0.0203, 4.9283) |

: Frozen empirical hyperparameters returned by `surveillance_priors()`. {#tbl-appb}

---

## Appendix C: Probabilistic Classifier Comparator (`gemini-decision-1`) Specification

We queried Google's Gemini Decisions API (`https://generativelanguage.googleapis.com/v1beta/decisions`, model `gemini-decision-1`, launched 11 November 2026 [35], paid tier; `analysis/26-cochrane-gemini.R`) using its native binary yes/no probability question type (`type = "noul"`, the literal API schema identifier for yes/no questions alongside `"choice"` and `"score"` [35]). The model evaluates the prompt in a single prefill pass without token sampling and returns a calibrated scalar probability in $[0.01, 0.99]$; exact repeatability across two independent runs ($r = 1.000$, max absolute diff $0.0000$ across 147 development and 138 confirmatory cases) serves as a technical determinism check rather than an empirical finding. Per official documentation [35], `gemini-decision-1` targets bounded routing, policy, and grading decisions rather than multi-step quantitative synthesis.

- **Exact prompt (SHA-256 `b24244f44697bb0a05d17ac6cc71d3acfda337e1e58a3871d2fae6ba67dad58c`):** *"The input describes one outcome of a Cochrane systematic review at its earlier version: the effect measure, the events and totals per arm of each included study, the GRADE certainty of evidence the review team stated for this outcome, and the number of levels they rated down per GRADE domain. It also gives the number of participants in each new study that the next version of the review added for this outcome (their results are not known). Will the review team state a different GRADE certainty level for this outcome in the next version, after adding the new studies?"*
- **Criteria & JSON fields:** `true_description`: *"The certainty level in the next version differs from the earlier level (higher or lower)."* `false_description`: *"The certainty level in the next version is the same as the earlier level."* Input fields: `effect_measure`, anonymised `earlier_studies` (`events_intervention`, `total_intervention`, `events_control`, `total_control`), `stated_certainty_earlier`, `levels_rated_down_earlier`, and `new_studies_participants` ($N_{\text{new}}$).

---

## Appendix D: Open-Source Software Architecture, Governance Guards, and Numerical Verification

The methodology is implemented in the open-source R/C++ package `gradetrige` (v0.1.0; C++17 `Rcpp` quadrature engine with pure-R fallback for WebAssembly/WebR, YAML rule profiles `default`, `who`, `oncology`, and `cardiology`, and FIPS 180-4 SHA-256 input/rule audit digests). To prevent out-of-domain misuse, `assess_applicability()` flags $K < 3$ baseline studies, raw `MD` without an MID, candidate batches $M > 10$, candidate size ratios $> 15\times$, or quadrature tail truncation $> 1\%$ as `[LIMITED_APPLICABILITY]`, while qualitative human triggers (`new_harm`, `regulatory_withdrawal`, `comparator_obsolete`, `critical_rob`) escalate to `[CRITICAL_SHIFT]` (`automated_clinical_decision = FALSE`; @fig-arch and @tbl-verify). On a single Apple Silicon (`arm64`) core running R 4.6.1, a 45,450-node `surveil_outcome()` call ($K = 5$, $M = 2$) executes in a median of **0.339 s** in C++ (range $0.316\text{--}0.503\text{ s}$ across 10 runs) versus **0.952 s** in pure R ($0.926\text{--}1.006\text{ s}$; $2.8\times$ speedup), completing a 50-outcome portfolio (`triage_portfolio()`) in **17.30 s** ($0.346\text{ s/outcome}$).

![End-to-end deterministic software architecture of `gradetrige` (`surveil_outcome()`, `audit_grade_update()`, `assess_applicability()`, and mandatory human qualitative governance).](figuras/fig0-algorithm-flowchart.png){#fig-arch}

| Verification Layer | Scope and Stress Test | Result |
| --- | --- | --- |
| Numerical parity vs. `metafor` | 300 diverse meta-analyses | Max diff `< 1e-8` (`1.13e-14` matched tol.) |
| Global REML optimality & scale invariance | Bimodal surfaces; $(y_i, \text{SE}_i)$ scaled `1e-5` to `1e5` | 100% global optimum; invariant to `< 1e-8` |
| Engine parity (`cpp` vs. `r`) | `OR`, `RR`, `SMD`, `MD`, `HR`; $M \in \{0, 1, 3\}$ | Max discrepancy `< 1e-10` |
| Rule provenance, Santesso & SHA-256 | All YAML profiles, equivalence margin, Core GRADE 3 | 1,671 expectations passed; 100% tamper detection |
| Runtime (45,450 nodes, single core) | `surveil_outcome()` C++ vs. pure R; 50-outcome batch | C++ 0.34 s vs. R 0.95 s (2.8×); 50 outcomes in 17.3 s |
| Automated test suite | `testthat::test_local()` | 2,271 passed, 0 failed, 0 warnings |

: Numerical verification and single-core runtime summary (`gradetrige` v0.1.0, R 4.6.1 `arm64`). {#tbl-verify}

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
14. Shojania KG, Sampson M, Ansari MT, Ji J, Doucette S, Moher D. How quickly do systematic reviews go out of date? A survival analysis. *Ann Intern Med*. 2007;147:224-233.
15. Garner P, Hopewell S, Chandler J, et al. When and how to update systematic reviews: consensus and checklist. *BMJ*. 2016;354:i3507.
16. Sutton AJ, Cooper NJ, Jones DR, Lambert PC, Thompson JR, Abrams KR. Evidence-based sample size calculations based upon updated meta-analysis. *Stat Med*. 2007;26:2479-2500.
17. Sutton AJ, Donegan S, Takwoingi Y, Garner P, Gamble C, Donald A. An encouraging assessment of methods to inform priorities for updating systematic reviews. *J Clin Epidemiol*. 2009;62:241-251.
18. Roloff V, Higgins JPT, Sutton AJ. Planning future studies based on the conditional power of a meta-analysis. *Stat Med*. 2013;32:11-24.
19. Langan D, Higgins JPT, Gregory W, Sutton AJ. Graphical augmentations to the funnel plot assess the impact of additional evidence on a meta-analysis. *J Clin Epidemiol*. 2012;65:511-519.
20. Takwoingi Y, Hopewell S, Tovey D, Sutton AJ. A multicomponent decision tool for prioritising the updating of systematic reviews. *BMJ*. 2013;347:f7191.
21. Bashir R, Surian D, Dunn AG. The risk of conclusion change in systematic review updates can be estimated by learning from a database of published examples. *J Clin Epidemiol*. 2019;110:42-49.
22. Bashir R, Dunn AG, Surian D. A rule-based approach for automatically extracting data from systematic reviews and their updates to model the risk of conclusion change. *Res Synth Methods*. 2021;12:216-225.
23. Núñez J. Five published signals for updating meta-analyses, applied and evaluated: an exploratory and confirmatory study of when they work and when they can be used at all. Preprint. Zenodo; 2026. doi:10.5281/zenodo.22050351
24. Núñez J. Predicting whether an update will change the statistical significance of a meta-analysis: development and registered validation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24684314
25. Núñez J. Predicting a change of statistical significance when meta-analyses are updated under restricted maximum likelihood and the Hartung-Knapp-Sidik-Jonkman interval: a registered evaluation in Cochrane reviews. Preprint. Zenodo; 2026. doi:10.5281/zenodo.24763824
26. Schwab S, Kreiliger G, Held L. Assessing treatment effects and publication bias across different specialties in medicine: a meta-epidemiological study using the Cochrane Database of Systematic Reviews. *BMJ Open*. 2021;11:e045942.
27. Biggerstaff BJ, Tweedie RL. Incorporating variability in estimates of heterogeneity in the random effects model in meta-analysis. *Stat Med*. 1997;16:753-768.
28. van Zwet E, Schwab S, Senn S. The statistical properties of RCTs and a proposal for shrinkage. *Stat Med*. 2021;40:6107-6117.
29. Mustafa RA, Santesso N, Brozek J, et al. The GRADE approach is reproducible in assessing the quality of evidence of quantitative evidence syntheses. *J Clin Epidemiol*. 2013;66(7):736-742. doi:10.1016/j.jclinepi.2013.02.004
30. Hartling L, Fernandes RM, Seida J, Vandermeer B, Dryden DM. From the trenches: a cross-sectional study applying the GRADE tool in systematic reviews of healthcare interventions. *PLoS One*. 2012;7(4):e34697. doi:10.1371/journal.pone.0034697
31. Castellini G, Bruschettini M, Gianola S, Gluud C, Moja L. Assessing imprecision in Cochrane systematic reviews: a comparison of GRADE and Trial Sequential Analysis. *Syst Rev*. 2018;7:110. doi:10.1186/s13643-018-0770-1
32. Oliveira dos Santos Á, Belo VS, Machado TM, da Silva ES. Toward automating GRADE classification: a proof-of-concept evaluation of an artificial intelligence-based tool for semiautomated evidence quality rating in systematic reviews. *BMJ Evid Based Med*. 2026;31:36-45. doi:10.1136/bmjebm-2024-113123
33. Šuster S, Baldwin T, Lau JH, et al. Automating quality assessment of medical evidence in systematic reviews: model development and validation study. *J Med Internet Res*. 2023;25:e35568.
34. Gartlehner G, Dobrescu A, Evans TS, et al. The predictive validity of quality of evidence grades for the stability of effect estimates was low: a meta-epidemiological study. *J Clin Epidemiol*. 2016;70:52-60. doi:10.1016/j.jclinepi.2015.08.018
35. Google AI for Developers. Gemini Decisions API (`gemini-decision-1`) model documentation. 2026. Available from: https://aistudio.google.com/docs/models/gemini-decision-1
36. Alharbi E, Stevenson M. Can NLP models detect when one publication outweighs twenty? Predicting systematic review conclusion changes. In: *Proceedings of the 25th Workshop on Biomedical Language Processing (BioNLP 2026)*. Association for Computational Linguistics; 2026:843-852. doi:10.18653/v1/2026.bionlp-1.68
37. Sousa-Pinto B, Marques-Cruz M, Vieira RJ, et al. Artificial Intelligence-enabled GRADE: how the GRADE Working Group will use automation to rate the certainty of evidence of intervention effects. *J Clin Epidemiol*. 2026;198:112411. doi:10.1016/j.jclinepi.2026.112411
38. Robinson W, Sutton A, Nevill C, Cooper N. Exploring graphical approaches to assess the impact of an additional trial on a decision model via updated meta-analysis. *Res Synth Methods*. 2025;16:672-687. doi:10.1017/rsm.2025.10011
39. Nevill C, Quinn TJ, Cooper N, Sutton A. MetaImpact: a novel tool to enable evidence-based sample sizes for future trials. *BMJ Evid Based Med*. 2026;31:135-138. doi:10.1136/bmjebm-2025-113694
40. Kamso MM, Whittle SL, Pardo JP, et al. A semi-automated approach facilitated the assessment of the certainty of evidence in a network meta-analysis: Part 1 - Direct comparisons. *J Clin Epidemiol*. 2026;191:112109. doi:10.1016/j.jclinepi.2025.112109
41. Djulbegovic B, Ahmed MM, Hozo I, et al. High quality (certainty) evidence changes less often than low-quality evidence, but the magnitude of effect size does not systematically differ between studies with low versus high-quality evidence. *J Eval Clin Pract*. 2022;28:353-362. doi:10.1111/jep.13657
42. Howick J, Koletsi D, Pandis N, et al. The quality of evidence for medical interventions does not improve or worsen: a metaepidemiological study of Cochrane reviews. *J Clin Epidemiol*. 2020;126:154-159. doi:10.1016/j.jclinepi.2020.08.005
43. Starck T, Ravaud P, Boutron I. Amount and certainty of evidence in Cochrane systematic reviews of interventions: a large-scale meta-research study. Preprint. medRxiv; 2025. doi:10.64898/2025.12.19.25342674
44. Movahed H, Mirza RD, Brignardello-Petersen R, et al. Use of thresholds for rating certainty of evidence with the GRADE framework: a systematic survey of systematic reviews. *J Clin Epidemiol*. 2026;199:112459. doi:10.1016/j.jclinepi.2026.112459
