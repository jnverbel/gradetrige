# Protocol: does `gradetrige` anticipate and reproduce human GRADE judgements?

Status: **draft, not registered.** Written 2 December 2026, before any engine output was computed on
the human-labelled sets described here. To be registered on OSF with the SHA-256 of this file and of
the commit that implements it; after registration this file is frozen and changes go to dated
amendments.

Repository: `gradetrige` (commit to be stated at registration). Analysis code: `analysis/`.

## 1. Why this study

The retrospective validation reproduced in `docs/2026-12-02-reproduccion-validacion-retrospectiva.md`
defines its event with the engine itself (a change of the engine's GRADE statement). That design is
circular: it shows that `surveil_outcome()` anticipates `audit_grade_update()`, not that it
anticipates what a review team decides. This protocol replaces the engine-defined event with
**certainty ratings published by human review teams**.

## 2. What has already been seen (disclosure)

- COVID-NMA and Metapsy: engine-defined events and all metrics (see the reproduction report).
- BMJ living network meta-analysis of drug treatments for covid-19 (Siemieniuk et al., BMJ
  2020;370:m2980, versions 1 to 5): the published certainty for mortality and mechanical ventilation
  versus standard care was extracted and read, including 39 consecutive-version pairs and 15
  certainty changes (`analysis/fuentes/bmj-lnma-*.csv`). **The labels are known; no engine output on
  these data has been computed.** The BMJ analyses are therefore confirmatory only in the sense that
  the analysis is fixed before the engine is run.
- Cochrane: a feasibility count on the abstracts of all versions (17,821 effect-plus-certainty
  statements in 3,732 versions) and a linkage test on 150 randomly sampled reviews (seed 20261202),
  listed in `analysis/exploratorio/muestra-viabilidad-150-revisiones.txt`. In that sample only the
  distribution of linked certainty levels was printed (high 33, moderate 72, low 95, very low 68).
  **These 150 reviews are excluded from every Cochrane analysis below.** No certainty transition
  between versions has been tabulated.
- The 2019 Cochrane snapshot (Schwab et al.) was used in the Revtriage project for a different,
  statistical outcome. Its partition there is not a sealed set for this study.

## 3. Questions and hypotheses

### Q1. Cochrane version pairs (primary, confirmatory)

For an outcome reported with GRADE certainty in the abstract of version N and version N+1 of a
Cochrane review, does the engine's probability of a change in certainty, computed from version N
and the sizes of the studies added, discriminate pairs in which the review team changed the
certainty level?

- **H1.** AUC of the engine's probability greater than 0.5; success if the lower bound of the 95%
  cluster-bootstrap interval exceeds 0.60.
- **H2.** The engine's AUC exceeds each comparator (section 6); success for a comparator if the 95%
  interval of the paired AUC difference excludes zero.
- Calibration (intercept, slope, Brier skill score) is reported without a success criterion.

### Q2. BMJ living NMA, single-version concordance (secondary)

Given the published network odds ratio and 95% credible interval, the baseline risk, the ±2%
equivalence margin (`grade_profile(equivalence_margin = 0.02)`, `target = "null"`) and the
non-imprecision downgrades published by the panel, does the engine reproduce the published
certainty?

- Primary measure: agreement on whether imprecision was rated down at all (yes/no), as Cohen's
  kappa with its cluster-bootstrap interval. The BMJ published a rule for rating down once (null
  threshold plus the equivalence zone) but not for rating down two or three levels, which it left
  to the panel (it cites Brignardello-Petersen et al., J Clin Epidemiol 2019;105:60-7); the primary
  measure therefore tests only the published rule.
- Secondary: linear-weighted kappa between engine and panel over the four certainty levels, and the
  agreement on the number of levels rated down for imprecision.
- Rows from version 5 enter only after each table is assigned to a population and date (the
  supplement mixes baseline risks; see `analysis/fuentes/bmj-lnma-versiones-LEEME.md`).

### Q3. BMJ transitions (descriptive)

Between consecutive versions, agreement between the engine's certainty change (from the two
published estimates) and the panel's change. With 39 pairs and 15 changes this is reported as a
table and a proportion, with no hypothesis test.

## 4. Data

| Set | Source | Unit | Human label |
|---|---|---|---|
| Cochrane | Abstracts of consecutive versions (Europe PMC, harvested by the Staleness corpus); study-level data from the 2019 CDSR snapshot (Schwab, Kreiliger and Held, CC BY 4.0) | review × outcome × version pair | certainty level stated in each abstract |
| BMJ | Versions 1 to 5 of m2980 and supplements, recovered from web.archive.org with URLs and timestamps in `analysis/fuentes/` | version × drug × outcome | published certainty and listed reasons |

### Cochrane eligibility and linkage (fixed before any label is joined)

1. Pairs (N, N+1) of consecutive versions where both abstracts contain a statement with a relative
   effect, its 95% CI and a certainty level.
2. Version N+1 must be the last version published on or before 11 November 2019 (the snapshot date),
   so that the snapshot holds the data of version N+1.
3. The version N+1 statement is linked to a snapshot meta-analysis when the recomputed pooled
   estimate and both CI limits agree within 0.01 under any of Mantel-Haenszel or DerSimonian-Laird
   with RR or OR. If more than one meta-analysis matches, the pair is excluded.
4. The version N statement is the one for the same outcome: same measure and the linked
   meta-analysis' outcome label found in the 160 characters preceding the statement. Ambiguous
   matches are excluded.
5. Version N data are reconstructed as the snapshot studies with publication year not later than
   the publication year of version N; the remaining studies are the update. Pairs where this leaves
   fewer than 2 baseline studies or no new study are excluded.
6. Binary outcomes only (RR or OR). The 150 feasibility reviews are excluded.

Steps 1 to 6 are run and frozen (with a SHA-256 of the eligible set) **before** the certainty labels
are joined to engine output.

## 5. Engine configuration

- Rules `default`, engine C++, `rob_mode = "status_quo"`.
- **Cochrane:** `target = "null"`, because Cochrane reviews of this period mostly judged imprecision
  against the null. Baseline risk: pooled control-group risk of version N. Baseline certainty: the
  certainty stated in version N. Non-statistical penalty: set so that the engine's baseline
  certainty equals the stated certainty (the remainder after the engine's own imprecision and
  inconsistency ratings, bounded to GRADE levels). Predictor: probability that the certainty level
  of the update differs from the baseline level, `1 - p_certainty[baseline level]` from the
  `p_certainty` vector that `surveil_outcome()` already returns.
- **BMJ:** `target = "null"`, `equivalence_margin = 0.02`, baseline risk as derived per version,
  non-imprecision downgrades as published (risk of bias, inconsistency, indirectness, publication
  bias and incoherence from the "Reasons" column). Rating down two or three levels for imprecision
  follows the engine's rules and enters only the secondary measures.

## 6. Comparators (Cochrane)

Probability of a change in the statistical conclusion (`p_statistical_ci_change`), ratio of new to
baseline participants, ratio of new to baseline studies, and the deterministic null-crossing of the
updated interval.

## 7. Analysis

- Cluster bootstrap by review (Cochrane) or by drug (BMJ), 2,000 replicates, seed 20261202.
- Event for Q1: certainty level of version N+1 differs from version N.
- Sensitivity analyses (reported, no success criterion): pairs where the number of new studies
  reconstructed in step 5 matches the number reported in the version N+1 abstract within one;
  `target = "mid"` with the default thresholds; event restricted to changes of at least one level
  caused by imprecision when the abstract states the reason.
- Minimum size: Q1 is analysed as confirmatory only with at least 50 events; otherwise it is reported
  as descriptive and the hypotheses are not tested.

## 8. Order of work after registration

1. Run linkage (section 4) and freeze the eligible set with its SHA-256.
2. Run the engine on the frozen set; save predictions with their SHA-256.
3. Join labels; compute the metrics of section 7 with `analysis/` scripts.
4. Report every hypothesis as met or not met, including failures, and list every deviation.

## 9. Known limitations

- Reconstructing version N from publication years misclassifies studies added late or removed.
- Abstract statements cover only the outcomes the authors chose to report, and certainty in
  abstracts may differ from the summary-of-findings table.
- BMJ: network estimates come from a Bayesian network model that the engine does not refit; Q2 and Q3
  test the rating rules, not the synthesis. The model changed from fixed to random effects between
  versions 2 and 3.

## 10. Decisions fixed before registration (2 December 2026)

- Kappa weighting for the four certainty levels: linear.
- BMJ imprecision: the primary measure counts only "rated down / not rated down"; the number of
  levels is secondary.
- Engine rules as in the registered commit: all bundled profiles cap inconsistency at one level
  (`who` and `oncology` changed from 2 to 1 on 2 December 2026); `core_grade3` keeps
  `min_opposite_share` = 1/3. The analyses here use the `default` profile.
- Kept as in the current engine and documented in `docs/2026-12-02-reglas-del-motor-frente-a-las-guias.md`:
  the large-effect check for the OIS on ratio measures is symmetric on the log scale (RR <= 0.70 or
  >= 1/0.70 = 1.43, whereas GRADE Guidance 34 gives an increase over 30%), the 30% OIS rule is also
  applied to risk differences, and the default-threshold flag is reported but does not change the
  rating.
