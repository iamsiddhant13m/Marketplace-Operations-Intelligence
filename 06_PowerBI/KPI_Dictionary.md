# KPI Dictionary (one definition, used in SQL, Python and DAX)

| KPI | Definition | Label | SQL | Python | DAX | Value (all data) |
|---|---|---|---|---|---|---|
| Orders | rows in fact_orders | Observed | O1 | crosscheck | `[Orders]` | 99,441 |
| Orders with items | orders with at least 1 item row | Observed | R1 | crosscheck | `[Orders With Items]` | 98,666 |
| GMV | SUM(item price), freight excluded, all statuses with items (D-001, D-002) | Observed | R1 | crosscheck | `[GMV]` | 13,591,643.70 |
| GMV delivered | GMV of delivered orders | Observed | R1 | crosscheck | `[GMV Delivered]` | 13,221,498.11 |
| AOV | GMV / orders with items (excl. freight) | Derived | R1 | crosscheck | `[AOV]` | 137.75 |
| Freight charged | SUM(freight) charged to customers (not logistics cost) | Observed | R1 | crosscheck | `[Freight Charged]` | 2,251,909.54 |
| Payment value | SUM(payment_value) (includes freight and interest) | Observed | R3 | crosscheck | `[Payment Value]` | 16,008,872.12 |
| Cancel rate | cancelled orders / all orders | Derived | O1, O2 | crosscheck | `[Cancel Rate]` | 0.63% |
| Unavailable rate | unavailable orders / all orders | Derived | O1, O2 | - | `[Unavailable Rate]` | 0.61% |
| Late order | delivered, has delivery date, delivery DATE > estimated date (D-003) | Derived | D1 | crosscheck | `[Late Orders]` | 6,534 |
| Late rate | late orders / delivered orders with a date | Derived | D1, G2 | crosscheck | `[Late Rate]` | 6.77% |
| Avg delivery days | average purchase-to-customer days | Derived | D1 | - | `[Avg Delivery Days]` | 12.5 |
| Avg promised days | average estimated minus purchase date | Derived | D1 | - | `[Avg Promised Days]` | 24.4 |
| Avg review score | average of latest review per order (D-005) | Derived | D4 | H1 | `[Avg Review Score]` | see D4 |
| Late exposure | item value of late-delivered orders | **Exposure** | E1 | notebook 07 | `[Late Item Value (Exposure)]` | 985,924.34 |
| Cancelled exposure | item value of cancelled orders (understated) | **Exposure** | E1 | notebook 07 | `[Cancelled Item Value (Exposure)]` | 95,235.27 |
| Customers | distinct customer_unique_id with 1+ non-cancelled purchase (D-004, D-025) | Observed | C1 | crosscheck | `[Customers]` | 94,990 |
| Repeat rate | customers with 2+ purchases / customers | Derived | C1 | crosscheck | `[Repeat Rate]` | 3.04% |
| Active sellers | distinct sellers with items | Observed | S1 | - | `[Active Sellers]` | 3,095 |
| Scenario: late orders avoided | late orders above a target late rate, states with 100+ orders | **Scenario** | - | notebook 07 | `[Late Orders Avoided (Scenario)]` | about 1,397 at 6.77% |

Rules: exposure is not lost revenue; scenarios are not forecasts; order value is not profit; freight charged is not logistics cost.
