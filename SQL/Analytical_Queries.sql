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


--SHOW TABLES IN SCHEMA CARD_INTELLIGENCE.PUBLIC;

--2 Business question: "Which transaction channel — Online, ATM, or Branch — carries the highest anomaly rate, and does that risk concentration align --with where the most value flows through?"

select channel, sum(flag_any_anomaly) as anomaly_per_channel, 
count(transactionid) as transactions_per_channel,
round((sum(flag_any_anomaly)/count(transactionid) ) * 100,2) as anomaly_rate
from fact_transactions
group by channel
ORDER BY anomaly_rate DESC;


--3Business question: "How has transaction volume and average transaction size trended month over month, and is the rate of flagged transactions rising or falling alongside that growth?"

select dt.month_name,dt.year,dt.month,
sum(ft.transactionamount) as transaction_volume,
avg(ft.transactionamount) as transaction_average,
round((sum(ft.flag_any_anomaly)/count(ft.flag_any_anomaly))*100,2) as rate_of_flagged_transactions
from fact_transactions as ft
left join  dim_date as dt
on ft.date_id = dt.date_id
group by dt.month_name,dt.year,dt.month
order by dt.year,dt.month ;

--4 Business question: "Which merchants are driving the most transaction volume on our platform, and what tier do they fall into?"


select dm.merchantid, dm.merchant_tier,
sum(ft.transactionamount) as totalvolume
from fact_transactions as ft 
left join dim_merchant as dm
on ft.merchantid = dm.merchantid
group by dm.merchantid,dm.merchant_tier
order by totalvolume desc limit 10;


select count(distinct merchantid) from dim_merchant;

--4b Business question: "Beyond just the biggest merchants, which merchants show disproportionately high anomaly rates relative to their size — and how do we avoid flagging statistically meaningless small-sample noise?"

select ft.merchantid, dm.merchant_tier,
round(sum(ft.flag_any_anomaly)/count(ft.transactionid)*100,2) as proportion_of_anomaly_per_merchnat
from fact_transactions as ft
left join dim_merchant as dm
on ft.merchantid = dm.merchantid
group by ft.merchantid, dm.merchant_tier
having count(ft.merchantid)>=50
order by  proportion_of_anomaly_per_merchnat desc;

select merchant_tier,count(merchantid)
from dim_merchant
group by merchant_tier;
--5 Business question: "Where is our transaction volume geographically concentrated, and what percentage of total company-wide volume does each city represent?"

SELECT
    dl.city,
    SUM(ft.transactionamount) AS city_volume,
    ROUND(
        SUM(ft.transactionamount) / SUM(SUM(ft.transactionamount)) OVER () * 100
    , 2) AS pct_of_total_volume
FROM fact_transactions ft
LEFT JOIN dim_location dl ON ft.location_id = dl.location_id
GROUP BY dl.city, dl.location_id
ORDER BY city_volume DESC;


--5b Business question: "Within each city, what percentage of transactions go through each channel — and does this reveal regional channel preferences that should inform branch or ATM placement strategy?"


select dl.city,ft.channel,
round (sum(ft.transactionamount)/sum(sum(ft.transactionamount)) over(partition by dl.city)*100,2) as amount_per_channel_per_city,
round (count(ft.transactionid)/sum(count(ft.transactionid)) over(partition by dl.city)*100,2) as count_per_channel_per_city
from fact_transactions as ft
left join dim_location dl ON ft.location_id = dl.location_id
group by dl.city,ft.channel;

-- 6 Business question: "What does our cumulative transaction volume look like month over month, and which months performed best relative to others?"

select dd.month,dd.month_name,dd.year,
sum(ft.transactionamount) as monthly_volume,
sum(sum(ft.transactionamount)) over(order by dd.year ,dd.month rows between unbounded preceding and current row) as cumulative_monthly_volume,
rank() over(order by sum(ft.transactionamount) desc) as monthly_volume_rank
from fact_transactions as ft
left join dim_date as dd on ft.date_id = dd.date_id
group by dd.month,dd.month_name,dd.year;

