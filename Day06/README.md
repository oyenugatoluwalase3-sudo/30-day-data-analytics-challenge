# Day 06/30: The ₦1.4 Trillion Leak – Where Is Nigeria's Electricity Money Going?

**Where are Nigeria's 11 electricity distribution companies (DisCos) losing money, and what does the metering gap mean for smart-metering businesses?**

This is Day 6 of my **30-Day Data Analytics Challenge**, where I'm using real-world datasets to explore questions around sales, finance and business performance.

For this project, I decided to look into Nigeria's electricity distribution sector using data published by the Nigerian Electricity Regulatory Commission (NERC).

**Tools:** Python (pdfplumber) · SQL Server · Power BI

## 1. What I wanted to find out

I wanted to understand something simple:

For every ₦100 worth of electricity supplied to a DisCo, how much money does it actually collect?

And what happens to the remaining money?

I also wanted to look at the metering situation across the 11 DisCos. How many customers still don't have meters, and could that gap present an opportunity for smart-metering businesses?

## 2. What I found

After extracting, cleaning and analysing the figures from the available NERC reports, a few things stood out.

Here are some of the findings that caught my attention:

- **Only ₦63.77 out of every ₦100** worth of electricity delivered was recovered as cash in 2026/Q2.
- Across the three quarters analysed, the difference between energy delivered and cash collected was **₦1,038.82 billion**. If the same pattern continued for four quarters, that would amount to approximately **₦1.39 trillion annually**. This is an annualised estimate, not a forecast.
- About **55% of this gap (₦574 billion)** came from energy that was never billed, while the remaining **45% (₦465 billion)** was billed but not collected.
- **Abuja and Ibadan accounted for approximately 29%** of the total financial gap.
- All 11 DisCos recorded ATC&C losses above NERC's 16.92% target. Eko had the lowest loss rate at 21.00%, while Kaduna recorded the highest at 67.70%.
- Kaduna and Jos collected less cash than the amount invoiced to them by the upstream power market. Their cash cover ratios were 0.74x and 0.95x, respectively.
- I also found that **4,845,647 customers had no electricity meter**. This means that only 61.51% of customers were metered. Ibadan and Enugu accounted for about 39% of the customers without meters.
- There was also a strong negative relationship between metering rates and ATC&C losses across the 11 DisCos (r = -0.91). In simple terms, DisCos with higher metering rates generally recorded lower losses. However, this relationship alone does not prove that better metering causes lower losses.

One important clarification: NERC reports technical and commercial losses together. Because of this, I couldn't separately identify how much of the unbilled energy was caused by electricity theft, technical losses or other commercial issues.

## 3. The Power BI Dashboard

I built three dashboard pages to make the results easier to explore and compare.

| Overview | DisCo Performance | Metering Gap |
|---|---|---|
| ![](dashboard/01_overview.png) | ![](dashboard/02_disco_performance.png) | ![](dashboard/03_metering_gap.png) |

**Page 1 – Overview:** A general look at the financial gap, cash recovery and national performance.

**Page 2 – DisCo Performance:** A comparison of the 11 electricity distribution companies to see which ones are performing better and which ones have larger losses.

**Page 3 – Metering Gap:** A closer look at customer metering across the DisCos and where the largest gaps exist.

## 4. Where the data came from

I used publicly available quarterly reports from the Nigerian Electricity Regulatory Commission (NERC).

**Source:** NERC 2026/Q1 and 2026/Q2 reports.

The analysis covers three quarters:

- 2025/Q4
- 2026/Q1
- 2026/Q2

I worked with 10 different tables from the reports, covering:

- Energy offtake
- Energy accounting
- Billing efficiency
- BE vs EAE
- Collection efficiency
- ATC&C losses
- GenCo/DRO invoices
- Remittance
- Customer metering
- Meter deployment

I also used `dim_nigeria_discos.csv` to add information such as DisCo codes, headquarters cities and geopolitical zones.

The dataset contains 11 DisCos and NERC's national figures.

## 5. How I worked on the project

The reports came as PDF files, so I couldn't just load them directly into Power BI and start analysing.

I first had to extract the tables, organise the figures and check whether the extracted data made sense.

This was the workflow I followed:

```text
NERC PDF Reports
       |
       v
Python (pdfplumber)
       |
       v
nerc_raw_all.csv (240 rows)
       |
       v
SQL Server
       |
       +--> NERC_Raw
       |
       +--> NERC_Clean
       |
       +--> DisCo_Versions
       |
       +--> DisCo_Quarterly (36 rows)
       |
       v
Validation Checks
       |
       v
Power BI (3 Views)
       |
       v
3-Page Dashboard
```

I used Python for extraction and SQL Server for cleaning, organising and analysing the data before connecting the results to Power BI.

## 6. A few things I considered during the analysis

There were some details I had to pay attention to so that the results would not be misleading.

**Annualised leak:** I calculated this by taking the financial gap across the available quarters, multiplying it by four and dividing by the number of quarters. The dashboard's quarterly card uses the selected quarter multiplied by four.

**Restated figures:** Sometimes NERC updates figures from previously published reports. Where a later report restated an earlier figure, I used the later value. The only restatement identified in this dataset was meter installations for 2026/Q1, where the national figure changed from 357,495 to 426,985.

**National vs DisCo figures:** For national totals, I used NERC's printed "All DisCos" row. For comparisons between individual companies, I used the 11 DisCo records.

**Metering categories:** I followed NERC's colour bands:
- Red: Below 50%
- Amber: 50% to 70%
- Green: 70% and above

**Cash cover:** I calculated this as:

Cash Collected / (NBET + Market Operator Invoices)

A ratio below 1 means that the DisCo collected less cash than the amount invoiced by the upstream power market.

## 7. Checking the numbers

I didn't want to rely only on the dashboard looking correct. I also carried out some checks in SQL to see whether the figures were consistent with the original reports.

Here is what I found:

- In 25 out of 26 checks, the combined figures for the 11 DisCos matched NERC's national totals within 0.1%.
- The remaining check had a difference of 0.105% for 2025/Q4 energy received. I retained NERC's published national figure.
- I recalculated ATC&C losses using `1 - (BE × CE)` and compared the results with NERC's reported values. All 36 records matched.

I documented the cleaning decisions and validation results in the [data cleaning log](docs/data_cleaning_log.md).

## 8. Things to keep in mind

There are a few limitations to this analysis:

- **Limited period:** I only had three quarters of data to work with. The annualised figure is therefore an extrapolation, not a prediction of future losses.
- **Missing customer snapshot:** There was no customer snapshot for 2025/Q4, so the customer metering analysis starts from 2026/Q1.
- **Correlation is not causation:** The relationship between metering rates and losses is based on only 11 DisCos. It does not establish that increasing metering automatically reduces losses.
- **No meter pricing data:** The number of customers without meters gives an indication of the potential market size, but it is not enough to estimate how much a smart-metering business could earn.
- **Loss classification:** NERC combines technical and commercial losses in its reporting, so I couldn't isolate electricity theft from other causes of energy loss.

## 9. How to reproduce the analysis

If you'd like to explore the project or run the analysis yourself, these are the steps I followed.

**Step 1 – Install Python requirements**

```bash
pip install pdfplumber
```

Place the two NERC PDF reports inside `data/raw/`, then run:

```bash
python/extract_nerc_tables.py
```

This generates `nerc_raw_all.csv`, which should contain 240 rows.

**Step 2 – Run the SQL analysis**

Open:

`sql/Day06_NERC_DisCo_Analysis.sql`

Update the file path in Section 2 to match your environment, then execute the script section by section.

I included expected results in the comments to make it easier to check the output.

**Step 3 – Open the Power BI report**

Open:

`powerbi/Day06_DisCo_Leak.pbix`

Update the three views to point to your SQL Server instance and refresh the report.

## 10. What I took away from this project

One thing I learnt from this project is that having electricity delivered and actually collecting money for it are two different things.

The metering figures also made me look at the electricity sector from another angle. Beyond the financial losses experienced by the DisCos, millions of customers still don't have meters.

For someone looking at the smart-metering market, that is an interesting area to investigate further. However, the size of the opportunity would still depend on factors such as meter costs, installation, regulations and customer adoption.

This project also gave me more practice working with PDF-based data, cleaning inconsistent records in SQL Server, validating financial figures and presenting the results in Power BI.

I'm still learning, and this was another opportunity to practise turning raw data into findings that can help answer real business questions.

---

**Author:** Toluwalase

**LinkedIn:** [My LinkedIn](https://www.linkedin.com/in/oyenuga-toluwalase-1751a23a1)  
**Portfolio:** [My Portfolio](https://tolu-data-analyst.netlify.app/)

**Day 06 of 30 – Learning in Public.**
