# Business Insights Summary (Phase 8)

All numbers come from the verified SQL/Python results. Labels: Observed, Derived, Exposure, Scenario. Exposure is not lost revenue; scenarios are not forecasts and overlap.

## Exposure (item value unless stated)

| Problem | Orders | Item value | Payment value | % of GMV (item value) |
|---|---|---|---|---|
| Cancelled | 625 | 95,235 | 143,256 | 0.70% |
| Unavailable | 609 | 2,008 | 126,480 | 0.01% |
| Delivered late (any) | 6,534 | 985,924 | 1,150,866 | 7.25% |
| Delivered 8+ days late | 2,862 | 447,382 | 523,246 | 3.29% |
| Delivered late AND rated 1-2 stars | 3,983 | 619,012 | 720,920 | 4.55% |

Cancelled and unavailable item values are understated (many such orders have no item rows); payment value is shown beside it.

## Ranked insights

**1. A small group of sellers causes a large share of late orders, and seller size does not explain it.** (Derived)
- Evidence: The top 10% of scored sellers by late orders hold 49.9% of scored late orders; 46 high-volume sellers are in 'Fix first'/'Coach'; H2 (volume vs late rate) effect 0.003 (negligible).
- So what: Run targeted seller coaching with agreed late-rate targets instead of blanket rules.
- Priority score 64 (impact 4 x confidence 4 x ease 4; analyst judgement)

**2. Late delivery goes with much lower review scores.** (Derived (association, not cause))
- Evidence: On-time/early orders average 4.29 stars vs 1.72 for 15+ days late; H1 effect size -0.64 (large), n=95,824.
- So what: Protect the review score by cutting severe delays first; tell customers early when an order will be late.
- Priority score 60 (impact 5 x confidence 4 x ease 3; analyst judgement)

**3. Delivery estimates look padded: orders usually arrive well before the promise.** (Observed gap (Derived))
- Evidence: Average promised time 24.4 days vs actual 12.5 days; most delivered orders arrive 8+ days early (see D3).
- So what: Test tighter, state-specific estimates; better estimates can improve both trust and the late measure.
- Priority score 48 (impact 3 x confidence 4 x ease 4; analyst judgement)

**4. Late-delivery rate spikes in specific months.** (Derived)
- Evidence: Highest monthly late rates (solid window): 2018-03 (19.0%), 2018-02 (14.1%), 2017-11 (12.4%). The cause is not identified in this data.
- So what: Review capacity planning for peak and promotion periods; investigate what happened in those months.
- Priority score 36 (impact 4 x confidence 3 x ease 3; analyst judgement)

**5. Delivery TIME differs strongly by region, and some states have far higher late rates.** (Derived)
- Evidence: Highest late rates: AL (21.4%), MA (17.4%), SE (15.2%) vs 6.77% overall; H3 delivery-days effect 0.248 (epsilon-squared), late-rate effect 0.14 (small).
- So what: Look at carrier and warehouse options for the worst states; distance is a likely driver but was not controlled for.
- Priority score 32 (impact 4 x confidence 4 x ease 2; analyst judgement)

**6. Sales are concentrated in one state and a few sellers.** (Derived)
- Evidence: SP = 38.3% of GMV, top 3 states = 63.4%; top 5% of sellers hold 53.3% of GMV.
- So what: Treat the top sellers and the top state as a risk to monitor and protect.
- Priority score 30 (impact 3 x confidence 5 x ease 2; analyst judgement)

**7. Freight charged is heavy relative to price in some categories.** (Derived (freight charged, not cost))
- Evidence: Highest ratio: christmas_supplies at 36.7% of item price; categories differ with effect 0.10 (medium). Logistics cost is Not computable.
- So what: Check pricing/shipping rules for these categories; high freight may hurt conversion, but that is not tested here.
- Priority score 27 (impact 3 x confidence 3 x ease 3; analyst judgement)

**8. Almost everyone buys once; the value sits in one-time customers who have not returned.** (Derived)
- Evidence: Repeat customers are 3.04% of customers; 21,039 lapsed one-time high-value customers.
- So what: Test a win-back offer on a small sample first; see Scenario C for sizing (assumption-based).
- Priority score 24 (impact 4 x confidence 2 x ease 3; analyst judgement)

**9. Cancellations are rare, but unavailable orders are almost all without item records.** (Observed (exposure understated))
- Evidence: Cancelled = 0.63% of orders; cancelled item value 95,235 (payment value 143,256); unavailable orders 609, payment value 126,480.
- So what: Low priority by size, but fix stock availability signals and capture item data for cancelled orders.
- Priority score 18 (impact 2 x confidence 3 x ease 3; analyst judgement)

## Scenarios (assumption-based, overlapping - do not add)

- A. Bring above-average states to the marketplace late rate - assumption: states with 100+ delivered orders and late % above 6.77% fall to 6.77% -> late orders avoided 1,397; item value no longer exposed 210,863
- B. Bring 'Fix first' + 'Coach' sellers to the marketplace late rate - assumption: 46 sellers fall to 6.77% late -> late orders avoided 436; item value no longer exposed 65,751
- C. Win back lapsed one-time high-value customers - assumption: 1% place one more order of the average value (once) -> customers regained 210; item value added 56,578
- C. Win back lapsed one-time high-value customers - assumption: 2% place one more order of the average value (once) -> customers regained 421; item value added 113,156
- C. Win back lapsed one-time high-value customers - assumption: 5% place one more order of the average value (once) -> customers regained 1,052; item value added 282,890

## Not computable with this data
- Profit or margin (no cost data).
- Logistics cost (freight is what the customer was charged).
- Whether cancelled orders were refunded or re-bought.
- Causes of delays (distance, carrier and weight are not controlled).