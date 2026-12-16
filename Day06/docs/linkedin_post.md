# Day 6/30 ⚡ The ₦1.4 Trillion Leak: Where Is Nigeria's Electricity Money Going?

I wanted to understand something about Nigeria's electricity sector:

For every ₦100 worth of electricity delivered to a DisCo, how much money actually comes back?

To find out, I worked with data from NERC's quarterly reports and built a 3-page Power BI dashboard to explore the numbers.

Getting the data ready was another challenge entirely. I had to extract tables from PDF reports using Python, clean and organise the figures in SQL Server, and then move the results into Power BI.

Here are some of the things I found:

💸 **₦63.77 out of every ₦100** worth of electricity delivered was recovered as cash in 2026/Q2.

📉 The gap between electricity delivered and cash collected was **₦1,038.82 billion across three quarters**. If the same pattern continued for a full year, that's approximately ₦1.39 trillion. This is an annualised estimate, not a forecast.

🧾 About **55% of the gap** came from energy that was never billed, while 45% was billed but never paid. NERC combines technical and commercial losses, so I couldn't separate electricity theft from other grid and commercial losses.

🏢 Abuja and Ibadan accounted for approximately **29% of the total financial gap**.

🚨 All 11 DisCos recorded losses above NERC's 16.92% target. Something else that caught my attention was that Kaduna and Jos collected less cash than their upstream power market invoices.

🔌 **4.8 million customers still don't have meters.** Ibadan and Enugu account for about 39% of this group.

📊 I also found a strong negative relationship between metering rates and losses (r = -0.91 across 11 DisCos). DisCos with more metered customers generally recorded lower losses, although this doesn't prove that one causes the other.

## A few things I learned along the way

PDF extraction isn't always as straightforward as it looks. Some tables had incorrect cell arrangements, page numbers didn't match the printed pages, and some captions wrapped across multiple lines.

I also discovered that NERC had restated some Q1 meter installation figures in its next report. For example, the national figure increased from 357,495 to 426,985.

That reminded me why checking the original source and comparing different versions of a report is just as important as writing the SQL queries.

This project gave me more practice with Python, SQL Server, data validation and Power BI. More importantly, it reminded me that a dashboard is only as useful as the data and checks behind it.

I've uploaded the Python extraction script, SQL analysis, Power BI dashboard and data cleaning log to GitHub.

**Link in the comments.**

**I'm curious: Which of these findings caught your attention the most?**

#DataAnalytics #30DayChallenge #PowerBI #SQLServer #Python #Nigeria #EnergyAnalytics #LearningInPublic