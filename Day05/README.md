# Day 05: Do Fashion Shows Actually Make Designers Money?

**30-Day Data Analytics Challenge · SQL Server + Power BI**



![Business Story](images/page1_business_story.png)





![Retail Story](images/page2_retail_story.png)



## The question behind this project

A fashion runway show can cost between $1M and $4M, yet it may last only about 15 minutes. On top of that, many of the clothes displayed never make it to the shops.

So I wanted to look into something: **Do fashion brands that organise runway shows actually perform better financially than brands that don't?**

I used company revenue data, fashion show estimates and retail data to explore the question. I also wanted to see whether there was a noticeable difference between luxury, premium and other fashion brands.

## What I found

After working through the data, a few things caught my attention.

### 1. Having a runway show doesn't automatically mean faster growth

When I compared the average year-over-year revenue growth between 2013 and 2023, the results were quite close.

- Runway brands: 7.16%
- No-show brands: 7.53%

I initially wanted to see a clear difference, but the numbers didn't show that. Brands without runway shows actually had a slightly higher average growth rate.

### 2. The type of fashion brand seems to matter more

Looking at the different brand categories gave me another perspective.

- Luxury runway brands recorded an average growth of 10.3%.
- Athleisure brands without runway shows averaged 10.5%.
- Within the premium category, runway brands averaged 2.5%, while no-show brands averaged 3.4%.

This made me realise that comparing brands based only on whether they organise fashion shows might not tell the full story. Their business models and market positions also matter.

### 3. Revenue per store was very different across brands

I also explored revenue per store using the available company revenue and store count figures.

The average annual revenue per store from 2012 to 2023 was:

- Nike: $430M
- Prada: $78M
- Tommy Hilfiger: $23M

However, I noticed an important limitation here: the store counts are static company-level figures rather than yearly store counts. This means the comparison is heavily influenced by revenue and should not be treated as a precise measure of individual store performance.

### 4. Not every brand experienced the same level of growth

Across 143 brand-year records, I grouped revenue growth into three categories:

- Strong growth (10% or more): 49 records.
- Moderate growth (0–10%): 58 records.
- Decline (below 0%): 36 records.

One thing I found interesting was that strong growth appeared among both brands that organise shows and those that don't.

### 5. A quick look at the retail data

I also explored a separate 2025 boutique dataset containing 2,176 SKUs.

Some of the findings were:

- Average markdown: 12.1%.
- Average return rate: 14.7%.
- Uniqlo had the lowest markdown at 8.9%.
- Gap had the highest markdown at 14.1%.

For product returns, the most common reasons were:

- Changed Mind: 68
- Size: 60
- Quality: 55

This gave me another angle to explore beyond company revenue, particularly how pricing and customer returns appear in retail data.

> **One important thing:** These findings show patterns and relationships in the data. They don't prove that organising a runway show causes a brand's revenue to increase or decrease. The growth categories are also based on rules I defined for this analysis.

## The data I worked with

I used three datasets for this project.

| Dataset | Rows | What it contains |
|---|---:|---|
| `Fashion_company_data_set` (Kaggle) | 156 | 13 fashion brands covering 2012–2023 |
| `fashion_boutique_dataset` (Kaggle) | 2,176 | Retail product data at SKU level for 2025 |
| `fashion_show_benchmarks` (My own dataset) | 13 | Estimated show costs, Media Impact Value (MIV) and wholesale multipliers |

The fashion show benchmark table was created manually using industry estimates. These figures were not independently audited, so I treated them as reference estimates rather than confirmed financial records.

## How I approached the analysis

I used SQL Server for the data preparation and analysis, then Power BI to build the dashboards.

### 1. SQL Server – Data preparation

I started by importing the raw datasets and checking for data quality issues. After cleaning the tables, I created a master table called `fashion_master`.

This table combines the company data with the fashion show benchmarks using a LEFT JOIN. It contains 156 rows.

### 2. SQL Server – Analysis

I created additional fields to help answer the business questions, including:

- Revenue per store.
- MIV ratio.
- Estimated wholesale pipeline.
- Year-over-year revenue growth using the `LAG` window function.

### 3. Power BI – Dashboard development

I used Power BI to create a two-page report.

I worked with DAX measures for the dashboard cards and used a custom blueprint background and JSON theme to organise the report's appearance.

The goal was to make the findings easier to explore rather than just present a collection of numbers.

I also documented the data cleaning process, including the issues I encountered and how I handled them.

You can find it here: [`docs/data_cleaning_log.md`](docs/data_cleaning_log.md).

## How to reproduce this project

If you want to run the project on your own system, these are the steps I followed:

1. Save `Fashion_company_data_set.csv` as a tab-separated file (`.tsv`). This is necessary because the regions column contains commas.
2. Open `sql/Day05_FashionShowROI.sql` and update the two `BULK INSERT` file paths to match your system.
3. Use `CODEPAGE = '65001'` and `ROWTERMINATOR = '\n'`, then execute the SQL script from beginning to end.
4. Open `powerbi/Day05.pbix`, connect it to your SQL Server database and refresh the data.
5. If you want to use the custom theme, go to View → Themes → Browse and import one of the files in `powerbi/themes/`.

## A few things to keep in mind

While working on this project, I also identified some limitations that are important when interpreting the results.

- **Benchmark estimates:** Show costs, MIV and wholesale multipliers are estimated figures I entered manually. The approximately 4.0x MIV ratio is calculated from these inputs, so it is illustrative rather than a measured return.
- **Small sample size:** Only five brands organise shows, and just one of them (H&M) is classified as Digital. This means the group averages are based on relatively few brands.
- **Store counts:** The store counts are static, not yearly figures. Revenue per store should therefore be interpreted carefully.
- **Different time periods:** The retail dataset covers 2025, while the company revenue data covers 2012–2023. They cannot be directly connected year by year.
- **Missing benchmarks:** Four of the eight boutique brands don't have benchmark records, so they appear as "Not benchmarked".
- **Other factors:** Strong growth appears in both groups. Factors such as brand tier, business model and market conditions may also influence performance.

## Project structure

```text
sql/
data/
powerbi/
    ├── pbix
    ├── themes
    └── blueprint
docs/
images/
```

## Final thoughts

I started with a simple question: **Do fashion shows make designers more money?**

But after comparing the figures, I couldn't find a clear growth advantage for brands that organise runway shows.

I also learned the importance of checking the quality of my data, understanding where my numbers come from and being honest about the limitations of an analysis.

One thing I'm taking away from this project is that a dashboard can show interesting numbers, but understanding what those numbers actually mean is what makes the analysis useful.

Another day of learning, asking questions and improving my data analytics skills.

## Author

**Toluwalase Oyenuga**

[LinkedIn](https://www.linkedin.com/in/oyenuga-toluwalase-1751a23a1) · [Portfolio](https://tolu-data-analyst.netlify.app)
