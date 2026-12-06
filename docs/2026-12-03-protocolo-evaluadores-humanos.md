# Blinded rater study of gradetrige: protocol draft

Status: draft, not registered. To be registered on OSF before any rater is recruited.
Date: 3 December 2026.
Engine under test: the gradetrige commit named at registration; no rule may change after it.

## 1. Why this study

The retrospective validations (COVID-NMA, Metapsy) define a certainty change with the engine's own rules, so they show the engine is internally coherent, not that it agrees with people. The Cochrane abstract linkage gives human labels but too few of them: 33 development outcomes, with no record of why the certainty moved (see `analysis/resultados/cochrane-*-desarrollo-*`). This study produces human labels on demand, for the domains the engine claims to model, with the reasons written down.

## 2. Questions

- **Q-A, agreement.** Does the engine rate imprecision and inconsistency as GRADE methodologists do, about as well as the methodologists agree with each other?
- **Q-B, anticipation.** Given only the baseline evidence and the sizes of the new studies, does the engine's probability of a certainty change discriminate the changes the methodologists later rate? How does it compare with the methodologists' own forecasts?

## 3. Materials

- **Source.** Open data only, so packets can go to external raters:
  - every Metapsy database whose repository carries the Open Data Commons Attribution licence, each pinned to a commit (`analysis/fuentes/metapsy-bases-commits.csv`);
  - COVID-NMA, 28-day mortality (CC BY 4.0).
  Seven Metapsy databases without a licence file, including adult depression, are left out unless Metapsy confirms their terms.
- **Meta-analyses.** One per comparison, with at least 4 studies. Study rows follow `analysis/02-olas-metapsy.R`; the year comes from the year column, or else from the study label.
- **Sample.** Chronological waves, drawn at random with seed 20261203 (`analysis/30-evaluadores-paquetes.R`). The draw gave 105 eligible meta-analyses: 10 go to the calibration exercise and 95 to the study.
- **Two panels.** Panel A gets one wave of each of the 95 study meta-analyses (packets P001 to P095). Panel B gets another wave of the same meta-analyses where one exists (75 packets, Q001 to Q075), drawn after panel A so panel A is unchanged. A rater belongs to one panel only, so no rater sees two waves of the same evidence. In all: 170 study packets. The SHA-256 of every packet is in `analysis/resultados/evaluadores-paquetes-registro.txt`.
- **Repeats.** In session 2, ten packets per panel, drawn at random, show their baseline evidence again, in place of the update. No booklet holds two versions of one meta-analysis. The repeats measure how often a rating moves between sessions with no new evidence, and they leave every session-2 analysis. That leaves 150 packets for the session-2 analyses (85 in panel A, 65 in panel B).
- **Packet per wave.** Every packet is built by script from the same data the engine reads, and stored with its SHA-256. Each packet contains:
  - the forest plot with the pooled diamond and prediction interval, and the same figures in text;
  - I² (as a percentage), tau², k and the total number of participants;
  - the decision threshold (an SMD of 0.24 for Metapsy; a risk difference of 0.02 at the pooled control-arm risk for COVID-NMA);
  - per study, the year, the size and whether its risk of bias is high, not high or not reported, for context only.
- **Masking.**
  - Study labels are replaced by «Study 1..k» in year order, so a rater cannot look up the published update.
  - COVID-NMA drug names are replaced by «Drug (masked)». Very large trials may still be recognisable from their size and year; that limitation is reported, with a sensitivity analysis without COVID-NMA.
- **Rated domains.** The raters judge only imprecision and inconsistency, so the comparison isolates what the engine computes.
- **Disclosure.**
  - The engine's rules were written with the retrospective results in view. That does not contaminate the truth here, because the truth is the raters' judgment, but it is reported.
  - The engine caps inconsistency at -1 (Core GRADE), while raters may give -2. A rater's -2 for inconsistency is a disagreement the engine cannot match. It is kept in the primary analysis and capped at -1 in a sensitivity analysis.

## 4. Raters and procedure

- **Raters.** Six methodologists, three per panel, who have built at least five GRADE evidence profiles or have formal GRADE Working Group training. Recruited and paid by the study lead. None of them has seen the engine's output or code.
- **Booklets.** One PDF per rater and session, packets in an order of their own (`analysis/32-evaluadores-cuadernillos.R`). The hashes of the booklets and of the orders are in `analysis/resultados/evaluadores-cuadernillos-registro.txt`. Responses go into one template per booklet (`analysis/33-evaluadores-analisis.R --plantillas`).
- **Calibration exercise.** Before session 1, the ten calibration packets (C01 to C10, from meta-analyses outside the study sample) are rated and discussed. They are excluded from the analysis.
- **Session 1, baseline.** For each packet:
  - the level (0, -1, -2) for imprecision and for inconsistency, each with a one-line reason;
  - a forecast from 0 to 100: «chance that the two-domain certainty (high minus both) changes once the new studies are added». It asks about the same quantity the Q-B event scores.
  The packet shows only the number and size of the new studies, the same information the engine gets.
- **Session-1 consensus.** Each panel agrees on a consensus for every packet by discussion after all its session-1 ratings are locked. The consensus is locked before any session-2 booklet is sent, so it cannot be influenced by the update.
- **Session 2, at least two weeks later.** The same two ratings on the updated evidence (or on the baseline, for the repeats), in a new random order.
  - Every packet carries a new random code in session 2 (R followed by three digits in panel A, T in panel B), so no page can be matched to a session-1 answer by its identifier.
  - Session-1 booklets and response files are returned before session 2 and raters are asked not to keep copies. A rater who remembers a packet may still recognise a repeat (for example, by the new study that was announced and is missing); repeatability may then be underestimated, and the report says so.
- **Session-2 consensus, anchored.** Each panel then meets with its locked session-1 consensus in view and answers, packet by packet: «given our baseline rating, do the updated data change the rating of either domain?». This is how a review team updates in practice, and it keeps disagreements between sessions from being counted as changes. The independent session-2 ratings, made blind to session 1, still serve Q-A.
- **Independence.** Raters work alone until their ratings are locked. The independent ratings serve Q-A; the consensus serves as the truth for Q-B.

## 5. Outcomes and analysis

All analyses are in `analysis/33-evaluadores-analisis.R`, fixed before any response exists.

**Two-domain certainty.** For raters and engine alike, it is high (4) plus the imprecision and inconsistency levels, floored at very low (1). Risk of bias is printed for context and enters neither side, so no rater can translate it differently.

**Q-A, agreement (primary):**
- **Statistic.** Linear-weighted kappa between the engine and each rater on two-domain certainty, averaged over raters, minus the mean pairwise kappa among raters. Computed within each panel and averaged with weights equal to the number of packets. Session 2, without the repeats.
- **Hypothesis.** Non-inferiority: the lower bound of the 95% CI of the difference is above -0.10.
- **Margin.** A difference of 0.10 in weighted kappa is about the gap between adjacent bands of the usual agreement scales. It is a judgment fixed before data, not derived from a reference.
- **Secondary.**
  - The same statistic in session 1, and for each domain on its own scale.
  - Each rater's kappa with the engine.
  - The primary statistic with each of the six raters left out in turn, with inconsistency capped at -1, without COVID-NMA, and resampling by source database.

**Q-B, anticipation (primary):**
- **Event.** The locked session-1 consensus two-domain certainty differs from the session-2 consensus. Repeats are excluded.
- **Predictors.**
  - The engine, from the baseline: `1 - p_certainty[baseline]` from `surveil_outcome()`, starting from its own two-domain baseline.
  - The raters' mean forecast.
  - The comparators of the retrospective analysis: the probability the CI crosses the threshold, and the ratio of new to existing participants and of new to existing studies.
- **Hypothesis.** The engine anticipates better than chance: the lower bound of the 95% CI of its AUC is above 0.60.
- **Head-to-head against the raters (secondary, estimation only).** The difference in AUC between the engine and the raters' mean forecast, with its 95% CI. No test is made, because the simulation shows that no feasible sample has power for a non-inferiority margin of -0.05.
- **Secondary.**
  - Calibration (intercept and slope), Brier skill score, and sensitivity and specificity at the threshold fixed in the retrospective protocol.
  - The engine's AUC restricted to packets where its baseline equals the session-1 consensus. When the two baselines differ, the engine forecasts from another starting point, so a Q-A disagreement can leak into Q-B; this analysis removes that leak.
  - The engine's AUC without COVID-NMA, and with resampling by source database.

**Repeatability (reported with Q-B):**
- **Per rater.** The share of repeats whose two-domain certainty differs between sessions.
- **Why it matters.** Noise in the event caps the AUC any predictor can reach. The simulation shows that if 10% of events are misclassified, the power of Q-B falls from 0.90 to 0.50 (section 6). The anchored consensus is the guard against this. The per-rater repeatability tells how large the noise would have been without it.
- **Consensus on the repeats.** Reported too, as a check: an anchored consensus should not move when the evidence did not.

**Analysis rules:**
- **Engine configuration.** Default rules, `target = "mid"`, with the thresholds printed in each packet, as in `analysis/03-vigilancia.R`. No other setting. The engine's certainty for these packets does not depend on the direction set as desirable (checked on the baselines and updates of all 154 Metapsy study packets: no certainty differs; `analysis/resultados/evaluadores-control.txt`).
- **Resampling.** The two panels share meta-analyses, so the bootstrap (B = 2000, seed 20261203) resamples meta-analyses, each with its one or two packets. Intervals are conditional on the six raters: with three raters per panel, resampling raters is unstable. Leaving one rater out at a time shows how much the result depends on any one of them.
- **Missing data.** None is imputed. A cell a rater leaves empty drops from that rater's pairs only. A missing forecast is left out of the mean of that packet's forecasts.

## 6. Size

- **Basis.** In Metapsy, 60 of 193 engine-defined waves changed (31%); the simulation assumes that rate. The rate under human ratings is unknown.
- **Simulation.** `analysis/31-evaluadores-tamano.R`: 1000 data sets by 400 bootstrap replicates, results committed in 2fbb4ab (the simulation code is unchanged since a85e8d4), results in `analysis/resultados/evaluadores-tamano-{150,85}.csv`. The simulated raters agree among themselves with a weighted kappa of about 0.57. Power with the 150 session-2 packets:

| Question | Scenario | Power |
|---|---|---|
| Q-A, kappa difference above -0.10 | engine as good as a rater | 0.88 |
| Q-A | engine somewhat worse | 0.51 |
| Q-B, engine AUC above 0.60 | engine AUC 0.75 | 0.90 |
| Q-B | engine AUC 0.70 | 0.56 |
| Q-B | engine AUC 0.75, 10% of events misclassified | 0.50 |
| Q-B | engine AUC 0.75, 20% of events misclassified | 0.13 |
| Q-B head-to-head, non-inferiority -0.05 | engine and raters both 0.75 | 0.21 |

- **Reading.**
  - Both primary questions have useful power if the engine is about as good as a rater and the event is measured cleanly.
  - Q-B is fragile to noise in the event, hence the anchored consensus (section 4).
- **Limits of the simulation.** It models one set of three raters over all packets, with symmetric category cuts, and treats packets as independent. The real analysis computes kappas within panels of 85 and 65 packets that share meta-analyses, so its intervals will be wider: the powers above are optimistic. The seven Metapsy databases without a licence file would add about 40 meta-analyses if Metapsy confirms their terms; that decision is made before registration, and no packet is added after it.
- **Fallback with three raters.** If only three raters are found, panel A alone runs (85 session-2 packets). Power then falls to 0.66 for Q-A and 0.68 for Q-B (engine AUC 0.75, clean event), and the report says so.

## 7. Order of work

1. Write the sample and packet script; commit; publish the SHA-256 of the packets. Done: panel A in commit 2d05f62, panel B in 716ef70, record 8dccdcf.
2. Write the size simulation; commit. Done.
3. Fix the analysis and the booklets. Done.
   - The analysis is in `analysis/33-evaluadores-analisis.R` and the booklets in `analysis/32-evaluadores-cuadernillos.R`, with the corrections of three clean reviews in commits a85e8d4, 90cfd0e and 05d4aac; the booklets and the control are recorded in 11384ee.
   - A rehearsal on simulated responses runs end to end, including empty cells.
   - A control in which the consensus equals the engine (`--control`) gives an engine AUC of 0.80 with 45 of 150 changes, and no consensus change on the repeats, so the code measures what it claims. It is recorded in `analysis/resultados/evaluadores-control.txt`.
   - The input checks stop the run, with a message, on a forecast that is not a number from 0 to 100 and on a missing consensus row or column (checked by hand with deliberately bad files; that check is not recorded).
4. Register this protocol on OSF with the engine commit, the packet hashes and the booklet hashes.
5. Recruit the raters and run the calibration exercise.
6. Run session 1; lock its consensus; send session 2 after at least two weeks; form its consensus.
7. Run the registered analysis once, from the registered commit.

## 8. Decisions for the study lead

- Who the six raters are (or three, with the fallback), how they are recruited, and their payment.
- Whether the forms run on a shared spreadsheet or on a small form page. The data must stay identical either way.
- Whether to write to Metapsy about the terms of the seven databases without a licence file (draft: `docs/2026-12-03-borrador-correo-metapsy.md`).
- Whether to add BMJ LNMA waves as a second source. It has published human ratings for each version, which allows a check of the panel against the raters.
