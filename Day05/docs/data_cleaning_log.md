# Data Cleaning Log: Day 05

While working on this fashion analytics project, I came across a few data quality issues that affected how the datasets were imported, cleaned and analysed.

Some problems were easy to spot, while others took a little more investigation. I decided to document them here, including what I noticed, what caused the issue and how I fixed it.

This log covers the work I did in SQL Server, the issues I encountered while building the Power BI report and the checks I used to make sure the final numbers were consistent.

## A. SQL Server: Data Loading and Cleaning

These were some of the issues I encountered while importing and preparing the datasets in SQL Server.

| # | Problem | What I noticed | What caused it | How I fixed it |
|---|---|---|---|---|
| 1 | Embedded commas in `company_regions` | Some columns shifted to the right after importing the file. | The regions column contained commas, which confused the CSV delimiter. | Saved the file as `.tsv` and used `FIELDTERMINATOR = '\t'` during import. |
| 2 | Incorrect characters (é, ñ, å) | Some brand and country names appeared as strange characters, such as `├⌐`. | SQL Server was reading the UTF-8 file using the wrong character encoding. | Added `CODEPAGE = '65001'` to `BULK INSERT` and used `NVARCHAR` columns. |
| 3 | `\r` attached to `annual_revenue` | `LEN()` returned 11 instead of 10 for some values, and `TRY_CAST` returned NULL. This caused records to be excluded from my query. | The file used Windows CRLF line endings, and the carriage return was being included in the last column. | Removed `CHAR(13)` using `REPLACE()` before converting the values. I also used `ROWTERMINATOR = '\n'`. |
| 4 | `\r` in `return_reason` | Rows that should have contained NULL values instead contained `CHAR(13)`. | The same CRLF line-ending issue affected the boutique dataset. | Removed `CHAR(13)` before applying `NULLIF()`. I also ran a one-time UPDATE on the imported table. |
| 5 | Text `'NULL'` in `size` and `customer_rating` | SQL Server treated the word NULL as an actual text value instead of a missing value. | The original file exported missing values as the text `'NULL'`. | Used `NULLIF(col, 'NULL')` before applying `TRY_CAST()`. |
| 6 | `CASUAL WEAR.` and `CASUAL WEAR` | The same clothing category appeared as two different categories. | One version had an unnecessary full stop at the end. | Used `REPLACE(col, '.', '')` to remove the extra punctuation. |
| 7 | `years` contained labels like `company_revenue_2022` | The year column was stored as text labels, making it difficult to use for time-based analysis. | The original dataset stored the year as part of a longer label. | Extracted the last four characters using `RIGHT(..., 4)` and created a `fiscal_year` field. |
| 8 | `company_regions` stored as one text value | I couldn't easily filter or group the companies by region. | Multiple regions were combined into a single text field. | Created a region count and six continent-level BIT flags to make filtering easier. |
| 9 | `country_of_origin` contained mixed city and country values | Some records were difficult to group by country because the format wasn't consistent. | City and country information were stored together in one column. | Split the values at the first comma and removed unnecessary full stops. |
| 10 | YSL used `' in '` instead of a comma | The city and country values could not be separated using the same logic as the other brands. | YSL had an unusual format in the source data. | Replaced `' in '` with a comma before splitting the column. I had to include the trailing space because using `' in'` could affect words such as "Latin". |
| 11 | `retail stores` contained decimal values | Some store counts appeared as values like 62.4166, which didn't make sense as a whole store count. | The source contained averaged figures. | Rounded the values and converted them to `INT`. |
| 12 | `total_revenue` was identical across all 12 years | At first, it looked like the same revenue was being reported every year. | The column was actually a static reference figure, not annual revenue. | Renamed it to `peak_reported_revenue` to avoid confusing it with the actual yearly revenue. My analysis uses `annual_revenue`. |
| 13 | Nike's 2012 store count was 1,032, compared with 86 from 2013–2023 | This created an unusually large difference in revenue per store, roughly 13 times the other years. | The 2012 figure was inconsistent with the remaining records. I couldn't confirm the original cause. | Set the 2012 value to 86 based on the other 11 years and documented this assumption. |
| 14 | `TOP 5` was left in a `SELECT INTO` query | My clean and master tables unexpectedly contained only five records. | I had used `TOP 5` while testing the query and forgot to remove it before creating the final tables. | Removed `TOP 5` and rebuilt the tables. The final row counts are now 156, 2,176 and 13. |
| 15 | Column names didn't match the original file headers | Some converted columns returned NULL values even though the source data contained values. | The column names in my table definitions didn't match the actual file headers. | Checked the original headers and corrected the raw table column definitions. |

## B. Power BI: Dashboard Issues and Fixes

After preparing the data in SQL Server, I moved to Power BI to build the two-page report.

I also encountered a few issues during this stage, particularly with DAX, sorting, aggregations and visual selection.

| Problem | What I noticed | How I fixed it |
|---|---|---|
| Used a measure where a column was needed (`Growth Outcome`) | The calculation needed to classify each individual brand-year record. | Created `Growth Outcome` as a calculated column instead of a measure. |
| Circular dependency when sorting `season` using a DAX column | Power BI couldn't resolve the sorting dependency. | Created `Season Order` in Power Query and used Sort by Column. |
| Revenue per store was being summed across 12 years | The displayed values were much higher than expected. | Changed the aggregation from Sum to Average. |
| Selected a 100% stacked bar chart by mistake | The visual was showing proportions instead of the comparisons I wanted. | Changed it to a clustered bar chart. |
| A blank bar showing 1,856 appeared in return reasons | Non-returned products were being counted as a blank return reason. | Applied a visual-level filter to exclude blank `return_reason` values. |
| Power BI rejected my custom theme JSON | The theme file wasn't being accepted. | Checked the JSON formatting and changed the `textClasses` colours to plain hexadecimal strings. |

## C. Validation Checks

After cleaning the data and building the dashboard, I ran a few checks to make sure the numbers in SQL Server agreed with what I was seeing in Power BI.

These were the main checks I used:

| Check | Expected result | What I confirmed |
|---|---|---|
| Final table row counts | 156 / 2,176 / 13 | The three tables had the expected number of records, and `fashion_master` contained 156 rows. |
| Returned vs. non-returned products | 320 returns and 1,856 non-returns | 2,176 total products minus 320 returns gave 1,856 non-returned products. |
| Return rate | 14.7% | The calculation `320 / 2,176` matched the dashboard's return rate. |
| Return reasons | Six reasons summing to 320 | The six return reason categories added up to the total number of returned products. |
| Growth outcome donut chart | 143 records | The total matched 13 brands multiplied by 11 years with defined growth values. |
| Inventory value by brand | Approximately $5.3M | The brand-level inventory values added up to approximately the same amount displayed on the dashboard card. |

## Final Thoughts

One thing I learned from this project is that data cleaning is not always as straightforward as removing duplicates or filling missing values.

Some of the issues I encountered were caused by file formatting, character encoding, inconsistent text values and even mistakes in my own SQL queries.

The `TOP 5` issue was a good reminder to check the final output of a query before using it to create permanent tables.

I also learned that not every unusual value should be changed immediately. For example, Nike's 2012 store count required further investigation. Since I couldn't confirm the original figure, I documented the adjustment rather than presenting it as a verified fact.

Another important lesson was validation. I didn't want to assume that a dashboard card was correct just because it displayed a reasonable-looking number. I went back to the underlying data and checked the calculations.

Overall, this project gave me more practical experience with SQL Server data preparation, Power BI troubleshooting and the importance of documenting decisions made during an analysis.

**I'm learning that good analysis starts long before the dashboard is built.**
