-- --hivevar as_of_date=YYYY-MM-DD; uses current validated DWD, one partition per cutoff.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(CAST('${hivevar:as_of_date}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:as_of_date}' AS DATE) AS STRING)='${hivevar:as_of_date}');
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT mql_id)
 AND COUNT(CASE WHEN seller_id IS NOT NULL THEN 1 END)=COUNT(DISTINCT seller_id)
 AND SUM(CASE WHEN seller_id IS NOT NULL AND (won_at IS NULL OR sr_id IS NULL OR TRIM(sr_id)='') THEN 1 ELSE 0 END)=0)
FROM dwd_lead_conversion;

CREATE TABLE IF NOT EXISTS dws_sales_month (
 won_month DATE, sr_id STRING, signed_seller_cnt BIGINT, valid_cycle_cnt BIGINT,
 avg_cycle_days DOUBLE, median_cycle_days DOUBLE
) PARTITIONED BY (as_of_date DATE) STORED AS ORC;

INSERT OVERWRITE TABLE dws_sales_month PARTITION (as_of_date='${hivevar:as_of_date}')
SELECT CAST(CONCAT(SUBSTR(CAST(won_at AS STRING),1,7),'-01') AS DATE) AS won_month,
       sr_id, COUNT(DISTINCT seller_id) AS signed_seller_cnt,
       COUNT(cycle_days) AS valid_cycle_cnt, AVG(CAST(cycle_days AS DOUBLE)) AS avg_cycle_days,
       PERCENTILE(CAST(cycle_days AS BIGINT),0.5) AS median_cycle_days
FROM dwd_lead_conversion
WHERE seller_id IS NOT NULL AND won_at < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
GROUP BY SUBSTR(CAST(won_at AS STRING),1,7),sr_id;

-- Stable BI interface; currently a projection without additional calculations.
CREATE VIEW IF NOT EXISTS ads_sales_month AS
SELECT as_of_date,won_month,sr_id,signed_seller_cnt,valid_cycle_cnt,avg_cycle_days,median_cycle_days
FROM dws_sales_month;
