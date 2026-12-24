# Hypothesis Register

Global rules: α = 0.05 · report **effect sizes**, not just p-values (with ~100K orders almost anything is "significant") · state assumptions checked · correlation ≠ causation · apply Holm/Bonferroni correction for multiple pairwise comparisons · all results come from actual data in Phase 6. **No results are pre-filled.**

Test choices below are *planned*; Phase 6 confirms them against the real distributions (normality, variance, sample sizes).

---

## H1: Late deliveries are associated with lower review scores
- **H0:** Review-score distribution is the same for late and on-time delivered orders.
- **H1:** Distributions differ (expected direction: lower when late).
- **Unit:** delivered orders with a review (latest review per order).
- **Planned tests:** Mann–Whitney U (scores are ordinal 1–5); Spearman correlation between delay days and score.
- **Effect size:** rank-biserial / Cliff's delta; Spearman ρ.
- **Assumptions:** independent orders; ordinal outcome.
- **Limitations:** reviewers self-select; late orders may differ in category/region/seller (confounding); association only.

## H2: High-volume sellers have different fulfilment performance from low-volume sellers
- **H0:** Seller late-delivery rate does not differ across volume groups.
- **H1:** It differs.
- **Unit:** seller (with a minimum delivered-order threshold chosen after profiling).
- **Groups:** volume tiers by quantile (cut-offs set from the real distribution).
- **Planned tests:** Kruskal–Wallis across tiers (post-hoc Dunn, Holm-corrected); Spearman of volume vs late rate.
- **Effect size:** epsilon-squared; ρ.
- **Limitations:** small sellers have noisy rates (hence threshold); volume correlates with category/region mix.

## H3: Delivery performance varies across regions
- **H0:** Late rate (and delivery days) are the same across customer states.
- **H1:** They differ.
- **Unit:** delivered orders by customer state (tiny states pooled/flagged).
- **Planned tests:** Chi-square test of independence (late × state); Kruskal–Wallis on delivery days.
- **Effect size:** Cramér's V; epsilon-squared.
- **Limitations:** distance to seller is a driver but isn't a controlled variable here; very large N inflates significance.

## H4: Freight-to-item-value ratios differ across product categories
- **H0:** Freight ratio distribution is the same across categories.
- **H1:** It differs.
- **Unit:** order items (price > 0), categories above a minimum item count.
- **Planned tests:** Kruskal–Wallis (ratio is right-skewed); post-hoc Dunn with correction for top categories.
- **Effect size:** epsilon-squared; medians/IQR per category.
- **Limitations:** freight depends on weight/dimensions/destination, not just category; `freight_value` is charged freight, not cost; multi-item orders may split freight across items (verify in Phase 1).

## H5: Repeat-purchase behaviour differs across customer segments
- **H0:** Repeat-purchase rate is the same across segments.
- **H1:** It differs.
- **Unit:** `customer_unique_id`.
- **Segments (to confirm in Phase 7):** macro-region of first order; first-purchase category group; first-order payment type; (RFM is *outcome-defined* so not used as a predictor of repeat).
- **Planned tests:** Chi-square (repeat flag × segment); pairwise z-tests for proportions with Holm correction.
- **Effect size:** Cramér's V; difference in proportions with confidence intervals.
- **Limitations:** observation window is finite (right-censoring: recent first-time buyers had less time to repeat); repeat rate may be low, so small differences matter practically; segments aren't randomised.

---

## Status tracker

| ID | Status | Notebook | Result (fill after running) |
|---|---|---|---|
| H1 | Tested 2026-12-11 | 04 | Reject H0. Late avg review 2.27 vs on-time 4.29; Cliff's delta -0.64 (large); n=95,824. Association only. |
| H2 | Tested 2026-12-11 | 04 | Fail to reject H0. Kruskal-Wallis p=0.18, epsilon-squared 0.003 (negligible); 627 sellers; same with single-seller orders. |
| H3 | Tested 2026-12-11 | 04 | Reject H0. Late x state: Cramer's V 0.14 (small); delivery days by state: epsilon-squared 0.25 (medium); 24 states. |
| H4 | Tested 2026-12-11 | 04 | Reject H0. epsilon-squared 0.10 (medium); 54 categories, median freight ratio 0.04 to 0.62; 27 of 28 top-8 pairs differ. |
| H5 | Tested 2026-12-11 | 04 | Outcome = repeat within 180 days (D-028), n=57,575. Region p=0.009 (V 0.015), category p<0.001 (V 0.053), payment type p=0.41; all effects negligible. |
