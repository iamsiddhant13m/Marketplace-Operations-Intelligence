# DAX Measures

Paste each measure: **Home -> Enter data** is not needed. Instead create an empty table called `_Measures` (**Home -> Enter data**, one blank column, name the table `_Measures`, Load), then for each measure: right-click `_Measures` -> **New measure**, paste the line(s).
Each measure shows its **label** (Observed / Derived / Exposure / Scenario) and the **value it must show with no filters**. If your number differs, a relationship or type is wrong: fix before building visuals.

> I wrote these carefully but could not run them (Power BI is a Windows app). The "Expected" values come from the verified SQL/Python results, so they are your test.

## Relationships (Model view)
| From (many) | To (one) | Direction |
|---|---|---|
| fact_orders[purchase_date] | dim_date[full_date] | single |
| fact_orders[customer_key] | dim_customer[customer_key] | single |
| fact_orders[customer_zip] | dim_geography[zip_code_prefix] | single |
| fact_order_items[order_id] | fact_orders[order_id] | single (from fact_orders) |
| fact_order_items[product_key] | dim_product[product_key] | single |
| fact_order_items[seller_key] | dim_seller[seller_key] | single |
| fact_payments[order_id] | fact_orders[order_id] | single |
| seller_segments[seller_id] | dim_seller[seller_id] | single, one-to-one |
Mark `dim_date` as a date table: select it -> **Table tools -> Mark as date table** -> column `full_date`.
Hide `customer_key`, `order_id` etc. in the model (right-click -> Hide in report view). No many-to-many, no bi-directional filters.

## Sales (Module A)
```
Orders = COUNTROWS(fact_orders)
```
Observed. Expected 99,441.
```
Orders With Items = CALCULATE(COUNTROWS(fact_orders), fact_orders[has_items] = 1)
```
Observed. Expected 98,666.
```
GMV = SUM(fact_orders[item_value])
```
Observed (price only, freight excluded, D-001). Expected 13,591,643.70.
```
GMV Delivered = CALCULATE([GMV], fact_orders[is_delivered] = 1)
```
Observed. Expected 13,221,498.11.
```
Freight Charged = SUM(fact_orders[freight_value])
```
Observed (charged to customer, not logistics cost). Expected 2,251,909.54.
```
AOV = DIVIDE([GMV], [Orders With Items])
```
Derived (excl. freight). Expected 137.75.
```
Payment Value = SUM(fact_payments[payment_value])
```
Observed. Expected 16,008,872.12.
```
Payment Share % = DIVIDE([Payment Value], CALCULATE([Payment Value], ALL(fact_payments[payment_type])))
```
Derived. Credit card should be about 78.3% with no filters.
```
MoM GMV % = 
VAR Prev = CALCULATE([GMV], DATEADD(dim_date[full_date], -1, MONTH))
RETURN DIVIDE([GMV] - Prev, Prev)
```
Derived. Use only inside the solid window (2017-01 to 2018-08).

## Orders and cancellations (Module B)
```
Cancelled Orders = SUM(fact_orders[is_cancelled])
Cancel Rate = DIVIDE([Cancelled Orders], [Orders])
Unavailable Orders = SUM(fact_orders[is_unavailable])
Unavailable Rate = DIVIDE([Unavailable Orders], [Orders])
```
Observed counts, Derived rates. Expected 625 / 0.63% and 609 / 0.61%.

## Delivery (Module C)
```
Delivered Measured = COUNT(fact_orders[is_late])
```
Orders delivered with a date (is_late is blank otherwise, D-023). Expected 96,470.
```
Late Orders = SUM(fact_orders[is_late])
Late Rate = DIVIDE([Late Orders], [Delivered Measured])
```
Derived. Expected 6,534 and 6.77%.
```
Avg Delivery Days = AVERAGE(fact_orders[delivery_days])
Avg Promised Days = CALCULATE(AVERAGE(fact_orders[promised_days]), NOT(ISBLANK(fact_orders[is_late])))
```
Derived. Expected 12.5 and 24.4.
```
Marketplace Late Rate = CALCULATE([Late Rate], REMOVEFILTERS())
Late Rate Gap (pts) = ([Late Rate] - [Marketplace Late Rate]) * 100
```
Derived. Gap is positive when worse than the marketplace.
```
Avg Review Score = AVERAGE(fact_orders[review_score_latest])
Low Review Share = DIVIDE(CALCULATE(COUNTROWS(fact_orders), fact_orders[review_score_latest] <= 2), COUNT(fact_orders[review_score_latest]))
```
Derived. Review score is order-level (latest review, D-005).

## Exposure (Module G) - never call these lost revenue
```
Late Item Value (Exposure) = CALCULATE([GMV], fact_orders[is_late] = 1)
```
Expected 985,924.34.
```
Late 8+ Days Value (Exposure) = CALCULATE([GMV], fact_orders[is_late] = 1, fact_orders[delay_days] >= 8)
```
Expected 447,382 (rounded).
```
Late And Low Review Value (Exposure) = CALCULATE([GMV], fact_orders[is_late] = 1, fact_orders[review_score_latest] <= 2)
```
Expected 619,012 (rounded).
```
Cancelled Item Value (Exposure) = CALCULATE([GMV], fact_orders[is_cancelled] = 1)
```
Expected 95,235.27 (understated: many cancelled orders have no item rows).
```
Cancelled Payment Value (Exposure) = CALCULATE(SUM(fact_orders[payment_value_total]), fact_orders[is_cancelled] = 1)
```
Expected 143,255.60.
```
Late Exposure % of GMV = DIVIDE([Late Item Value (Exposure)], [GMV])
```
Expected 7.25%.

## Sellers and categories (Modules D, A)
```
Active Sellers = DISTINCTCOUNT(fact_order_items[seller_key])
Seller GMV = SUM(fact_order_items[price])
Items Sold = COUNTROWS(fact_order_items)
Freight To Price % = DIVIDE(SUM(fact_order_items[freight_value]), SUM(fact_order_items[price]))
```
Observed / Derived. Expected 3,095 sellers; Seller GMV must equal GMV (13,591,643.70).
```
GMV Share % = DIVIDE([Seller GMV], CALCULATE([Seller GMV], ALL(dim_product[category_en])))
```
Use in the category visual. Top category share must match query K1.

## Customers (Module E) - person = customer_key (customer_unique_id)
```
Customers = CALCULATE(DISTINCTCOUNT(fact_orders[customer_key]), fact_orders[is_cancelled] = 0, fact_orders[is_unavailable] = 0)
```
Expected 94,990 (people with at least one non-cancelled purchase, D-025).
```
Repeat Customers = 
COUNTROWS(
    FILTER(
        VALUES(fact_orders[customer_key]),
        CALCULATE(COUNTROWS(fact_orders), fact_orders[is_cancelled] = 0, fact_orders[is_unavailable] = 0) >= 2
    )
)
Repeat Rate = DIVIDE([Repeat Customers], [Customers])
```
Derived. Expected 2,888 and 3.04%. This one is slower (95K customers); show it as a card, not in a big matrix.

## Scenario (what-if, not a forecast)
Create a parameter: **Modeling -> New parameter -> Numeric range**: Name `Target Late Rate`, minimum 0.03, maximum 0.10, increment 0.001, default 0.0677. It creates the measure `[Target Late Rate Value]`.
```
Late Orders Avoided (Scenario) = 
SUMX(
    VALUES(fact_orders[customer_state]),
    VAR M = [Delivered Measured]
    VAR L = [Late Orders]
    RETURN IF(M >= 100, MAX(0, L - [Target Late Rate Value] * M), 0)
)
```
Scenario. With the slider at 6.77% (type 0.0677) it should be close to **1,397** (Python scenario A uses the exact 6.77...% rate; small rounding difference is OK).
```
Exposure No Longer Late (Scenario) = [Late Orders Avoided (Scenario)] * DIVIDE([Late Item Value (Exposure)], [Late Orders])
```
Scenario (average late-order item value x avoided orders). Expected about 210,863 at the same setting. Label the visual "Scenario - not a forecast".
