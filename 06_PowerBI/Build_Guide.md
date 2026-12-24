# Build Guide: from CSV to dashboard (about 2 to 3 hours)

You build the `.pbix`; nothing here claims it exists until you save it as `06_PowerBI/Marketplace_Dashboard.pbix`.

1. **Export the data** (PowerShell, project folder, `.venv` active):
   `$env:MYSQL_PWD = '<your-local-mysql-password>'` then `python 05_Python/src/export_for_powerbi.py` then `Remove-Item Env:MYSQL_PWD`.
   Check that `06_PowerBI\data` now has 9 CSV files.
2. **Open Power BI Desktop** (blank report). **Home -> Transform data**. Do `PowerQuery_Import_Guide.md` steps A, B, C. Check the row counts.
3. **Model view:** create the 8 relationships from `DAX_Measures.md`. Mark `dim_date` as a date table. Hide key columns.
4. **Measures:** create the `_Measures` table and paste every measure from `DAX_Measures.md`. For each one, drop it on a card and compare with the "Expected" value. Write any difference down and tell me.
5. **Theme:** View -> Themes -> Browse for themes -> `theme.json`.
6. **Build pages 1 to 5** following `Dashboard_Design.md`. Page 1 first; tick off each visual.
7. **Slicers:** add Month and State, then **View -> Sync slicers** to sync pages 1 to 4.
8. **Test (checklist):**
   - [ ] No filters: GMV 13,591,643.70, Orders 99,441, Late Rate 6.77%, Customers 94,990.
   - [ ] Filter State = SP: numbers change and nothing shows an error.
   - [ ] Every card has a label (Observed / Derived / Exposure / Scenario) in its tooltip or subtitle.
   - [ ] Footer text on every page.
9. **Save** as `06_PowerBI/Marketplace_Dashboard.pbix`. Take screenshots of each page (**File -> Export -> PDF** also works) for the portfolio.
10. **Tell me the results of step 4 and 8.** Only then I will describe the dashboard as built.

Common problems: a zip code shows without its leading zero = the column type is not Text. A measure shows blank = a relationship is missing or points the wrong way. Customers wrong = `is_cancelled`/`is_unavailable` columns are not whole numbers.
