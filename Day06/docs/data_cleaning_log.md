# Data Cleaning Log – Day 06: NERC DisCo Analysis

This document contains the issues I came across while extracting, cleaning and preparing the NERC electricity distribution data for analysis.

The original data came from two NERC quarterly reports (2026/Q1 and 2026/Q2). Since each report contains information for two quarters, I had to combine the figures carefully to avoid duplicates and use the correct values.

**A quick look at the data:**
- Raw data extracted: 240 rows
- Reports used: 2
- Tables extracted per report: 10
- Final master table: 36 rows
- Coverage: 3 quarters × 12 records (11 DisCos + All DisCos)

## A. Extracting the Tables with Python

My first challenge was getting the tables out of the PDF reports correctly. Some tables were not detected properly, while others had formatting differences that affected the extraction.

Here are the issues I encountered and how I handled them.

| # | What went wrong | What I noticed | What I did | Result |
|---|---|---|---|---|
| 1 | Some table cells were merged or split incorrectly. | Values like `1,189.68 932.47 78.38` appeared in one cell instead of separate columns. Four tables were not detected correctly. | I changed the extraction approach and used line-by-line regex matching to identify a DisCo name followed by its numerical values. | Values were extracted as printed in the reports. |
| 2 | PDF page numbers did not match the printed page numbers. | The PDF page number was 7 pages ahead of the printed number. Some referenced pages, including 42, 65 and 66, contained paragraphs instead of tables. | Instead of depending only on page numbers, I searched for each table using its caption keywords. | All 10 tables were found in both reports. |
| 3 | One table had a different caption format in the Q1 report. | Table 6's caption continued onto another line, and its wording was slightly different. My first extraction returned 0 rows. | I added the alternative caption wording to the extraction logic. | All 12 rows were extracted. |
| 4 | The national ATC&C row was split across three lines in the Q1 report. | Table 8 initially returned 11 rows instead of 12, and the variance figures were missing. | I rebuilt the national row using the information on the "MYTO Level" line. The missing variances were calculated later in SQL. | The table now contains 12 rows. |
| 5 | Some paragraphs were being mistaken for table records. | Lines mentioning DisCos, such as `Port Harcourt (-6.39pp)`, were creating extra rows. | I added a check to accept a row only when the number of numerical values matched the expected table structure. | Paragraphs were skipped instead of being treated as data. |

## B. Loading the Data and Checking the Raw Values in SQL Server

After extracting the tables, I loaded the CSV into SQL Server.

I also checked the raw values before moving on to the cleaning and transformation stages.

| # | What I noticed | Evidence | What I did | Result |
|---|---|---|---|---|
| 6 | Some numbers contained commas. | For example, `1,189.68`. This affected 121 cells. | I used `BULK INSERT` with `FORMAT = 'CSV'` and initially loaded the columns as text to avoid conversion problems. | All 240 rows loaded successfully, arranged in 20 groups of 12. |
| 7 | Some columns contained hidden carriage returns from Windows line endings. | A check on column `c9` helped identify the issue. | I handled this in my `fn_ToNum` function and included a check during loading. | No affected rows remained. |
| 8 | DisCo names were written in different ways. | I found 15 different spellings and variations for 12 names, including `PH`, `P/Harcourt` and `Port Harcourt`. I also found `Total` and `All DisCos`. | I created a `NameMap` lookup table to standardise the names. | The records were reduced to 11 DisCos and one `All DisCos` category. |
| 9 | One value had two minus signs. | Ikeja, Table 8: `--7.19`. | I corrected the double minus sign to a single minus sign. | The value became `-7.19`. |
| 10 | Some values had asterisks attached to them. | Two cells contained values such as `*91,992` in Table 16. | I removed the asterisks and later confirmed that these were restated figures. | The values could now be converted to numbers. |
| 11 | Empty strings could be mistaken for zero. | During testing, I found that `TRY_CAST('' ...)` could return 0 rather than NULL. | I used `NULLIF(..., '')` before converting the values. | Empty cells remained NULL instead of becoming zero. |
| 12 | Some values might fail during numeric conversion. | I used a query to check for values that could not be converted. | No additional correction was needed. | No failed conversions were found. |

## C. Combining the Two NERC Reports

This was another important part of the project.

Each report contained two quarters of data, with the previous quarter and current quarter presented side by side. I needed to bring them together without assigning figures to the wrong quarter or counting the same quarter twice.

| # | Issue | What I found | What I did | Result |
|---|---|---|---|---|
| 13 | The reports contained two quarters in the same table. | Previous and current quarter figures appeared in separate columns. | I used a `ReportMap` and an unpivoting process to separate the previous and current values. | 48 version records were created. |
| 14 | Table 16 had a different column order in the two reports. | The Q1 report placed the current quarter first, while the Q2 report placed the previous quarter first. | I introduced a `t16_current_first` flag to handle the difference. | Values were assigned to the correct quarters. |
| 15 | The national ATC&C variance was missing in the Q1 report. | Some variance cells were blank. | I calculated the missing values using `target - actual`, following NERC's definition. | The national variance was calculated as -20.52 percentage points. |
| 16 | 2026/Q1 appeared in both reports. | The same quarter was available in the Q1 and Q2 reports. | I compared the two versions and used the later restated value where a change existed. Otherwise, I retained the original value. | The final table contains 36 records, one for each DisCo or national row per quarter. |
| 17 | Some figures had been updated in the later report. | I compared the original and restated figures in Table 16. | I used the later figures where NERC had made changes. | Only Table 16 changed: national meter installations went from 357,495 to 426,985; Ibadan from 48,619 to 91,992; and Kano from 437 to 26,554. All other fields were unchanged. |

## D. Checking Whether the Final Numbers Made Sense

After cleaning and combining the data, I carried out a few checks to see whether the results agreed with the original NERC reports.

| Check | What I got |
|---|---|
| Comparing the sum of the 11 DisCos with NERC's printed national total (0.1% tolerance). | 25 checks passed; 1 source difference. |
| Recalculating ATC&C using `(1 - BE × CE)` and comparing it with NERC's reported figures. | All 36 records matched within 0.01. |
| Checking for missing values (NULLs). | The only empty customer snapshot was 2025/Q4, which was not provided in the reports. |
| Checking the number of records at each stage. | 240 raw rows, 48 version rows and 36 final master rows. |

**About the one difference I found:**

The difference came from 2025/Q4 energy received.

When I added the figures for the 11 DisCos, I got ₦970.21 billion, while NERC's printed national total was ₦969.19 billion. This represents a difference of approximately 0.105%.

I checked the individual DisCo figures against their billing efficiency. Each row was consistent, with a maximum gap of 0.02. The printed national total also agreed with NERC's printed national billing efficiency.

Based on these checks, I treated it as an inconsistency in the source table rather than changing the individual DisCo figures to force a match.

For national-level analysis, I retained NERC's published national total.

## E. Some Bugs I Caught While Building the Analysis

Not every problem came from the original PDF data. I also encountered a few issues in my own SQL code while developing the project.

These are worth documenting because some of them affected how the final results were calculated.

- **A join that produced too many rows:** I initially missed the `disco_name` condition in one of my joins. This caused the number of records to multiply, and the query kept running without finishing. I corrected the join condition and added a 48-row check to help catch the problem if it happens again.

- **A spelling mistake in my lookup table:** I had entered `Ek0` instead of `Eko`. A check that compared the names against the DisCo dimension helped me find and correct it.

- **An incorrect ATC&C formula:** I had a reversed formula and some column aliases were also swapped. The recomputation check and comparison with the PDF helped me identify the mistake.

- **A problem with the double minus sign:** My first version of the conversion function removed both minus signs from `--7.19`. This gave the wrong result. I caught it during testing and corrected the function to return `-7.19`.

These checks helped me catch issues before using the figures in Power BI.

## F. Power BI Setup Notes

After preparing and validating the data in SQL Server, I connected the results to Power BI.

I used three SQL views:

- `vw_DisCoDashboard`
- `vw_NationalKPI`
- `vw_DisCoScorecard`

A few things I had to adjust during the setup:

- I removed the relationships that Power BI created automatically because the three views were designed to work independently.
- My KPI measures read from the dashboard view so that the quarter slicer would work correctly.
- I used `is_total` to separate national records from individual DisCo records.
- The annualised KPI card uses the selected quarter multiplied by four. The ₦1.39 trillion figure, calculated from all three quarters, is available in the SQL output.

---

**Last updated:** 16 December 2026

**Project:** Day 06/30 – The ₦1.4 Trillion Leak

**Tools used:** Python · SQL Server · Power BI