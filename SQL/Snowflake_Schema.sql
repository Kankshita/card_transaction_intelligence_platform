-- ════════════════════════════════════════════════════════════════════════════
--   CARD TRANSACTION INTELLIGENCE PLATFORM — SNOWFLAKE STAR SCHEMA
--   Database: CARD_INTELLIGENCE | Schema: PUBLIC
--   Run each section in order. Highlight a block and press Cmd/Ctrl+Enter
--   to run just that block, or run the whole script top to bottom.
-- ════════════════════════════════════════════════════════════════════════════

USE DATABASE CARD_INTELLIGENCE;
USE SCHEMA PUBLIC;

-- ────────────────────────────────────────────────────────────────────────────
--  STEP 1 — Quick sanity check on staging table
-- ────────────────────────────────────────────────────────────────────────────

SELECT COUNT(*) AS total_rows FROM STG_TRANSACTIONS;

DESCRIBE TABLE STG_TRANSACTIONS;


-- ────────────────────────────────────────────────────────────────────────────
--  STEP 2 — DIM_DATE
--  One row per unique transaction date with calendar attributes
-- ────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE TABLE DIM_DATE AS
SELECT DISTINCT
    TO_NUMBER(TO_CHAR(CAST(TRANSACTIONDATE AS DATE), 'YYYYMMDD'))  AS DATE_ID,
    CAST(TRANSACTIONDATE AS DATE)                                   AS FULL_DATE,
    TO_CHAR(FULL_DATE, 'Mon-YYYY')                                 AS YEAR_MONTH_LABEL,
    YEAR(FULL_DATE) * 100 + MONTH(FULL_DATE)                       AS YEAR_MONTH_SORT,
    YEAR(CAST(TRANSACTIONDATE AS DATE))                             AS YEAR,
    MONTH(CAST(TRANSACTIONDATE AS DATE))                            AS MONTH,
    DAY(CAST(TRANSACTIONDATE AS DATE))                              AS DAY,
    QUARTER(CAST(TRANSACTIONDATE AS DATE))                          AS QUARTER,
    DAYOFWEEK(CAST(TRANSACTIONDATE AS DATE))                        AS DAY_OF_WEEK,
    DAYNAME(CAST(TRANSACTIONDATE AS DATE))                          AS DAY_NAME,
    MONTHNAME(CAST(TRANSACTIONDATE AS DATE))                        AS MONTH_NAME,
    CASE WHEN DAYOFWEEK(CAST(TRANSACTIONDATE AS DATE)) IN (0,6)
         THEN 'Weekend' ELSE 'Weekday' END                          AS WEEKDAY_FLAG,
    'Q' || QUARTER(CAST(TRANSACTIONDATE AS DATE)) || '-' ||
          YEAR(CAST(TRANSACTIONDATE AS DATE))                       AS QUARTER_LABEL
FROM STG_TRANSACTIONS
WHERE TRANSACTIONDATE IS NOT NULL;

SELECT COUNT(*) AS dim_date_rows FROM DIM_DATE;
SELECT * FROM DIM_DATE LIMIT 5;





-- ────────────────────────────────────────────────────────────────────────────
--  STEP 3 — DIM_CUSTOMER
--  One row per unique account with demographics and derived segments
-- ────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE DIM_CUSTOMER AS
SELECT
    ACCOUNTID,
    MIN(CUSTOMERAGE)        AS CUSTOMERAGE,
    MIN(CUSTOMEROCCUPATION) AS CUSTOMEROCCUPATION,
    MIN(AGEGROUP)           AS AGEGROUP,
    CASE MIN(CUSTOMEROCCUPATION)
        WHEN 'Doctor'   THEN 'High'
        WHEN 'Engineer' THEN 'High'
        WHEN 'Retired'  THEN 'Medium'
        WHEN 'Student'  THEN 'Low'
        ELSE 'Medium'
    END AS INCOME_TIER
FROM STG_TRANSACTIONS
WHERE ACCOUNTID IS NOT NULL
GROUP BY ACCOUNTID;

--CREATE OR REPLACE TABLE DIM_CUSTOMER AS
--SELECT DISTINCT
  --  ACCOUNTID,
    --CUSTOMERAGE,
    --CUSTOMEROCCUPATION,
    --AGEGROUP,
    --CASE CUSTOMEROCCUPATION
      --  WHEN 'Doctor'   THEN 'High'
        --WHEN 'Engineer' THEN 'High'
        --WHEN 'Retired'  THEN 'Medium'
        --WHEN 'Student'  THEN 'Low'
       -- ELSE 'Medium'
    --END AS INCOME_TIER
--FROM STG_TRANSACTIONS
--WHERE ACCOUNTID IS NOT NULL;

--SELECT COUNT(*) AS dim_customer_rows FROM DIM_CUSTOMER;
--SELECT * FROM DIM_CUSTOMER LIMIT 5;


-- ────────────────────────────────────────────────────────────────────────────
--  STEP 4 — DIM_MERCHANT
--  One row per unique merchant with volume-based tiering
-- ────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE TABLE DIM_MERCHANT AS
SELECT
    MERCHANTID,
    COUNT(*)                              AS TOTAL_TRANSACTIONS,
    ROUND(AVG(TRANSACTIONAMOUNT), 2)      AS AVG_TRANSACTION_AMOUNT,
    ROUND(SUM(TRANSACTIONAMOUNT), 2)      AS TOTAL_VOLUME,
    CASE
        WHEN COUNT(*) > 1000 THEN 'High Volume'
        WHEN COUNT(*) > 500  THEN 'Medium Volume'
        ELSE 'Standard'
    END AS MERCHANT_TIER
FROM STG_TRANSACTIONS
WHERE MERCHANTID IS NOT NULL
GROUP BY MERCHANTID;

SELECT COUNT(*) AS dim_merchant_rows FROM DIM_MERCHANT;
SELECT * FROM DIM_MERCHANT ORDER BY TOTAL_VOLUME DESC LIMIT 5;


-- ────────────────────────────────────────────────────────────────────────────
--  STEP 5 — DIM_LOCATION
--  One row per unique city with aggregated volume
-- ────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE TABLE DIM_LOCATION AS
SELECT
    ROW_NUMBER() OVER (ORDER BY LOCATION)  AS LOCATION_ID,
    LOCATION                                AS CITY,
    COUNT(*)                                AS TRANSACTION_COUNT,
    ROUND(SUM(TRANSACTIONAMOUNT), 2)        AS TOTAL_VOLUME
FROM STG_TRANSACTIONS
WHERE LOCATION IS NOT NULL
GROUP BY LOCATION;

SELECT COUNT(*) AS dim_location_rows FROM DIM_LOCATION;
SELECT * FROM DIM_LOCATION ORDER BY TOTAL_VOLUME DESC LIMIT 5;


-- ────────────────────────────────────────────────────────────────────────────
--  STEP 6 — FACT_TRANSACTIONS
--  Core fact table — one row per transaction, foreign keys to all dimensions
-- ────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE TABLE FACT_TRANSACTIONS AS
SELECT
    s.TRANSACTIONID,
    s.ACCOUNTID,
    s.MERCHANTID,
    l.LOCATION_ID,
    TO_NUMBER(TO_CHAR(CAST(s.TRANSACTIONDATE AS DATE), 'YYYYMMDD'))   AS DATE_ID,

    s.TRANSACTIONAMOUNT,
    s.ACCOUNTBALANCE,
    s.TRANSACTIONDURATION,
    s.LOGINATTEMPTS,
    s.VELOCITYSECONDS,

    s.TRANSACTIONTYPE,
    s.CHANNEL,
    s.DEVICEID,

    s.FLAG_HIGHLOGINATTEMPTS,
    s.FLAG_HIGHVELOCITY,
    s.FLAG_LARGETRANSACTION,

    CASE WHEN s.FLAG_HIGHLOGINATTEMPTS = 1
          OR  s.FLAG_HIGHVELOCITY = 1
          OR  s.FLAG_LARGETRANSACTION = 1
         THEN 1 ELSE 0 END                                            AS FLAG_ANY_ANOMALY,

    CAST(s.TRANSACTIONDATE AS TIMESTAMP)          AS TRANSACTION_DATE,
    CAST(s.PREVIOUSTRANSACTIONDATE AS TIMESTAMP)  AS PREVIOUS_TRANSACTION_DATE

FROM STG_TRANSACTIONS s
LEFT JOIN DIM_LOCATION l ON s.LOCATION = l.CITY
WHERE s.TRANSACTIONID IS NOT NULL;

SELECT COUNT(*) AS fact_transactions_rows FROM FACT_TRANSACTIONS;
SELECT * FROM FACT_TRANSACTIONS LIMIT 5;


-- ────────────────────────────────────────────────────────────────────────────
--  STEP 7 — Referential integrity validation
--  Confirms every foreign key in FACT joins cleanly to its dimension
-- ────────────────────────────────────────────────────────────────────────────

SELECT 'AccountID -> DIM_CUSTOMER' AS check_name,
       COUNT(*) AS orphan_rows
FROM FACT_TRANSACTIONS f
LEFT JOIN DIM_CUSTOMER c ON f.ACCOUNTID = c.ACCOUNTID
WHERE c.ACCOUNTID IS NULL

UNION ALL

SELECT 'MerchantID -> DIM_MERCHANT',
       COUNT(*)
FROM FACT_TRANSACTIONS f
LEFT JOIN DIM_MERCHANT m ON f.MERCHANTID = m.MERCHANTID
WHERE m.MERCHANTID IS NULL

UNION ALL

SELECT 'LocationID -> DIM_LOCATION',
       COUNT(*)
FROM FACT_TRANSACTIONS f
LEFT JOIN DIM_LOCATION l ON f.LOCATION_ID = l.LOCATION_ID
WHERE l.LOCATION_ID IS NULL

UNION ALL

SELECT 'DateID -> DIM_DATE',
       COUNT(*)
FROM FACT_TRANSACTIONS f
LEFT JOIN DIM_DATE d ON f.DATE_ID = d.DATE_ID
WHERE d.DATE_ID IS NULL;

-- all four rows above should show orphan_rows = 0

-- Q1: transaction volume by customer occupation
SELECT
    c.CUSTOMEROCCUPATION,
    COUNT(f.TRANSACTIONID)              AS TOTAL_TRANSACTIONS,
    ROUND(SUM(f.TRANSACTIONAMOUNT), 2)  AS TOTAL_VOLUME,
    ROUND(AVG(f.TRANSACTIONAMOUNT), 2)  AS AVG_TRANSACTION
FROM FACT_TRANSACTIONS f
JOIN DIM_CUSTOMER c ON f.ACCOUNTID = c.ACCOUNTID
GROUP BY c.CUSTOMEROCCUPATION
ORDER BY TOTAL_VOLUME DESC;
