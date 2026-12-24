# Business Questions

Each question is mapped to a module, metric, grain, source and where it will be answered. Answers are **not** included: they come only from running the data.

| # | Management question | Module | Core metric(s) | Grain / source | Answered in |
|---|---|---|---|---|---|
| Q1 | Which regions generate the highest order value? | F | GMV by customer state | order items → order → customer state | `Regional_Analysis.sql` G1, Notebook 03, Dashboard p2 |
| Q2 | Which regions experience the most delivery delays? | C, F | Late % and avg delay days by state (delivered orders) | order-level | `Delivery_Analysis.sql` D1–D3, `Regional_Analysis.sql` G2 |
| Q3 | Which sellers have high volume but poor fulfilment? | D | Order volume vs late % / review score / cancellation exposure | seller × order | `Seller_Analysis.sql` S2–S3, Notebook 05 |
| Q4 | What % of orders are cancelled? | B | Cancelled ÷ total orders (+ unavailable) | order-level | `Order_Analysis.sql` O1–O2 |
| Q5 | How do delivery delays relate to reviews? | C | Review score by late/on-time and delay bucket | order-level (latest review) | `Delivery_Analysis.sql` D4, H1 |
| Q6 | Which categories generate the highest GMV? | A | GMV and share by English category | item-level | `Category_Analysis.sql` K1–K3 |
| Q7 | How much order value is tied to cancellations and delays? | G | Cancelled value; late-delivered value | order-level | Notebook 07, Dashboard p5 |
| Q8 | How does freight compare with item value? | A, F, G | Freight ÷ item value by category/state | item/order-level | `Revenue_Analysis.sql` R4, H4 |
| Q9 | Which customers make repeat purchases? | E | Repeat rate; frequency; RFM | `customer_unique_id` | `Customer_Analysis.sql` C1–C3, H5 |
| Q10 | What should management prioritise? | G | Prioritisation score across findings | synthesis | `Management_Report.md` |

## Supporting questions (feed the above)
- Does GMV reconcile with payment totals? (validation)
- How long does each lifecycle stage take (purchase → approval → carrier → customer)?
- How concentrated is GMV across sellers and states?
- Which months are partial/sparse and should be flagged?

## Module → question map

| Module | Focus | Questions |
|---|---|---|
| A Revenue & Sales | GMV, AOV, categories, payments, freight | Q1, Q6, Q8 |
| B Order Performance | Status, cancellation, lifecycle | Q4 |
| C Delivery & Fulfilment | On-time, delay, estimated vs actual | Q2, Q5 |
| D Seller Performance | Seller scorecards, segmentation | Q3 |
| E Customer Intelligence | Repeat, RFM, reviews | Q9 |
| F Regional Intelligence | State GMV, delay, freight, concentration | Q1, Q2 |
| G Exposure & Opportunities | Cancelled/delayed value, priorities | Q7, Q10 |
