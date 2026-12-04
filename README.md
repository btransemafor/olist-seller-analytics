# Olist Seller Growth & Retention Analysis (2017)

**Analyzing Seller Growth, Retention, Inactivity, and Reactivation in an E-commerce Marketplace**

## 1. Project Overview

This project analyzes seller activity on the Olist Brazilian E-commerce Marketplace throughout 2017.

The objective is to understand how the seller base evolved over time, identify patterns of seller inactivity, and evaluate whether inactive sellers returned to the marketplace.

The analysis was conducted using **SQL Server 2022, Python, Google Sheets, and Looker Studio**.

🔗 **[Explore the Interactive Project Website](https://btransemafor.github.io/DA-Portfolia-Olist-Brazil/)**

### Research Question

> How is the marketplace's seller base growing, and to what extent can sellers maintain their transaction activity over time?

## 2. Data Source

The dataset used in this project was obtained from Kaggle:

- **Dataset:** Brazilian E-Commerce Public Dataset by Olist
- **Source:** [Kaggle – Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
- **Coverage:** Brazilian e-commerce transactions from 2016 to 2018.

The analysis focuses on seller activity during the 2017 calendar year.

## 3. Business Definitions

| Metric | Definition |
|---|---|
| Active Seller | A seller with at least one delivered order in a given month |
| Retained Seller | A seller active in both the previous month and the current month |
| Lost Seller | A seller active in the previous month but inactive in the current month |
| New Active Seller (MoM) | A seller active in the current month but inactive in the previous month; includes first-time active and reactivated sellers |
| Retention Rate | Retained Sellers / Previous Month Active Sellers |
| Reactivated Seller | A previously inactive seller who has at least one delivered order again |

**Important notes:**

- Seller activity is measured using `order_purchase_timestamp`.
- Delivered orders (`order_status = 'delivered'`) are used as the fulfilled-order definition for this project.
- A marketplace order may contain products from multiple sellers. Therefore, marketplace orders and seller-orders are different measures.
- January 2017 retention is unavailable because December 2016 is outside the analysis period.

## 4. Project Workflow

```mermaid
flowchart LR
    A[Kaggle Dataset<br/>Olist E-commerce] --> B[Python<br/>Data Import]
    B --> C[(SQL Server)]
    C --> D[SQL Analysis<br/>CTEs & Window Functions]
    D --> E[Reporting Views]
    E --> F[CSV Export]
    F --> G[Google Sheets]
    G --> H[Looker Studio]
```

| Step | Process | Tools |
|---|---|---|
| 1 | Download and inspect the Olist dataset | Kaggle |
| 2 | Create database tables and import source data | Python, SQL Server |
| 3 | Analyze seller activity and behavioral patterns | SQL, CTEs, Window Functions |
| 4 | Build reusable reporting views | SQL Server |
| 5 | Export reporting views to CSV | SQL Server |
| 6 | Prepare dashboard data sources | Google Sheets |
| 7 | Build interactive dashboards | Looker Studio |

### Why Use SQL Views?

Each dashboard dataset is prepared through a dedicated SQL view.

This approach separates business logic from visualization, improves consistency across reports, and makes the analysis easier to maintain.

When business definitions or source data change, the reporting views can be updated and the CSV files refreshed without rebuilding the dashboard calculations.

## 5. Interactive Dashboards

### Dashboard 1 – Seller Growth Overview | 2017

**Objective:** Monitor monthly seller activity, seller growth, and delivered order performance.

Main metrics:

- Monthly Active Sellers
- Monthly Seller Growth Rate
- Monthly Delivered Orders

![Seller Growth Dashboard](images/page1_growth_overview.png)

[View Interactive Dashboard – Seller Growth Overview](https://datastudio.google.com/embed/reporting/f4b4cbc5-4f74-4a89-b5f7-e85921a0332e/page/p_z4n0iesw9d)

### Dashboard 2 – Seller Retention & Reactivation | 2017

**Objective:** Understand seller retention, investigate seller inactivity, and evaluate reactivation patterns.

Main analysis:

- Monthly Seller Retention
- May–June Seller Loss Analysis
- Seller Reactivation Status
- First Reactivation Month
- Reactivation Rate by Seller Segment

![Seller Retention Dashboard](images/page2_retention_reactivation.png)

[View Interactive Dashboard – Seller Retention & Reactivation](https://datastudio.google.com/embed/reporting/2fc1b544-4cef-4700-932d-32c1afd27d0d/page/CNyEG)

## 6. Key Findings

### 6.1 Seller Growth Overview

- Peak Monthly Active Sellers: **937** (November 2017).
- Average Monthly Active Sellers: approximately **600**.
- Total Delivered Orders: **43,428**.
- Peak Monthly Delivered Orders: **7,289**.

The seller base expanded during 2017, although monthly growth fluctuated, with some periods experiencing a decline in active sellers.

### 6.2 Monthly Seller Retention

- The lowest monthly retention rate occurred between **May and June: 67.67%**.
- The highest number of lost sellers occurred between **November and December: 278 sellers**.
- May–June was selected for deeper investigation because it had the lowest retention rate.

### 6.3 May–June Seller Loss Analysis

In May 2017, there were 563 active sellers.

By June:

- **381 sellers** remained active.
- **182 sellers** became inactive.
- Seller Loss Rate: **32.33%**.

The 182 lost sellers were segmented based on their number of active months between January and May.

| Segment | Prior Active Months | Seller Share |
|---|---:|---:|
| Low Activity | 1 month | 28.02% |
| Intermittent | 2–4 months | 67.03% |
| Consistent | 5 months | 4.95% |

Approximately **95% of lost sellers** belonged to the Low Activity and Intermittent segments.

This suggests that most sellers who became inactive between May and June had not maintained consistent transaction activity beforehand.

### 6.4 Seller Reactivation (July–December 2017)

Among the 182 sellers who became inactive in June:

- **113 sellers** returned with at least one delivered order.
- **69 sellers** did not return during the remainder of 2017.
- Overall Reactivation Rate: **62.09%**.

The timing of reactivation was concentrated in the first two months:

| First Return Month | Returned Sellers | Share |
|---|---:|---:|
| July | 60 | 53.10% |
| August | 29 | 25.66% |
| September | 11 | 9.73% |
| October | 8 | 7.08% |
| November | 3 | 2.65% |
| December | 2 | 1.77% |

Approximately **78.76% of returning sellers** came back in July or August.

This indicates that reactivation among this cohort was concentrated shortly after the initial inactive month.

### 6.5 Reactivation by Seller Segment

| Seller Segment | Reactivation Rate |
|---|---:|
| Low Activity | 60.78% |
| Intermittent | 62.30% |
| Consistent | 66.67% |

The Consistent segment had the highest observed reactivation rate.

However, this segment contained only 9 sellers, so the result should be interpreted cautiously.

## 7. Business Implications

The analysis provides several observations for marketplace seller management:

1. **Monitor seller activity regularly:** A single inactive month does not necessarily mean a seller has permanently left the marketplace.
2. **Identify early inactivity signals:** Sellers with irregular transaction histories may deserve closer monitoring.
3. **Prioritize timely re-engagement:** Most returning sellers in the analyzed cohort returned within the first two months.
4. **Monitor prolonged inactivity:** The 69 sellers who did not return during 2017 may warrant further investigation.

These findings can help inform seller engagement and retention strategies, although additional data would be required to identify the underlying causes of inactivity.

## 8. Limitations

- The analysis covers only the 2017 calendar year.
- Seller activity is measured through delivered orders, not seller logins or platform engagement.
- Reactivation is defined as the first month with a delivered order after the June inactive period.
- Sellers who did not return by December 2017 may have returned after the observation period.
- The seller segmentation thresholds are project-defined based on the number of active months from January to May.
- The findings describe observed patterns and do not establish causal relationships.

## 9. Tools & Technologies

| Tool | Purpose |
|---|---|
| Kaggle | Dataset source |
| Python | Data preparation and database import |
| SQL Server 2022 | Data validation, transformation, analysis, and reporting views |
| SQL (CTEs, Window Functions) | Seller growth, retention, and reactivation calculations |
| Google Sheets | Intermediate CSV data source |
| Looker Studio | Interactive dashboard development |

## 10. Repository Structure

```text
Olist_Seller_Analytics/
├── README.md
├── data/
│   ├── raw/                              # Dataset gốc từ Kaggle
│   └── output/                           # CSV xuất từ reporting views
│       ├── seller_growth_2017.csv
│       ├── delivered_orders_2017.csv
│       ├── seller_retention_2017.csv
│       ├── seller_segmentation_2017.csv
│       ├── reactivation_status_2017.csv
│       ├── first_reactivation_month_2017.csv
│       └── reactivation_by_segment_2017.csv
├── scripts/
│   └── 01_profile_and_load.py
├── sql/
│   ├── 01_data_preparation.sql
│   ├── 02_seller_overview.sql
│   ├── 03_seller_performance.sql
│   ├── 04_product_performance.sql
│   ├── 05_seller_retention.sql
│   └── views/
│       ├── vw_seller_growth_overview.sql
│       └── vw_seller_retention_reactivation.sql
├── images/
│   ├── page1_growth_overview.png
│   └── page2_retention_reactivation.png
└── docs/
    └── Olist_Seller_Report.pdf
```

## 11. Author

**Tran Vo**

Aspiring Data Analyst

- GitHub: [btransemafor](https://github.com/btransemafor)
- LinkedIn: [Tran Ngoc Bao Vo](https://www.linkedin.com/in/tran-vo-ngoc-bao/)

---

**Project Focus:** SQL-based business analysis, seller lifecycle analytics, retention measurement, behavioral segmentation, and dashboard storytelling.
