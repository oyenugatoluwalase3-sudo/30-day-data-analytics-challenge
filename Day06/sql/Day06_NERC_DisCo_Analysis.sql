-- ====================================================
-- 30-DAY DATA ANALYTICS CHALLENGE
-- DAY 06 :		₦1.4 Trillion in Revenue Losses? 
--				Where Is the Money Going Across Nigeria's 11 DisCos?
--				And what does the data tell us about the opportunity for smart-metering businesses?
-- Tool Stack : SQL Server (2019) + Power BI
-- Dataset    : NERC Quarterly Reports 2026/Q1 and 2026/Q2
--              (Tables 3-10, 15, 16) -> nerc_raw_all.csv
--              240 rows = 2 reports x 10 tables x 12 rows
-- Author     : Oyenuga Toluwalase
-- ====================================================

/*
HOW TO RUN
  1. Run the Python extractor to create nerc_raw_all.csv (240 rows).
  2. Change the file path in Section 2.
  3. Run the sections in order. Every check has an "Expected" comment.

SECTIONS
  1 Setup          4 Raw data checks      7 Validation
  2 Load           5 Cleaning toolkit     8 Analysis
  3 Data dictionary 6 Master table        9 Power BI views
*/


-- ====================================================
-- SECTION 1 : SETUP
-- Drop everything we create (dependencies first) so the
-- script can be re-run safely, then recreate the schema.
-- ====================================================

USE [30_Days_Analytics_ChallengeDB];
GO

DROP VIEW     IF EXISTS Challenge_day06.vw_NationalKPI;
DROP VIEW     IF EXISTS Challenge_day06.vw_DisCoScorecard;
DROP VIEW     IF EXISTS Challenge_day06.vw_DisCoDashboard;
DROP TABLE    IF EXISTS Challenge_day06.DisCo_Quarterly;
DROP TABLE    IF EXISTS Challenge_day06.DisCo_Versions;
DROP TABLE    IF EXISTS Challenge_day06.ReportMap;
DROP TABLE    IF EXISTS Challenge_day06.NERC_Clean;
DROP TABLE    IF EXISTS Challenge_day06.NameMap;
DROP TABLE    IF EXISTS Challenge_day06.dim_DisCo;
DROP TABLE    IF EXISTS Challenge_day06.NERC_Raw;
DROP FUNCTION IF EXISTS Challenge_day06.fn_ToNum;
DROP SCHEMA   IF EXISTS Challenge_day06;
GO

CREATE SCHEMA Challenge_day06;
GO


-- ====================================================
-- SECTION 2 : LOAD THE RAW DATA
-- Everything is stored as text first, so a dirty value
-- (commas, *, --) can never make the load fail.
-- ====================================================

CREATE TABLE Challenge_day06.NERC_Raw (
    report_label  VARCHAR(10),
    table_no      VARCHAR(5),
    pdf_page      VARCHAR(5),
    disco_raw     VARCHAR(30),
    c1 VARCHAR(20), c2 VARCHAR(20), c3 VARCHAR(20),
    c4 VARCHAR(20), c5 VARCHAR(20), c6 VARCHAR(20),
    c7 VARCHAR(20), c8 VARCHAR(20), c9 VARCHAR(20)
);
GO

-- << CHANGE THIS PATH >>
BULK INSERT Challenge_day06.NERC_Raw
FROM 'C:\Users\Admin\Downloads\Day06Data\nerc_raw_all.csv'
WITH (
    FORMAT   = 'CSV',
    FIRSTROW = 2,
    TABLOCK
);
GO

-- 2.1 Row counts
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT CONCAT(report_label, '-', table_no)) AS report_table_groups
FROM Challenge_day06.NERC_Raw;
GO

-- 2.2 Every report/table group must hold exactly 12 rows (11 DisCos + 1 total)
SELECT report_label, table_no, COUNT(*) AS rows_loaded
FROM Challenge_day06.NERC_Raw
GROUP BY report_label, table_no
HAVING COUNT(*) <> 12;
GO

-- 2.3 Stray carriage returns from the CSV line endings
SELECT COUNT(*) AS rows_with_cr
FROM Challenge_day06.NERC_Raw
WHERE c9 LIKE '%' + CHAR(13) + '%';
GO


-- ====================================================
-- SECTION 3 : DATA DICTIONARY
-- ====================================================
/*
----------------------------------------------------
3.1 GLOSSARY
----------------------------------------------------
DisCo    Distribution company (11 in Nigeria)
GenCo    Generation company (power plant owner)
NERC     Nigerian Electricity Regulatory Commission
NBET     Nigerian Bulk Electricity Trading plc (buys from GenCos)
MO       Market Operator (transmission and system services)
MYTO     Multi-Year Tariff Order (the regulator's tariff and loss targets)
PCC      Partially Contracted Capacity (energy a DisCo must pay for, take-or-pay)
DRO      DisCos Remittance Obligation: the part of the GenCo invoice billed
         to DisCos. The rest is a tariff subsidy invoiced to the Federal Government.
EAE      Energy Accounting Efficiency = energy billed / energy received (%)
BE       Billing Efficiency = value billed / value of energy received (%)
CE       Collection Efficiency = cash collected / value billed (%)
ATC&C    Aggregate Technical, Commercial and Collection loss (%)
         = (1 - BE x CE) x 100
pp       percentage points

----------------------------------------------------
3.2 UNDERSTANDING THE RAW DATA (NERC_Raw)
----------------------------------------------------

The raw data is stored in a table called NERC_Raw.

It contains the following columns:
report_label | table_no | pdf_page | disco_raw | c1 ... c9

The NERC reports compare two quarters at a time. This means
some tables contain figures for both the previous quarter
and the current quarter.

Here is how the two reports are structured:

- 2026Q1 report: compares 2025/Q4 with 2026/Q1.
- 2026Q2 report: compares 2026/Q1 with 2026/Q2.

I checked the tables in both reports to understand what each
column represents before using the figures in SQL.

Below is how I interpreted the columns:

T3 - Energy Offtake (PDF pages 37 / 37)
     c1-c3: Previous quarter figures
        c1 = Energy offtake (MWh/h)
        c2 = Available PCC (MWh/h)
        c3 = Offtake performance (%)

     c4-c6: Current quarter figures, in the same order.

T4 - Energy Accounting (PDF pages 39 / 38)
     c1-c3: Previous quarter
        c1 = Energy offtake (GWh)
        c2 = Energy billed (GWh)
        c3 = Energy Accounting Efficiency (EAE %)

     c4-c6: Current quarter, in the same order.

T5 - Billing Efficiency (PDF pages 40 / 40)
    c1-c3: Previous quarter
        c1 = Value of energy received (NGN bn)
        c2 = Value of energy billed (NGN bn)
        c3 = Billing Efficiency (BE %)

    c4-c6: Current quarter, in the same order.

    One thing I had to be careful about here is the meaning
    of "energy received". It represents the value of energy
    delivered to a DisCo, based on the allowed tariff.
    It does not mean the amount of cash received.

T6 - Billing Efficiency vs Energy Accounting Efficiency
     (PDF pages 41 / 41)

    c1-c3: Previous quarter
        c1 = Billing Efficiency (BE %)
        c2 = Energy Accounting Efficiency (EAE %)
        c3 = Variance (percentage points)

    c4-c6: Current quarter, in the same order.

T7 - Collection (PDF pages 43 / 42)
    c1-c3: Previous quarter
        c1 = Total billings (NGN bn)
        c2 = Amount collected (NGN bn)
        c3 = Collection Efficiency (CE %)

    c4-c6: Current quarter, in the same order.

T8 - ATC&C Loss (PDF pages 45 / 45)

    This table is slightly different because its columns
    do not follow the same previous-quarter/current-quarter
    arrangement as the earlier tables.

    c1 = MYTO allowed loss target (%)
    c2 = Previous quarter ATC&C loss (%)
    c3 = Current quarter ATC&C loss (%)
    c4 = Previous quarter variance (percentage points)
    c5 = Current quarter variance (percentage points)
    c6 = Current quarter revenue loss/gain (%)

    The variance is calculated as:
    Target - Actual ATC&C loss.

    A negative result means the actual loss is above the
    allowed target.

    There was also an issue in the Q1 report where the
    "All DisCos" row was split across three lines and did
    not include the variance figures. I rebuilt the row
    during extraction and calculated the missing variances
    in SQL.

T9 - GenCo and DRO Invoices (PDF pages 47 / 47)

    This table contains figures for the current quarter only.

    c1 = Total GenCo invoice (NGN bn)
    c2 = DRO-adjusted NBET invoice (NGN bn)

T10 - Remittance (PDF pages 49 / 49)

    This table contains invoice and payment information
    for the current quarter, alongside the previous and
    current remittance performance percentages.

    c1 = NBET invoice (NGN bn)
    c2 = Market Operator (MO) invoice (NGN bn)
    c3 = Combined NBET and MO invoice (NGN bn)
    c4 = Amount paid to NBET (NGN bn)
    c5 = Amount paid to MO (NGN bn)
    c6 = Combined NBET and MO payments (NGN bn)
    c7 = Previous quarter remittance performance (%)
    c8 = Current quarter remittance performance (%)

T15 - Customers and Metering (PDF pages 63 / 64)

    Unlike most of the other tables, T15 is a snapshot
    rather than a record of activity throughout a quarter.

    It shows the position of each DisCo at the end of the
    current quarter.

    - Q1 report: 31 March 2026
    - Q2 report: 30 June 2026

    c1 = Active customers
    c2 = Metered customers
    c3 = Metering rate (%)

T16 - Meter Deployment (PDF pages 64 / 65)

    This table records the number of meters installed
    during each quarter.

    The column order was not consistent between the reports:

    Q2 report:
        c1 = Previous quarter
        c2 = Current quarter

    Q1 report:
        c1 = Current quarter
        c2 = Previous quarter

    c3 = Percentage change between the current and
         previous quarters.

    I accounted for this difference when combining
    the two reports so that the figures would be assigned
    to the correct quarters.


----------------------------------------------------
3.3 TABLES CREATED FOR THE ANALYSIS
----------------------------------------------------

After reviewing the raw data, I created a few additional
tables to make the data easier to clean, compare and analyse.

The tables are:

1. NERC_Clean

   This is the cleaned version of the raw data.

   I converted the values in c1-c9 into numeric columns
   (n1-n9) so that they could be used properly in SQL
   calculations.

   I also standardised the DisCo names to avoid treating
   different spellings of the same company as separate
   records.

2. dim_DisCo

   This table contains basic information about the 11
   DisCos, including their codes, headquarters cities
   and geopolitical zones.

3. NameMap

   I used this table to keep track of the different names
   and spellings found in the PDF reports.

   Each version is mapped to one standard DisCo name.

4. ReportMap

   This table records which quarters are covered by each
   report. It also stores the column-order information
   needed to handle the difference in T16.

5. DisCo_Versions

   I kept the figures exactly as they appeared in each
   report before deciding which values to use in the
   final dataset.

   It contains a previous-quarter and current-quarter
   record for each DisCo in each report.

   This also makes it possible to check whether NERC
   changed or restated any figures in a later report.

6. DisCo_Quarterly

   This is the main table I used for the analysis.

   It brings together the figures from the different
   NERC tables into one record per DisCo per quarter.

   The expected structure is:

   - 11 electricity distribution companies.
   - 1 national record labelled 'All DisCos'.
   - 3 quarters: 2025/Q4, 2026/Q1 and 2026/Q2.
   - 36 records in total.

   One important rule I applied was to give priority
   to the later report whenever both reports contained
   figures for the same quarter.

   For example, when the Q2 report restated a figure
   previously reported in Q1, I used the updated figure.

   However, if the later report had a blank value, I kept
   the original figure instead of replacing it with NULL.


----------------------------------------------------
3.4 MAIN TABLE: DisCo_Quarterly
----------------------------------------------------

This is the table that brings the cleaned information
together for the actual analysis.

I grouped the columns into sections to make it easier
to understand what each figure represents.

KEY INFORMATION

disco_name
    Name of the DisCo. There are 11 individual DisCos
    and one national record called 'All DisCos'.

is_total
    Identifies whether a record represents the national
    total or an individual DisCo.
    1 = National record
    0 = Individual DisCo

quarter_label
    The quarter being reported:
    2025/Q4, 2026/Q1 or 2026/Q2.


ENERGY PERFORMANCE

offtake_mwh_h
    Average energy taken by the DisCo per hour (MWh/h).
    Source: T3

available_pcc_mwh_h
    Available partially contracted capacity (MWh/h).
    Source: T3

offtake_perf_pct
    Offtake performance as a percentage of available PCC.
    Source: T3

offtake_gwh
    Total energy received during the quarter (GWh).
    Source: T4

billed_gwh
    Energy billed to customers during the quarter (GWh).
    Source: T4

eae_pct
    Energy Accounting Efficiency. This compares energy
    billed with energy received.
    Source: T4


BILLING AND COLLECTION

received_ngn_bn
    Value of energy received, based on the allowed tariff.
    This is not cash collected.
    Source: T5

billed_ngn_bn
    Value of energy billed to customers (NGN bn).
    Source: T5

billing_eff_pct
    Percentage of the value of energy received that
    was successfully billed.
    Source: T5

be_eae_variance_pp
    Difference between Billing Efficiency (BE) and
    Energy Accounting Efficiency (EAE), measured in
    percentage points.

    NERC flags differences above 2 percentage points.
    Source: T6

collection_ngn_bn
    Actual amount of money collected from customers
    (NGN bn).
    Source: T7

collection_eff_pct
    Percentage of billed amounts that were collected.
    Source: T7


ATC&C LOSS AND TARGET

atcc_target_pct
    MYTO allowed ATC&C loss target (%).
    Source: T8

atcc_loss_pct
    Reported ATC&C loss percentage.
    Source: T8

atcc_variance_pp
    Difference between the allowed target and actual
    ATC&C loss, measured in percentage points.

    Calculated as:
    Target - Actual loss

    A negative result means the DisCo is performing
    above its allowed loss level.
    Source: T8

atcc_rev_loss_pct
    Reported revenue loss or gain compared with the
    expected revenue level (%).

    This figure relates to the current quarter only.
    Source: T8


UPSTREAM INVOICES AND REMITTANCES

These columns contain information about invoices
received from upstream market participants and the
payments made by the DisCos.

Most of these figures are available for the current
quarter only.

genco_invoice_ngn_bn
    Total GenCo invoice amount (NGN bn).
    Source: T9

dro_invoice_ngn_bn
    DRO-adjusted NBET invoice amount representing
    the DisCos' share (NGN bn).
    Source: T9

nbet_invoice_ngn_bn
    NBET invoice amount to the DisCo (NGN bn).
    Source: T10

mo_invoice_ngn_bn
    Market Operator invoice amount (NGN bn).
    Source: T10

nbet_remit_ngn_bn
    Amount paid to NBET (NGN bn).
    Source: T10

mo_remit_ngn_bn
    Amount paid to the Market Operator (NGN bn).
    Source: T10

remit_perf_pct
    Remittance performance, calculated as the amount
    paid compared with the amount invoiced.

    Previous and current quarter percentages are
    available in T10.


CUSTOMERS AND METERING

These figures help show the customer base of each DisCo
and how many customers have been metered.

active_customers
    Total number of active customers at the end of
    the quarter.
    Source: T15

metered_customers
    Number of active customers with meters.
    Source: T15

metering_rate_pct
    Percentage of active customers who have meters.
    Source: T15

metered_in_qtr
    Number of meters installed during the quarter.

    Where NERC later restated the figure, I used the
    updated value.
    Source: T16

meter_deploy_change_pct
    Percentage change in meter installations compared
    with the previous quarter.
    Source: T16


ADDITIONAL COLUMNS CALCULATED IN SQL

Apart from the figures reported by NERC, I created
some extra columns to help measure the gaps between
energy received, energy billed and cash collected.

These calculations are based on the available figures.

billing_loss_ngn_bn
    Calculated as:

    Received value - Billed value

    This represents the value of energy delivered but
    not billed to customers.

    It may include both technical and commercial
    losses, but the available NERC data does not
    separate the two.

collection_loss_ngn_bn
    Calculated as:

    Billed value - Amount collected

    This shows the value of bills that were not
    recovered through customer payments.

total_leak_ngn_bn
    Calculated as:

    Received value - Amount collected

    This gives an overall view of the gap between
    the value of energy delivered and the cash
    eventually collected.

cash_per_100_ngn
    Calculated as:

    (Amount collected * 100) / Received value

    This shows how much cash a DisCo collects for
    every NGN 100 worth of energy received.

atcc_calc_pct
    My own calculation of ATC&C loss, using:

    (1 - BE * CE) * 100

    I compared this result with the reported ATC&C
    figures as part of the validation in Section 7.

unmetered_customers
    Calculated as:

    Active customers - Metered customers

    This gives an estimate of the number of active
    customers without meters.

metering_band
    A category I created to make metering performance
    easier to group and compare.

    Red: Below 50%
    Amber: 50% to below 70%
    Green: 70% and above


----------------------------------------------------
3.5 DATA QUALITY ISSUES I ENCOUNTERED
----------------------------------------------------

While working through the two NERC reports, I found
some inconsistencies that needed attention before
combining the data.

I documented them here so that the cleaning decisions
and assumptions would be clear.

1. Different spellings of Port Harcourt

   The reports used three different versions:
   - PH
   - P/Harcourt
   - Port Harcourt

   I mapped all three to one standard DisCo name.

2. Different labels for the national total

   The national row appeared as both 'All DisCos'
   and 'Total'.

   I standardised both labels to 'All DisCos'.

3. Numbers containing thousand separators

   Some figures contained commas, for example:
   1,189.68

   I handled these during cleaning so SQL could
   recognise them as numeric values.

4. Double minus sign in the Ikeja T8 figure

   One of the values appeared as:

   --7.19

   I treated this as a typing issue and corrected it
   to -7.19.

5. Asterisks attached to restated meter figures

   Some meter deployment figures had asterisks:

   - Ibadan: *91,992
   - Kano: *26,554

   These were restated figures, so I removed the
   asterisks and treated the values as numbers.

6. T15 is a snapshot, not a quarterly flow

   T15 reports the number of active and metered
   customers at the end of the quarter.

   This is different from tables such as T3-T7,
   which contain figures relating to quarterly activity.

   I kept this difference in mind when comparing
   the figures.

7. The national row in Q1 T8 was split across
   three lines

   The 'All DisCos' row in the Q1 report was not
   extracted as one complete record.

   It also did not contain the variance figures.

   I reconstructed the row and calculated the missing
   variances in SQL.

8. Different column orders in T16

   The Q1 and Q2 reports did not use the same column
   arrangement for previous and current quarter
   meter installations.

   I corrected this during the data preparation stage
   to avoid assigning figures to the wrong quarter.

9. Meter installations were restated in the Q2 report

   Some figures originally reported for 2026/Q1 were
   updated in the Q2 report.

   The changes were:

   National:
       357,495 -> 426,985

   Ibadan:
       48,619 -> 91,992

   Kano:
       437 -> 26,554

   Since the Q2 report contained the updated figures,
   I used those values in the master table.

10. Difference in 2025/Q4 energy received

    When I added the energy received values for all
    11 DisCos for 2025/Q4, the result was NGN 970.21 bn.

    However, NERC reported NGN 969.19 bn in its
    national 'All DisCos' row.

    I checked the individual DisCo figures against
    their reported Billing Efficiency values, and
    they were consistent.

    I therefore kept NERC's printed national figure
    instead of forcing it to equal the sum of the
    individual DisCos.

    The difference is approximately 0.1%, and I
    treated it as a difference in the reported source
    figures rather than an extraction error.


----------------------------------------------------
3.6 ASSUMPTIONS AND LIMITATIONS
----------------------------------------------------

There are a few things I kept in mind while working
with this dataset. They are important when interpreting
the results.

1. National figures and individual DisCo figures

   For national-level analysis, I used the figures
   printed in NERC's 'All DisCos' row.

   For comparisons between individual DisCos, I used
   their respective company-level figures.

   I did not replace NERC's national figures with
   calculated sums of the individual DisCos.

2. Missing customer information for 2025/Q4

   There is no customer snapshot available for
   2025/Q4 in the reports used for this project.

   Because of this, customer and metering analysis
   starts from 2026/Q1.

3. Annualised leak figures are estimates

   I calculated annualised leak by taking the total
   leak across the available quarters, multiplying
   it by 4, and dividing by the number of quarters.

   This is only an estimate based on the quarters
   currently available.

   It should not be treated as an actual full-year
   result until all four quarters have been included.

4. Correlation does not mean causation

   Some of the comparisons in this project use
   correlations across the 11 DisCos.

   These can help identify patterns and show when
   two variables move together.

   However, they do not prove that one variable
   causes a change in the other.

   I have kept this in mind when interpreting
   the results and drawing conclusions.
*/

-- ====================================================
-- SECTION 4 : RAW DATA CHECKS
-- ====================================================

-- 4.1 Duplicates: each DisCo may appear once per report and table
SELECT report_label, table_no, disco_raw, COUNT(*) AS n
FROM Challenge_day06.NERC_Raw
GROUP BY report_label, table_no, disco_raw
HAVING COUNT(*) > 1;
GO

-- 4.2 Name variants (shows the naming mess)
SELECT disco_raw, COUNT(*) AS appearances
FROM Challenge_day06.NERC_Raw
GROUP BY disco_raw
ORDER BY disco_raw;
GO

-- 4.3 Dirty characters in the numeric cells
SELECT
    SUM(CASE WHEN v.x LIKE '%,%'  THEN 1 ELSE 0 END) AS cells_with_thousand_commas,
    SUM(CASE WHEN v.x LIKE '%--%' THEN 1 ELSE 0 END) AS cells_with_double_minus,
    SUM(CASE WHEN v.x LIKE '%*%'  THEN 1 ELSE 0 END) AS cells_with_asterisk
FROM Challenge_day06.NERC_Raw AS r
CROSS APPLY (VALUES (r.c1), (r.c2), (r.c3), (r.c4), (r.c5),
                    (r.c6), (r.c7), (r.c8), (r.c9)) AS v(x);
GO


-- ====================================================
-- SECTION 5 : CLEANING TOOLKIT
-- ====================================================

-- 5.1 Number-cleaning function:
--     removes line breaks, commas and *, turns '--' into '-',
--     and returns NULL if the value is still not a number.
CREATE FUNCTION Challenge_day06.fn_ToNum (@s VARCHAR(30))
RETURNS DECIMAL(18, 2)
AS
BEGIN
    DECLARE @t VARCHAR(30) = LTRIM(RTRIM(REPLACE(REPLACE(@s, CHAR(13), ''), CHAR(10), '')));

    RETURN TRY_CAST(
               REPLACE(REPLACE(REPLACE(NULLIF(@t, ''), ',', ''), '*', ''), '--', '-')
               AS DECIMAL(18, 2));
END;
GO

SELECT Challenge_day06.fn_ToNum('--7.19')   AS should_be_minus_7_19,
       Challenge_day06.fn_ToNum('*91,992')  AS should_be_91992;
GO

-- 5.2 Any populated cell the function cannot convert?
SELECT r.report_label, r.table_no, r.disco_raw, v.x AS bad_value
FROM Challenge_day06.NERC_Raw AS r
CROSS APPLY (VALUES (r.c1), (r.c2), (r.c3), (r.c4), (r.c5),
                    (r.c6), (r.c7), (r.c8), (r.c9)) AS v(x)
WHERE NULLIF(LTRIM(RTRIM(v.x)), '') IS NOT NULL
  AND Challenge_day06.fn_ToNum(v.x) IS NULL;
GO

-- 5.3 DisCo dimension
CREATE TABLE Challenge_day06.dim_DisCo (
    disco_name         VARCHAR(20) PRIMARY KEY,
    disco_code         VARCHAR(8),
    hq_city            VARCHAR(20),
    geopolitical_zone  VARCHAR(20)
);

INSERT INTO Challenge_day06.dim_DisCo VALUES
    ('Abuja',         'AEDC',   'Abuja',         'North Central'),
    ('Benin',         'BEDC',   'Benin City',    'South South'),
    ('Eko',           'EKEDC',  'Lagos',         'South West'),
    ('Enugu',         'EEDC',   'Enugu',         'South East'),
    ('Ibadan',        'IBEDC',  'Ibadan',        'South West'),
    ('Ikeja',         'IKEDC',  'Lagos',         'South West'),
    ('Jos',           'JEDC',   'Jos',           'North Central'),
    ('Kaduna',        'KAEDCO', 'Kaduna',        'North West'),
    ('Kano',          'KEDCO',  'Kano',          'North West'),
    ('Port Harcourt', 'PHEDC',  'Port Harcourt', 'South South'),
    ('Yola',          'YEDC',   'Yola',          'North East');
GO

-- 5.4 Name standardiser: every spelling in the PDF -> one standard name
CREATE TABLE Challenge_day06.NameMap (
    raw_name    VARCHAR(30) PRIMARY KEY,
    disco_name  VARCHAR(20),
    is_total    BIT
);

INSERT INTO Challenge_day06.NameMap VALUES
    ('Abuja',         'Abuja',         0),
    ('Benin',         'Benin',         0),
    ('Eko',           'Eko',           0),
    ('Enugu',         'Enugu',         0),
    ('Ibadan',        'Ibadan',        0),
    ('Ikeja',         'Ikeja',         0),
    ('Jos',           'Jos',           0),
    ('Kaduna',        'Kaduna',        0),
    ('Kano',          'Kano',          0),
    ('Yola',          'Yola',          0),
    ('Port Harcourt', 'Port Harcourt', 0),
    ('PH',            'Port Harcourt', 0),
    ('P/Harcourt',    'Port Harcourt', 0),
    ('All DisCos',    'All DisCos',    1),
    ('Total',         'All DisCos',    1);
GO

-- 5.5 Typed, standardised copy of the raw data
CREATE TABLE Challenge_day06.NERC_Clean (
    report_label  VARCHAR(10),
    table_no      INT,
    pdf_page      INT,
    disco_name    VARCHAR(20),
    is_total      BIT,
    n1 DECIMAL(18, 2), n2 DECIMAL(18, 2), n3 DECIMAL(18, 2),
    n4 DECIMAL(18, 2), n5 DECIMAL(18, 2), n6 DECIMAL(18, 2),
    n7 DECIMAL(18, 2), n8 DECIMAL(18, 2), n9 DECIMAL(18, 2)
);
GO

INSERT INTO Challenge_day06.NERC_Clean
SELECT
    r.report_label,
    CAST(r.table_no AS INT),
    CAST(r.pdf_page AS INT),
    m.disco_name,
    m.is_total,
    Challenge_day06.fn_ToNum(r.c1), Challenge_day06.fn_ToNum(r.c2), Challenge_day06.fn_ToNum(r.c3),
    Challenge_day06.fn_ToNum(r.c4), Challenge_day06.fn_ToNum(r.c5), Challenge_day06.fn_ToNum(r.c6),
    Challenge_day06.fn_ToNum(r.c7), Challenge_day06.fn_ToNum(r.c8), Challenge_day06.fn_ToNum(r.c9)
FROM Challenge_day06.NERC_Raw AS r
JOIN Challenge_day06.NameMap  AS m ON m.raw_name = r.disco_raw;
GO

-- 5.6 Nothing lost, nothing unmatched
SELECT
    (SELECT COUNT(*) FROM Challenge_day06.NERC_Clean) AS clean_rows,
    (SELECT COUNT(*)
     FROM Challenge_day06.NERC_Raw AS r
     LEFT JOIN Challenge_day06.NameMap AS m ON m.raw_name = r.disco_raw
     WHERE m.raw_name IS NULL)                         AS unmatched_names;
GO

-- 5.7 Every standardised DisCo name must exist in the dimension (catches typos)
SELECT DISTINCT disco_name
FROM Challenge_day06.NERC_Clean
WHERE is_total = 0
  AND disco_name NOT IN (SELECT disco_name FROM Challenge_day06.dim_DisCo);
GO

-- ====================================================
-- SECTION 6 : BUILD THE MASTER TABLE
-- Step 1  ReportMap       which quarters each report covers
-- Step 2  DisCo_Versions  every quarter as each report states it
-- Step 3  DisCo_Quarterly one row per DisCo per quarter
-- Step 4  derived columns
-- ====================================================

-- 6.1 What each report covers
CREATE TABLE Challenge_day06.ReportMap (
    report_label       VARCHAR(10) PRIMARY KEY,
    report_order       INT,
    prior_quarter      VARCHAR(8),
    current_quarter    VARCHAR(8),
    t16_current_first  BIT         
);

INSERT INTO Challenge_day06.ReportMap VALUES
    ('2026Q1', 1, '2025/Q4', '2026/Q1', 1),
    ('2026Q2', 2, '2026/Q1', '2026/Q2', 0);
GO

-- 6.2 Unpack each report into a "prior" row and a "current" row per DisCo.
SELECT
    t3.report_label,
    rm.report_order,
    q.period_role,
    t3.disco_name,
    t3.is_total,
    IIF(q.is_prior = 1, rm.prior_quarter, rm.current_quarter)  AS quarter_label,
    -- Energy (T3, T4)
    IIF(q.is_prior = 1, t3.n1, t3.n4)                          AS offtake_mwh_h,
    IIF(q.is_prior = 1, t3.n2, t3.n5)                          AS available_pcc_mwh_h,
    IIF(q.is_prior = 1, t3.n3, t3.n6)                          AS offtake_perf_pct,
    IIF(q.is_prior = 1, t4.n1, t4.n4)                          AS offtake_gwh,
    IIF(q.is_prior = 1, t4.n2, t4.n5)                          AS billed_gwh,
    IIF(q.is_prior = 1, t4.n3, t4.n6)                          AS eae_pct,
    -- Money (T5, T6, T7)
    IIF(q.is_prior = 1, t5.n1, t5.n4)                          AS received_ngn_bn,
    IIF(q.is_prior = 1, t5.n2, t5.n5)                          AS billed_ngn_bn,
    IIF(q.is_prior = 1, t5.n3, t5.n6)                          AS billing_eff_pct,
    IIF(q.is_prior = 1, t6.n3, t6.n6)                          AS be_eae_variance_pp,
    IIF(q.is_prior = 1, t7.n2, t7.n5)                          AS collection_ngn_bn,
    IIF(q.is_prior = 1, t7.n3, t7.n6)                          AS collection_eff_pct,
    -- Loss target (T8); blank variances are recomputed as target minus actual
    t8.n1                                                      AS atcc_target_pct,
    IIF(q.is_prior = 1, t8.n2, t8.n3)                          AS atcc_loss_pct,
    COALESCE(IIF(q.is_prior = 1, t8.n4, t8.n5),
             t8.n1 - IIF(q.is_prior = 1, t8.n2, t8.n3))        AS atcc_variance_pp,
    IIF(q.is_prior = 1, NULL, t8.n6)                           AS atcc_rev_loss_pct,
    -- Upstream (T9, T10): current quarter only, except remittance %
    IIF(q.is_prior = 1, NULL, t9.n1)                           AS genco_invoice_ngn_bn,
    IIF(q.is_prior = 1, NULL, t9.n2)                           AS dro_invoice_ngn_bn,
    IIF(q.is_prior = 1, NULL, t10.n1)                          AS nbet_invoice_ngn_bn,
    IIF(q.is_prior = 1, NULL, t10.n2)                          AS mo_invoice_ngn_bn,
    IIF(q.is_prior = 1, NULL, t10.n4)                          AS nbet_remit_ngn_bn,
    IIF(q.is_prior = 1, NULL, t10.n5)                          AS mo_remit_ngn_bn,
    IIF(q.is_prior = 1, t10.n7, t10.n8)                        AS remit_perf_pct,
    -- Customers and meters (T15 snapshot, T16 flow)
    CAST(IIF(q.is_prior = 1, NULL, t15.n1) AS BIGINT)          AS active_customers,
    CAST(IIF(q.is_prior = 1, NULL, t15.n2) AS BIGINT)          AS metered_customers,
    IIF(q.is_prior = 1, NULL, t15.n3)                          AS metering_rate_pct,
    CAST(CASE WHEN q.is_prior = rm.t16_current_first
              THEN t16.n2 ELSE t16.n1 END AS BIGINT)           AS metered_in_qtr,
    IIF(q.is_prior = 1, NULL, t16.n3)                          AS meter_deploy_change_pct
INTO Challenge_day06.DisCo_Versions
FROM Challenge_day06.NERC_Clean AS t3
JOIN Challenge_day06.ReportMap  AS rm  ON rm.report_label = t3.report_label
JOIN Challenge_day06.NERC_Clean AS t4  ON t4.table_no  = 4  AND t4.report_label  = t3.report_label AND t4.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t5  ON t5.table_no  = 5  AND t5.report_label  = t3.report_label AND t5.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t6  ON t6.table_no  = 6  AND t6.report_label  = t3.report_label AND t6.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t7  ON t7.table_no  = 7  AND t7.report_label  = t3.report_label AND t7.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t8  ON t8.table_no  = 8  AND t8.report_label  = t3.report_label AND t8.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t9  ON t9.table_no  = 9  AND t9.report_label  = t3.report_label AND t9.disco_name  = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t10 ON t10.table_no = 10 AND t10.report_label = t3.report_label AND t10.disco_name = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t15 ON t15.table_no = 15 AND t15.report_label = t3.report_label AND t15.disco_name = t3.disco_name
JOIN Challenge_day06.NERC_Clean AS t16 ON t16.table_no = 16 AND t16.report_label = t3.report_label AND t16.disco_name = t3.disco_name
CROSS JOIN (VALUES ('prior', 1), ('current', 0)) AS q(period_role, is_prior)
WHERE t3.table_no = 3;
GO

SELECT report_label, period_role, COUNT(*) AS rows_built
FROM Challenge_day06.DisCo_Versions
GROUP BY report_label, period_role
ORDER BY report_label, period_role;
-- Expected: 4 groups of 12 rows (48 total)
GO

-- 6.3 One row per DisCo per quarter.
--     p = the later report that restated the quarter ("prior" column of the next report)
--     c = the report where the quarter is the current one
--     COALESCE(p, c): take the restated value if it exists, otherwise the original.
SELECT
    COALESCE(p.disco_name, c.disco_name)                            AS disco_name,
    COALESCE(p.is_total, c.is_total)                                AS is_total,
    COALESCE(p.quarter_label, c.quarter_label)                      AS quarter_label,
    COALESCE(p.offtake_mwh_h, c.offtake_mwh_h)                      AS offtake_mwh_h,
    COALESCE(p.available_pcc_mwh_h, c.available_pcc_mwh_h)          AS available_pcc_mwh_h,
    COALESCE(p.offtake_perf_pct, c.offtake_perf_pct)                AS offtake_perf_pct,
    COALESCE(p.offtake_gwh, c.offtake_gwh)                          AS offtake_gwh,
    COALESCE(p.billed_gwh, c.billed_gwh)                            AS billed_gwh,
    COALESCE(p.eae_pct, c.eae_pct)                                  AS eae_pct,
    COALESCE(p.received_ngn_bn, c.received_ngn_bn)                  AS received_ngn_bn,
    COALESCE(p.billed_ngn_bn, c.billed_ngn_bn)                      AS billed_ngn_bn,
    COALESCE(p.billing_eff_pct, c.billing_eff_pct)                  AS billing_eff_pct,
    COALESCE(p.be_eae_variance_pp, c.be_eae_variance_pp)            AS be_eae_variance_pp,
    COALESCE(p.collection_ngn_bn, c.collection_ngn_bn)              AS collection_ngn_bn,
    COALESCE(p.collection_eff_pct, c.collection_eff_pct)            AS collection_eff_pct,
    COALESCE(p.atcc_target_pct, c.atcc_target_pct)                  AS atcc_target_pct,
    COALESCE(p.atcc_loss_pct, c.atcc_loss_pct)                      AS atcc_loss_pct,
    COALESCE(p.atcc_variance_pp, c.atcc_variance_pp)                AS atcc_variance_pp,
    COALESCE(p.atcc_rev_loss_pct, c.atcc_rev_loss_pct)              AS atcc_rev_loss_pct,
    COALESCE(p.genco_invoice_ngn_bn, c.genco_invoice_ngn_bn)        AS genco_invoice_ngn_bn,
    COALESCE(p.dro_invoice_ngn_bn, c.dro_invoice_ngn_bn)            AS dro_invoice_ngn_bn,
    COALESCE(p.nbet_invoice_ngn_bn, c.nbet_invoice_ngn_bn)          AS nbet_invoice_ngn_bn,
    COALESCE(p.mo_invoice_ngn_bn, c.mo_invoice_ngn_bn)              AS mo_invoice_ngn_bn,
    COALESCE(p.nbet_remit_ngn_bn, c.nbet_remit_ngn_bn)              AS nbet_remit_ngn_bn,
    COALESCE(p.mo_remit_ngn_bn, c.mo_remit_ngn_bn)                  AS mo_remit_ngn_bn,
    COALESCE(p.remit_perf_pct, c.remit_perf_pct)                    AS remit_perf_pct,
    COALESCE(p.active_customers, c.active_customers)                AS active_customers,
    COALESCE(p.metered_customers, c.metered_customers)              AS metered_customers,
    COALESCE(p.metering_rate_pct, c.metering_rate_pct)              AS metering_rate_pct,
    COALESCE(p.metered_in_qtr, c.metered_in_qtr)                    AS metered_in_qtr,
    COALESCE(p.meter_deploy_change_pct, c.meter_deploy_change_pct)  AS meter_deploy_change_pct
INTO Challenge_day06.DisCo_Quarterly
FROM (
    SELECT *
    FROM Challenge_day06.DisCo_Versions
    WHERE period_role = 'current'
) AS c
FULL JOIN (
    SELECT *
    FROM (
        SELECT *,
               ROW_NUMBER() OVER (PARTITION BY disco_name, quarter_label
                                  ORDER BY report_order DESC) AS rn
        FROM Challenge_day06.DisCo_Versions
        WHERE period_role = 'prior'
    ) AS x
    WHERE rn = 1
) AS p
    ON  p.disco_name    = c.disco_name
    AND p.quarter_label = c.quarter_label;
GO

-- The primary key guarantees one row per DisCo per quarter.
ALTER TABLE Challenge_day06.DisCo_Quarterly ALTER COLUMN disco_name    VARCHAR(20) NOT NULL;
GO
ALTER TABLE Challenge_day06.DisCo_Quarterly ALTER COLUMN quarter_label VARCHAR(8)  NOT NULL;
GO
ALTER TABLE Challenge_day06.DisCo_Quarterly ADD PRIMARY KEY (disco_name, quarter_label);
GO

SELECT
    quarter_label,
    COUNT(*)                                                 AS rows_built,
    MAX(CASE WHEN is_total = 1 THEN metered_in_qtr   END)    AS national_metered_in_qtr,
    MAX(CASE WHEN is_total = 1 THEN active_customers END)    AS national_active_customers,
    MAX(CASE WHEN is_total = 1 THEN atcc_loss_pct    END)    AS national_atcc
FROM Challenge_day06.DisCo_Quarterly
GROUP BY quarter_label
ORDER BY quarter_label;
GO

-- 6.3b Which figures did the later reports restate? (original vs restated)
SELECT
    c.disco_name, c.quarter_label, v.field,
    v.first_reported, v.latest_report,
    v.latest_report - v.first_reported AS difference
FROM Challenge_day06.DisCo_Versions AS c
JOIN Challenge_day06.DisCo_Versions AS p
    ON  p.period_role = 'prior'
    AND c.period_role = 'current'
    AND p.disco_name    = c.disco_name
    AND p.quarter_label = c.quarter_label
CROSS APPLY (VALUES
    ('offtake_gwh',       CAST(c.offtake_gwh       AS DECIMAL(18, 2)), CAST(p.offtake_gwh       AS DECIMAL(18, 2))),
    ('billed_gwh',        CAST(c.billed_gwh        AS DECIMAL(18, 2)), CAST(p.billed_gwh        AS DECIMAL(18, 2))),
    ('received_ngn_bn',   CAST(c.received_ngn_bn   AS DECIMAL(18, 2)), CAST(p.received_ngn_bn   AS DECIMAL(18, 2))),
    ('billed_ngn_bn',     CAST(c.billed_ngn_bn     AS DECIMAL(18, 2)), CAST(p.billed_ngn_bn     AS DECIMAL(18, 2))),
    ('collection_ngn_bn', CAST(c.collection_ngn_bn AS DECIMAL(18, 2)), CAST(p.collection_ngn_bn AS DECIMAL(18, 2))),
    ('atcc_loss_pct',     CAST(c.atcc_loss_pct     AS DECIMAL(18, 2)), CAST(p.atcc_loss_pct     AS DECIMAL(18, 2))),
    ('remit_perf_pct',    CAST(c.remit_perf_pct    AS DECIMAL(18, 2)), CAST(p.remit_perf_pct    AS DECIMAL(18, 2))),
    ('metered_in_qtr',    CAST(c.metered_in_qtr    AS DECIMAL(18, 2)), CAST(p.metered_in_qtr    AS DECIMAL(18, 2)))
) AS v(field, first_reported, latest_report)
WHERE v.first_reported IS NOT NULL
  AND v.latest_report  IS NOT NULL
  AND ABS(v.latest_report - v.first_reported) > 0.01
ORDER BY v.field, c.disco_name;
GO

-- 6.4 Derived columns
ALTER TABLE Challenge_day06.DisCo_Quarterly ADD
    billing_loss_ngn_bn     DECIMAL(10, 2),
    collection_loss_ngn_bn  DECIMAL(10, 2),
    total_leak_ngn_bn       DECIMAL(10, 2),
    cash_per_100_ngn        DECIMAL(6, 2),
    atcc_calc_pct           DECIMAL(6, 2),
    unmetered_customers     BIGINT,
    metering_band           VARCHAR(10);
GO

UPDATE Challenge_day06.DisCo_Quarterly
SET billing_loss_ngn_bn    = received_ngn_bn - billed_ngn_bn,
    collection_loss_ngn_bn = billed_ngn_bn   - collection_ngn_bn,
    total_leak_ngn_bn      = received_ngn_bn - collection_ngn_bn,
    cash_per_100_ngn       = ROUND(collection_ngn_bn * 100.0 / received_ngn_bn, 2),
    atcc_calc_pct          = ROUND((1 - (billing_eff_pct / 100.0) * (collection_eff_pct / 100.0)) * 100, 2),
    unmetered_customers    = active_customers - metered_customers,
    metering_band          = CASE WHEN metering_rate_pct IS NULL THEN NULL
                                  WHEN metering_rate_pct < 50    THEN 'Red'
                                  WHEN metering_rate_pct < 70    THEN 'Amber'
                                  ELSE 'Green' END;
GO

SELECT quarter_label, billing_loss_ngn_bn, collection_loss_ngn_bn,
       total_leak_ngn_bn, cash_per_100_ngn, atcc_calc_pct
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 1
ORDER BY quarter_label;
GO

-- ====================================================
-- SECTION 7 : VALIDATION
-- ====================================================

-- 7.1 Do the 11 DisCos add up to NERC's printed "All DisCos" row?
WITH parts AS (
    SELECT
        q.quarter_label,
        v.metric,
        SUM(CASE WHEN q.is_total = 0 THEN v.val END) AS sum_of_11,
        MAX(CASE WHEN q.is_total = 1 THEN v.val END) AS reported_total
    FROM Challenge_day06.DisCo_Quarterly AS q
    CROSS APPLY (VALUES
        ('Energy offtake (GWh)',       CAST(q.offtake_gwh          AS DECIMAL(18, 2))),
        ('Energy billed (GWh)',        CAST(q.billed_gwh           AS DECIMAL(18, 2))),
        ('Energy received (NGN bn)',   CAST(q.received_ngn_bn      AS DECIMAL(18, 2))),
        ('Energy billed (NGN bn)',     CAST(q.billed_ngn_bn        AS DECIMAL(18, 2))),
        ('Revenue collected (NGN bn)', CAST(q.collection_ngn_bn    AS DECIMAL(18, 2))),
        ('GenCo invoice (NGN bn)',     CAST(q.genco_invoice_ngn_bn AS DECIMAL(18, 2))),
        ('DRO invoice (NGN bn)',       CAST(q.dro_invoice_ngn_bn   AS DECIMAL(18, 2))),
        ('Active customers',           CAST(q.active_customers     AS DECIMAL(18, 2))),
        ('Metered customers',          CAST(q.metered_customers    AS DECIMAL(18, 2))),
        ('Customers metered in qtr',   CAST(q.metered_in_qtr       AS DECIMAL(18, 2)))
    ) AS v(metric, val)
    WHERE v.val IS NOT NULL
    GROUP BY q.quarter_label, v.metric
)
SELECT
    quarter_label,
    metric,
    sum_of_11,
    reported_total,
    ROUND(sum_of_11 - reported_total, 2) AS diff,
    CASE WHEN ABS(sum_of_11 - reported_total) <= 0.001  * reported_total THEN 'OK'
         WHEN ABS(sum_of_11 - reported_total) <= 0.0015 * reported_total THEN 'SOURCE DIFF'
         ELSE 'CHECK' END AS status
FROM parts
ORDER BY quarter_label, metric;
GO

-- 7.2 Does our ATC&C formula reproduce NERC's reported ATC&C?
SELECT
    disco_name,
    quarter_label,
    atcc_loss_pct                                  AS reported,
    atcc_calc_pct                                  AS recomputed,
    ROUND(ABS(atcc_loss_pct - atcc_calc_pct), 2)   AS gap,
    CASE WHEN ABS(atcc_loss_pct - atcc_calc_pct) <= 0.05 THEN 'OK' ELSE 'CHECK' END AS status
FROM Challenge_day06.DisCo_Quarterly
ORDER BY gap DESC;
GO

-- 7.3 No NULLs where data is expected
SELECT
    quarter_label,
    SUM(CASE WHEN received_ngn_bn   IS NULL THEN 1 ELSE 0 END) AS null_received,
    SUM(CASE WHEN collection_ngn_bn IS NULL THEN 1 ELSE 0 END) AS null_collection,
    SUM(CASE WHEN atcc_loss_pct     IS NULL THEN 1 ELSE 0 END) AS null_atcc,
    SUM(CASE WHEN active_customers  IS NULL THEN 1 ELSE 0 END) AS null_customers
FROM Challenge_day06.DisCo_Quarterly
GROUP BY quarter_label
ORDER BY quarter_label;
GO


-- ====================================================
-- SECTION 8 : ANALYSIS
-- ====================================================

-- 8.1 National trend, three quarters
SELECT
    quarter_label, billing_eff_pct, collection_eff_pct, atcc_loss_pct,
    cash_per_100_ngn, received_ngn_bn, collection_ngn_bn, total_leak_ngn_bn, remit_perf_pct
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 1
ORDER BY quarter_label;
GO

-- 8.2 The leak and its annualised value, split into billing loss and collection loss
SELECT
    COUNT(*)                                          AS quarters_covered,
    SUM(billing_loss_ngn_bn)                          AS billing_loss_ngn_bn,
    SUM(collection_loss_ngn_bn)                       AS collection_loss_ngn_bn,
    SUM(total_leak_ngn_bn)                            AS leak_ngn_bn,
    ROUND(SUM(total_leak_ngn_bn) * 4.0 / COUNT(*), 2) AS annualised_leak_ngn_bn
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 1;
GO

-- 8.3 Which DisCos got better or worse? (ATC&C loss, 2025/Q4 -> 2026/Q2)
SELECT
    disco_name,
    MAX(CASE WHEN quarter_label = '2025/Q4' THEN atcc_loss_pct END) AS atcc_2025_q4,
    MAX(CASE WHEN quarter_label = '2026/Q1' THEN atcc_loss_pct END) AS atcc_2026_q1,
    MAX(CASE WHEN quarter_label = '2026/Q2' THEN atcc_loss_pct END) AS atcc_2026_q2,
    MAX(CASE WHEN quarter_label = '2026/Q2' THEN atcc_loss_pct END)
  - MAX(CASE WHEN quarter_label = '2025/Q4' THEN atcc_loss_pct END) AS change_q4_to_q2_pp,
    RANK() OVER (ORDER BY MAX(CASE WHEN quarter_label = '2026/Q2' THEN atcc_loss_pct END)) AS rank_q2
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 0
GROUP BY disco_name
ORDER BY change_q4_to_q2_pp;
GO

-- 8.4 Where does the money leak, in naira?
SELECT
    disco_name,
    ROUND(SUM(total_leak_ngn_bn), 2) AS leak_ngn_bn,
    CAST(SUM(total_leak_ngn_bn) * 100.0 / SUM(SUM(total_leak_ngn_bn)) OVER () AS DECIMAL(5, 1)) AS pct_of_total_leak
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 0
GROUP BY disco_name
ORDER BY leak_ngn_bn DESC;
GO

-- 8.5 Does metering go with better collection? (2026/Q2)
SELECT
    metering_band,
    COUNT(*)                          AS discos,
    ROUND(AVG(collection_eff_pct), 1) AS avg_collection_eff,
    ROUND(AVG(atcc_loss_pct), 1)      AS avg_atcc_loss
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 0 AND quarter_label = '2026/Q2'
GROUP BY metering_band
ORDER BY avg_atcc_loss;
GO

-- Pearson correlation, written out by hand (SQL Server has no CORR function)
SELECT
    COUNT(*) AS n,
    ROUND((COUNT(*) * SUM(x * y) - SUM(x) * SUM(y)) /
          SQRT((COUNT(*) * SUM(x * x) - SQUARE(SUM(x))) *
               (COUNT(*) * SUM(y * y) - SQUARE(SUM(y)))), 3) AS r_metering_vs_collection,
    ROUND((COUNT(*) * SUM(x * z) - SUM(x) * SUM(z)) /
          SQRT((COUNT(*) * SUM(x * x) - SQUARE(SUM(x))) *
               (COUNT(*) * SUM(z * z) - SQUARE(SUM(z)))), 3) AS r_metering_vs_atcc
FROM (
    SELECT CAST(metering_rate_pct  AS FLOAT) AS x,
           CAST(collection_eff_pct AS FLOAT) AS y,
           CAST(atcc_loss_pct      AS FLOAT) AS z
    FROM Challenge_day06.DisCo_Quarterly
    WHERE is_total = 0 AND quarter_label = '2026/Q2'
) AS d;
-- Expected: 11 | 0.816 | -0.911   (moves together; this does not prove cause)
GO

-- 8.6 Can they pay their upstream bills? (2026/Q2)
SELECT
    disco_name,
    collection_ngn_bn,
    nbet_invoice_ngn_bn + mo_invoice_ngn_bn AS upstream_invoice_ngn_bn,
    nbet_remit_ngn_bn   + mo_remit_ngn_bn   AS upstream_paid_ngn_bn,
    ROUND((nbet_invoice_ngn_bn + mo_invoice_ngn_bn)
        - (nbet_remit_ngn_bn   + mo_remit_ngn_bn), 2) AS unpaid_ngn_bn,
    CAST(collection_ngn_bn / (nbet_invoice_ngn_bn + mo_invoice_ngn_bn) AS DECIMAL(5, 2)) AS cash_cover_x,
    ROUND(genco_invoice_ngn_bn - dro_invoice_ngn_bn, 2) AS fgn_subsidy_ngn_bn,
    CAST((genco_invoice_ngn_bn - dro_invoice_ngn_bn) * 100.0 / genco_invoice_ngn_bn AS DECIMAL(5, 1)) AS subsidy_pct_of_invoice
FROM Challenge_day06.DisCo_Quarterly
WHERE is_total = 0 AND quarter_label = '2026/Q2'
ORDER BY cash_cover_x;
GO

-- 8.7 The metering gap (2026/Q2 snapshot vs 2026/Q1 snapshot)
SELECT
    cur.disco_name,
    cur.active_customers,
    cur.metered_customers,
    cur.unmetered_customers,
    cur.metering_rate_pct,
    ROUND(cur.metering_rate_pct - prev.metering_rate_pct, 2) AS change_pp_vs_q1,
    cur.metering_band,
    CAST(cur.unmetered_customers * 100.0 / SUM(cur.unmetered_customers) OVER () AS DECIMAL(5, 1)) AS pct_of_national_gap,
    ROUND(CAST(cur.unmetered_customers AS FLOAT) / NULLIF(cur.metered_in_qtr, 0), 1) AS quarters_to_close_at_q2_pace
FROM Challenge_day06.DisCo_Quarterly AS cur
JOIN Challenge_day06.DisCo_Quarterly AS prev
    ON  prev.disco_name    = cur.disco_name
    AND prev.quarter_label = '2026/Q1'
WHERE cur.is_total = 0 AND cur.quarter_label = '2026/Q2'
ORDER BY cur.unmetered_customers DESC;
GO


-- ====================================================
-- SECTION 9 : POWER BI VIEWS
-- ====================================================

-- 9.1 Full model: all quarters, with HQ and zone attached
CREATE OR ALTER VIEW Challenge_day06.vw_DisCoDashboard AS
SELECT
    q.*,
    DENSE_RANK() OVER (ORDER BY q.quarter_label) AS quarter_order,   -- sorts quarters in Power BI
    d.disco_code,
    d.hq_city,
    d.geopolitical_zone
FROM Challenge_day06.DisCo_Quarterly AS q
LEFT JOIN Challenge_day06.dim_DisCo  AS d ON d.disco_name = q.disco_name;
GO

-- 9.2 Scorecard: five ranks averaged, then split into thirds (2026/Q2)
CREATE OR ALTER VIEW Challenge_day06.vw_DisCoScorecard AS
WITH r AS (
    SELECT
        disco_name, collection_eff_pct, billing_eff_pct, atcc_loss_pct,
        metering_rate_pct, remit_perf_pct, cash_per_100_ngn,
        RANK() OVER (ORDER BY collection_eff_pct DESC) AS rk_collection,
        RANK() OVER (ORDER BY billing_eff_pct    DESC) AS rk_billing,
        RANK() OVER (ORDER BY atcc_loss_pct      ASC)  AS rk_atcc,
        RANK() OVER (ORDER BY metering_rate_pct  DESC) AS rk_metering,
        RANK() OVER (ORDER BY remit_perf_pct     DESC) AS rk_remit
    FROM Challenge_day06.DisCo_Quarterly
    WHERE is_total = 0 AND quarter_label = '2026/Q2'
),
s AS (
    SELECT *,
           ROUND((rk_collection + rk_billing + rk_atcc + rk_metering + rk_remit) / 5.0, 1) AS avg_rank
    FROM r
)
SELECT *,
       RANK() OVER (ORDER BY avg_rank) AS overall_rank,
       CASE NTILE(3) OVER (ORDER BY avg_rank)
            WHEN 1 THEN 'Top Third'
            WHEN 2 THEN 'Middle Third'
            ELSE        'Bottom Third' END AS tier
FROM s;
GO

-- 9.3 KPI cards: one row of national headline numbers
CREATE OR ALTER VIEW Challenge_day06.vw_NationalKPI AS
SELECT
    cur.received_ngn_bn    AS energy_delivered_ngn_bn,
    cur.collection_ngn_bn  AS cash_collected_ngn_bn,
    cur.cash_per_100_ngn,
    cur.atcc_loss_pct,
    ROUND(cur.atcc_loss_pct - prev.atcc_loss_pct, 2) AS atcc_change_pp,
    cur.metering_rate_pct,
    cur.unmetered_customers,
    cur.remit_perf_pct,
    (SELECT SUM(total_leak_ngn_bn)
     FROM Challenge_day06.DisCo_Quarterly
     WHERE is_total = 1) AS leak_all_quarters_ngn_bn,
    (SELECT ROUND(SUM(total_leak_ngn_bn) * 4.0 / COUNT(*), 2)
     FROM Challenge_day06.DisCo_Quarterly
     WHERE is_total = 1) AS annualised_leak_ngn_bn
FROM Challenge_day06.DisCo_Quarterly AS cur
JOIN Challenge_day06.DisCo_Quarterly AS prev
    ON  prev.disco_name    = cur.disco_name
    AND prev.quarter_label = '2026/Q1'
WHERE cur.is_total = 1 AND cur.quarter_label = '2026/Q2';
GO

-- 9.4 Verify the views
SELECT COUNT(*) AS dashboard_rows FROM Challenge_day06.vw_DisCoDashboard;
SELECT * FROM Challenge_day06.vw_DisCoScorecard ORDER BY overall_rank;
SELECT * FROM Challenge_day06.vw_NationalKPI;
GO