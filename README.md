# Card Transaction Intelligence Platform

> **End-to-end data platform** built for a US Card business team — engineering a governed star schema, automated quality monitoring, RFM customer scoring, and self-service BI dashboards that translate 500K+ transaction records into customer segment strategy and risk intelligence.

---

## Project Overview

This project demonstrates the three core competencies of a Senior Data Analyst role at a financial institution:

| Pillar | What was built |
|---|---|
| **Business Intelligence** | Three-page Power BI dashboard surfacing customer segment behavior, channel risk concentration, and monthly volume trends for business strategy decisions |
| **Data Management** | Snowflake star schema with referential integrity, data lineage documentation, five SQL quality checks, and a statistical validation framework comparing raw vs augmented data distributions |
| **Innovation** | Python-to-Snowflake RFM customer scoring pipeline, automated data quality monitoring, and LLM-augmented data engineering — all built on open source tools |

---

## Architecture

```
Raw CSV (2,512 rows)
    │
    ▼
Python — Data Augmentation (500K rows)
    │   data_augmentation.py
    │   Statistical validation: KS test, categorical drift, business rules
    │
    ▼
Snowflake — Star Schema
    │   STG_TRANSACTIONS (staging)
    │   FACT_TRANSACTIONS (500K rows)
    │   DIM_CUSTOMER · DIM_DATE · DIM_LOCATION · DIM_MERCHANT · DIM_RFM
    │
    ▼
Python — RFM Customer Scoring
    │   06_rfm_scoring.ipynb
    │   Snowflake → Pandas → RFM scores → DIM_RFM → Snowflake
    │
    ▼
Power BI — Self-Service Dashboard (DirectQuery)
        Executive Summary · Customer Intelligence · Risk & Quality Signals
```

---

## Tech Stack

| Layer | Tools |
|---|---|
| Cloud Data Warehouse | Snowflake (Snowsight, DirectQuery) |
| Data Processing | Python, Pandas, NumPy, SciPy |
| Snowflake Connector | snowflake-connector-python |
| Local Analytics | DuckDB |
| Business Intelligence | Power BI Desktop, DAX |
| Version Control | Git, GitHub |

---

## Dataset

**Source:** Bank Transaction Dataset — Kaggle
**Raw size:** 2,512 rows × 16 columns
**Augmented size:** 500,000 rows × 19 columns

**Key fields:** TransactionID, AccountID, MerchantID, TransactionAmount, AccountBalance, TransactionDate, Channel (Online/ATM/Branch), CustomerAge, CustomerOccupation, LoginAttempts, DeviceID, Location

**Engineered features:**
- `AgeGroup` — Student / Early Career / Mid Career / Pre-Retirement / Retired
- `VelocitySeconds` — inter-transaction time gap in seconds
- `Flag_HighLoginAttempts` — LoginAttempts > 3
- `Flag_HighVelocity` — VelocitySeconds < 60
- `Flag_LargeTransaction` — above 95th percentile amount
- `Flag_AnyAnomaly` — composite flag across all three

---

## Snowflake Schema

```
FACT_TRANSACTIONS (500K rows)
    ├── DIM_CUSTOMER    (unique accounts — demographics, income tier)
    ├── DIM_DATE        (calendar attributes — year, month, quarter, weekday)
    ├── DIM_LOCATION    (city-level geographic data)
    ├── DIM_MERCHANT    (merchant profiles, volume tier)
    └── DIM_RFM         (RFM scores — Platinum/Gold/Silver/At-Risk)
```

All foreign key relationships validated — zero orphan records across all four dimension joins.

---

## Data Quality Framework

Five SQL quality checks run against FACT_TRANSACTIONS in Snowflake:

| Check | Result |
|---|---|
| Null check — TransactionAmount, AccountID, TransactionDate | ✅ 0 nulls |
| Balance consistency — Debit transactions with negative amounts | ✅ 0 violations |
| Login attempts distribution — 80% at 1 attempt, realistic tail to 5 | ✅ Validated |
| Device consistency — accounts appearing on 3+ devices | ⚠️ Augmentation artifact — documented |
| Referential integrity — all four FACT → DIM joins | ✅ 0 orphan records |

Statistical validation of augmentation (KS test, categorical drift, business rules) documented in `03_visual_eda_validation.ipynb`.

---

## RFM Customer Scoring Model

**Pipeline:** Snowflake → Python/Pandas → DIM_RFM → Power BI

**Methodology:** Quartile-based scoring across three behavioral dimensions:

| Dimension | Metric | Scoring |
|---|---|---|
| Recency | Days since last transaction | Lower days = higher score (inverted) |
| Frequency | Total transaction count | Higher count = higher score |
| Monetary | Total transaction value | Higher value = higher score |

**Tier distribution (augmented dataset):**

| Tier | Score | % of Customers |
|---|---|---|
| Platinum | 10-12 | 40.8% |
| Gold | 7-9 | 40.2% |
| Silver | 4-6 | 18.2% |
| At-Risk | 1-3 | 0.8% |

> Note: Tier distribution skews toward Platinum/Gold due to augmentation methodology. In production data with natural behavioral variation, At-Risk would represent ~20-30% of accounts — the primary target for credit intervention strategy.

---

## Power BI Dashboard

Three pages connected live to Snowflake via DirectQuery:

**Page 1 — Executive Summary**
- KPI cards: 500K transactions, $148.81M volume, $297.61 avg transaction, 6.86% anomaly rate
- Monthly volume trend (Jan-2022 → Dec-2023)
- Channel mix donut (Online 34% / Branch 33% / ATM 32%)
- Top cities by transaction volume
- Date range slicer

**Page 2 — Customer Intelligence**
- Transaction volume and count by occupation segment
- Channel preference by occupation (clustered bar)
- Average transaction amount by age group
- Income tier distribution
- RFM tier slicer + Occupation slicer

**Page 3 — Risk & Quality Signals**
- Anomaly rate KPI cards by flag type (High Login 1.97%, Large Transaction 5.00%)
- Flagged transaction count by channel and occupation
- Anomaly rate trend over time
- Login attempts distribution
- Data quality pass rate scorecard (98.03% login, 95% large txn, 100% velocity)
- Channel slicer + RFM tier slicer

---

## SQL Analytics Layer

Eight analytical query groups written in Snowflake SQL covering all three JD pillars:

| Query | Business Question | Pillar |
|---|---|---|
| Q1 | Transaction volume by customer occupation | BI |
| Q2 | Anomaly rate by channel | BI + Data Mgmt |
| Q3 | Monthly volume and flag rate trend | BI |
| Q4 | Top merchants by transaction volume | BI |
| Q4b | Merchants with disproportionate flag rates (HAVING filter for sample noise) | BI + Data Mgmt |
| Q5 | Geographic concentration — city % of total volume | BI + Innovation |
| Q5b | Channel mix by city using PARTITION BY | Innovation |
| Q6 | Cumulative monthly volume + rank (ROWS BETWEEN window function) | Innovation |

---

## Project Structure

```
card-transaction-intelligence-platform/
│
├── data/
│   ├── raw/                          ← original Kaggle dataset (2,512 rows)
│   └── augmented/                    ← augmented dataset (500K rows)
│
├── notebooks/
│   ├── 01_data_augmentation.ipynb    ← scale raw data, engineer features
│   ├── 02_data_validation.ipynb      ← statistical + quality validation
│   ├── 03_visual_eda_validation.ipynb ← KDE plots, correlation heatmaps, EDA
│   └── 06_rfm_scoring.ipynb          ← RFM model, Snowflake pipeline
│
├── sql/
│   ├── snowflake_star_schema.sql     ← DDL for all 6 tables
│   ├── analytical_queries.sql        ← Q1-Q6 business queries
│   └── quality_checks.sql            ← 5 data quality checks
│
├── powerbi/
│   ├── dashboard.pbix                ← Power BI file
│   └── screenshots/                  ← page exports for preview
│
├── outputs/
│   ├── dim_rfm_scores.csv            ← RFM scored customer table
│   ├── validation_report.html        ← data quality HTML report
│   └── schema_summary.csv            ← Snowflake schema documentation
│
└── docs/
    ├── data_dictionary.md            ← field definitions and business rules
    ├── lineage_diagram.png           ← raw → Snowflake → Power BI flow
    └── dax_reference.html            ← complete DAX measures reference
```

---

## Key Findings

**Customer segments:** Doctor occupation drives disproportionately more transaction volume than all other segments combined — primary target for credit limit strategy and premium product offerings.

**Channel risk:** All three channels show nearly equal anomaly rates (~7%) and flagged transaction counts — risk is evenly distributed, not concentrated in any single channel.

**Temporal pattern:** Anomaly rate remains stable at 6.5-7.5% across 24 months — no upward trend, indicating stable risk environment in the augmented dataset.

**Data quality:** Pipeline passes 4 of 5 quality checks cleanly. Device consistency check surfaces augmentation artifact — all accounts show 10-12 unique devices due to DeviceID variation introduced during row replication. In production, this check would flag genuine device-switching fraud signals.

**RFM scoring:** Quartile-based scoring avoids hardcoded thresholds — self-adjusting to any data distribution. At-Risk tier (0.8%) represents primary intervention candidates for churn prevention and credit strategy.

---

## Limitations & Production Considerations

- **Augmentation methodology** introduces statistical artifacts (device count inflation, uniform merchant tiers, RFM distribution skew) — all documented in validation notebooks
- **High Velocity flag** returns 0% due to minimum 1-day gap engineered in PreviousTransactionDate — production data with real consecutive transactions would activate this signal
- **Merchant category codes (MCC)** absent from dataset — production analysis would enable merchant-type segmentation beyond individual MerchantID ranking
- **RFM tier thresholds** are percentile-based on augmented data — production deployment would recalibrate on real behavioral distribution

---

## Author

**Kankshita Siddhabathuni**
Data Analyst — 3+ years experience in fraud analytics and risk intelligence
MS Business Analytics, University of Texas at Arlington
[LinkedIn](#) | [GitHub](#)
