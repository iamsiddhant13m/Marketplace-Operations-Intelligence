# Power Query Import Guide

You load **CSV files** exported from your MySQL analytics layer. No database driver needed.
Make the files first: `python 05_Python/src/export_for_powerbi.py` (creates `06_PowerBI/data/*.csv`).

## Step A: one parameter for the folder
1. Power BI Desktop -> **Home -> Transform data** (opens Power Query).
2. **Home -> Manage Parameters -> New Parameter**. Name: `DataFolder`, Type: Text, Current Value:
   `C:\Users\SIDDHANT MISHRA\Documents\Marketplace-Operations-Intelligence\06_PowerBI\data\`
   (keep the final backslash). If the project moves, change only this one value.

## Step B: one query per table
For each table: **Home -> New Source -> Blank Query**, then **Home -> Advanced Editor**, delete everything, paste the code below, click **Done**, and rename the query to the table name (right-click -> Rename).
Types are set explicitly so zip codes keep their leading zeros and numbers are numbers.

### dim_date
```
let
  Source = Csv.Document(File.Contents(DataFolder & "dim_date.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"date_key", Int64.Type}, {"full_date", type date}, {"year_num", Int64.Type}, {"quarter_num", Int64.Type}, {"month_num", Int64.Type}, {"month_name", type text}, {"month_label", type text}, {"day_of_week", Int64.Type}, {"day_name", type text}, {"is_weekend", Int64.Type}}, "en-US"),
  SolidWindow = Table.AddColumn(Typed, "in_solid_window", each if [month_label] >= "2017-01" and [month_label] <= "2018-08" then "Yes" else "No (sparse)", type text)
in
  SolidWindow
```

### dim_geography
```
let
  Source = Csv.Document(File.Contents(DataFolder & "dim_geography.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"zip_code_prefix", type text}, {"city", type text}, {"state", type text}, {"macro_region", type text}, {"has_coordinates", Int64.Type}}, "en-US")
in
  Typed
```

### dim_customer
```
let
  Source = Csv.Document(File.Contents(DataFolder & "dim_customer.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"customer_key", Int64.Type}, {"zip_code_prefix", type text}, {"city", type text}, {"state", type text}}, "en-US")
in
  Typed
```

### dim_seller
```
let
  Source = Csv.Document(File.Contents(DataFolder & "dim_seller.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"seller_key", Int64.Type}, {"seller_id", type text}, {"zip_code_prefix", type text}, {"city", type text}, {"state", type text}}, "en-US")
in
  Typed
```

### dim_product
```
let
  Source = Csv.Document(File.Contents(DataFolder & "dim_product.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"product_key", Int64.Type}, {"product_id", type text}, {"category_en", type text}, {"weight_g", Int64.Type}, {"volume_cm3", Int64.Type}}, "en-US")
in
  Typed
```

### fact_orders
Adds two helper columns: `purchase_date` (the date part, used for the date relationship) and `promised_days` (days promised at purchase).
```
let
  Source = Csv.Document(File.Contents(DataFolder & "fact_orders.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"order_id", type text}, {"customer_key", Int64.Type}, {"customer_zip", type text}, {"customer_state", type text}, {"order_status", type text}, {"purchased_at", type datetime}, {"delivered_customer_at", type datetime}, {"estimated_delivery_date", type date}, {"delivery_days", Int64.Type}, {"delay_days", Int64.Type}, {"is_delivered", Int64.Type}, {"is_cancelled", Int64.Type}, {"is_unavailable", Int64.Type}, {"is_late", Int64.Type}, {"has_items", Int64.Type}, {"item_count", Int64.Type}, {"seller_count", Int64.Type}, {"item_value", type number}, {"freight_value", type number}, {"payment_value_total", type number}, {"review_score_latest", Int64.Type}}, "en-US"),
  AddDate = Table.AddColumn(Typed, "purchase_date", each if [purchased_at] = null then null else DateTime.Date([purchased_at]), type date),
  AddPromised = Table.AddColumn(AddDate, "promised_days", each if [purchased_at] = null or [estimated_delivery_date] = null then null else Duration.Days([estimated_delivery_date] - DateTime.Date([purchased_at])), Int64.Type)
in
  AddPromised
```

### fact_order_items
```
let
  Source = Csv.Document(File.Contents(DataFolder & "fact_order_items.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"order_id", type text}, {"order_item_id", Int64.Type}, {"product_key", Int64.Type}, {"seller_key", Int64.Type}, {"price", type number}, {"freight_value", type number}}, "en-US")
in
  Typed
```

### fact_payments
```
let
  Source = Csv.Document(File.Contents(DataFolder & "fact_payments.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"order_id", type text}, {"payment_sequential", Int64.Type}, {"payment_type", type text}, {"payment_installments", Int64.Type}, {"payment_value", type number}}, "en-US")
in
  Typed
```

### seller_segments (from notebook 05)
```
let
  Source = Csv.Document(File.Contents(DataFolder & "seller_segments.csv"), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
  Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
  Typed = Table.TransformColumnTypes(Promoted, {{"seller_id", type text}, {"seller_state", type text}, {"seller_orders", Int64.Type}, {"gmv", type number}, {"late_orders", Int64.Type}, {"late_pct", type number}, {"cancel_pct", type number}, {"avg_review_score", type number}, {"flags", Int64.Type}, {"reliability", type text}, {"volume_tier", type text}, {"segment", type text}}, "en-US")
in
  Typed
```

## Step C: load
**Home -> Close & Apply**. Loading ~600K rows takes under a minute.

## Quick check after loading (before building any visual)
In **Data view**, click `fact_orders`: the status bar shows **99,441 rows**. `fact_order_items` 112,650 · `fact_payments` 103,886 · `dim_seller` 3,095 · `dim_product` 32,951 · `dim_customer` 96,096 · `dim_date` 1,096 · `seller_segments` 634.
If a count is different, stop and tell me before continuing.

## Notes
- Reviews are not loaded separately: the latest review score per order is already in `fact_orders[review_score_latest]` (D-005).
- Raw data is never changed; these are copies of the analytics layer.
