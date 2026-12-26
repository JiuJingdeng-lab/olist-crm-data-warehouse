-- Required: --hivevar as_of_date=YYYY-MM-DD --hivevar coverage_end=YYYY-MM-DD.
-- coverage_end is an exclusive midnight boundary, and is stored with each result.
-- It must be supplied by the operator; the sample's completeness is not established.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(CAST('${hivevar:as_of_date}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:as_of_date}' AS DATE) AS STRING)='${hivevar:as_of_date}'
 AND CAST('${hivevar:coverage_end}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:coverage_end}' AS DATE) AS STRING)='${hivevar:coverage_end}');
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT mql_id)
 AND COUNT(CASE WHEN seller_id IS NOT NULL THEN 1 END)=COUNT(DISTINCT seller_id)
 AND SUM(CASE WHEN seller_id IS NOT NULL AND (won_at IS NULL OR channel_code IS NULL) THEN 1 ELSE 0 END)=0)
FROM dwd_lead_conversion;
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT CONCAT(order_id,':',CAST(order_item_id AS STRING))))
FROM dwd_order_item;

CREATE TABLE IF NOT EXISTS dws_activation_month (
 won_month DATE, channel_code STRING, signed_seller_cnt BIGINT, eligible_30d_cnt BIGINT,
 short_window_cnt BIGINT, activated_30d_cnt BIGINT, coverage_end DATE
) PARTITIONED BY (as_of_date DATE) STORED AS ORC;

WITH signed AS (
 SELECT seller_id,channel_code,won_at FROM dwd_lead_conversion
 WHERE seller_id IS NOT NULL AND won_at < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
), visible_order_in_window AS (
 SELECT s.seller_id,MIN(o.order_purchase_timestamp) first_purchase
 FROM signed s JOIN dwd_order_item o ON s.seller_id=o.seller_id
 WHERE o.order_status='delivered' AND o.order_delivered_customer_date IS NOT NULL
 AND o.order_delivered_customer_date < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
 AND o.order_purchase_timestamp >= s.won_at AND o.order_purchase_timestamp < s.won_at + INTERVAL '30' DAY
 GROUP BY s.seller_id
)
INSERT OVERWRITE TABLE dws_activation_month PARTITION (as_of_date='${hivevar:as_of_date}')
SELECT CAST(CONCAT(SUBSTR(CAST(s.won_at AS STRING),1,7),'-01') AS DATE), s.channel_code,
 COUNT(*) AS signed_seller_cnt,
 SUM(CASE WHEN s.won_at + INTERVAL '30' DAY <= LEAST(
           CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP),
           CAST('${hivevar:coverage_end}' AS TIMESTAMP)) THEN 1 ELSE 0 END) AS eligible_30d_cnt,
 SUM(CASE WHEN s.won_at + INTERVAL '30' DAY <= LEAST(
           CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP),
           CAST('${hivevar:coverage_end}' AS TIMESTAMP)) THEN 0 ELSE 1 END) AS short_window_cnt,
 SUM(CASE WHEN s.won_at + INTERVAL '30' DAY <= LEAST(
           CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP),
           CAST('${hivevar:coverage_end}' AS TIMESTAMP)) AND a.first_purchase IS NOT NULL
          THEN 1 ELSE 0 END) AS activated_30d_cnt,
 CAST('${hivevar:coverage_end}' AS DATE) AS coverage_end
FROM signed s LEFT JOIN visible_order_in_window a ON s.seller_id=a.seller_id
GROUP BY SUBSTR(CAST(s.won_at AS STRING),1,7),s.channel_code;

CREATE VIEW IF NOT EXISTS ads_activation_month AS
SELECT d.as_of_date,d.won_month,d.channel_code,c.channel_name,d.signed_seller_cnt,
 d.eligible_30d_cnt,d.short_window_cnt,d.activated_30d_cnt,
 CASE WHEN d.eligible_30d_cnt=0 THEN CAST(NULL AS DOUBLE)
      ELSE CAST(d.activated_30d_cnt AS DOUBLE)/CAST(d.eligible_30d_cnt AS DOUBLE) END AS activation_30d_rate,
 d.coverage_end
FROM dws_activation_month d LEFT JOIN dim_channel c ON d.channel_code=c.channel_code;
