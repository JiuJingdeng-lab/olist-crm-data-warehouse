-- Required hivevars: as_of_date, coverage_end, last_complete_month (YYYY-MM-DD).
-- coverage_end is exclusive midnight; last_complete_month must be a month start.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(CAST('${hivevar:as_of_date}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:as_of_date}' AS DATE) AS STRING)='${hivevar:as_of_date}'
 AND CAST('${hivevar:coverage_end}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:coverage_end}' AS DATE) AS STRING)='${hivevar:coverage_end}'
 AND CAST('${hivevar:last_complete_month}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:last_complete_month}' AS DATE) AS STRING)='${hivevar:last_complete_month}'
 AND SUBSTR('${hivevar:last_complete_month}',9,2)='01'
 AND CAST(ADD_MONTHS('${hivevar:last_complete_month}',1) AS DATE) <= CAST('${hivevar:coverage_end}' AS DATE)
 AND CAST(ADD_MONTHS('${hivevar:last_complete_month}',1) AS DATE) <= DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1));
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT CONCAT(order_id,':',CAST(order_item_id AS STRING)))
 AND SUM(CASE WHEN seller_id IS NULL OR TRIM(seller_id)='' OR order_purchase_timestamp IS NULL
                   OR price IS NULL OR freight_value IS NULL THEN 1 ELSE 0 END)=0) FROM dwd_order_item;
-- The calendar generator below covers 240 months; reject longer spans rather than truncate.
SELECT ASSERT_TRUE(COALESCE(MAX(MONTHS_BETWEEN(CAST('${hivevar:last_complete_month}' AS DATE),
 CAST(CONCAT(SUBSTR(CAST(order_purchase_timestamp AS STRING),1,7),'-01') AS DATE))),0)<240)
FROM dwd_order_item WHERE order_status='delivered' AND order_delivered_customer_date IS NOT NULL
 AND order_delivered_customer_date < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
 AND SUBSTR(CAST(order_purchase_timestamp AS STRING),1,7)<=SUBSTR('${hivevar:last_complete_month}',1,7);

CREATE TABLE IF NOT EXISTS dws_seller_month (
 purchase_month DATE, seller_id STRING, order_cnt BIGINT, item_amount DECIMAL(18,2),
 freight_amount DECIMAL(18,2), last_purchase_date DATE, first_active_month DATE,
 active_flag INT, prev_active_flag INT, seller_status STRING, coverage_end DATE, last_complete_month DATE
) PARTITIONED BY (as_of_date DATE) STORED AS ORC;

WITH monthly AS (
 SELECT seller_id,SUBSTR(CAST(order_purchase_timestamp AS STRING),1,7) month_key,
        COUNT(DISTINCT order_id) order_cnt,SUM(price) item_amount,SUM(freight_value) freight_amount,
        MAX(SUBSTR(CAST(order_purchase_timestamp AS STRING),1,10)) month_last
 FROM dwd_order_item WHERE order_status='delivered' AND order_delivered_customer_date IS NOT NULL
 AND order_delivered_customer_date < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
 AND SUBSTR(CAST(order_purchase_timestamp AS STRING),1,7)<=SUBSTR('${hivevar:last_complete_month}',1,7)
 GROUP BY seller_id,SUBSTR(CAST(order_purchase_timestamp AS STRING),1,7)
), firsts AS (
 SELECT seller_id,MIN(month_key) first_month FROM monthly GROUP BY seller_id
), calendar AS (
 SELECT f.seller_id,f.first_month,ADD_MONTHS(CONCAT(f.first_month,'-01'),seq.pos) month_value
 FROM firsts f LATERAL VIEW POSEXPLODE(SPLIT(REPEAT('x,',240),',')) seq AS pos, token
 WHERE seq.pos <= CAST(MONTHS_BETWEEN(CAST('${hivevar:last_complete_month}' AS DATE),
                              CAST(CONCAT(f.first_month,'-01') AS DATE)) AS INT)
), filled AS (
 SELECT c.seller_id,c.first_month,c.month_value,COALESCE(m.order_cnt,CAST(0 AS BIGINT)) order_cnt,
        COALESCE(m.item_amount,CAST(0 AS DECIMAL(18,2))) item_amount,
        COALESCE(m.freight_amount,CAST(0 AS DECIMAL(18,2))) freight_amount,m.month_last,
        CASE WHEN m.seller_id IS NULL THEN 0 ELSE 1 END active_flag
 FROM calendar c LEFT JOIN monthly m ON c.seller_id=m.seller_id AND SUBSTR(c.month_value,1,7)=m.month_key
), windowed AS (
 SELECT *,LAG(active_flag,1,0) OVER (PARTITION BY seller_id ORDER BY month_value) previous_flag,
        LAST_VALUE(month_last,true) OVER (PARTITION BY seller_id ORDER BY month_value
          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) last_seen
 FROM filled
)
INSERT OVERWRITE TABLE dws_seller_month PARTITION (as_of_date='${hivevar:as_of_date}')
SELECT CAST(month_value AS DATE),seller_id,order_cnt,CAST(item_amount AS DECIMAL(18,2)),
       CAST(freight_amount AS DECIMAL(18,2)),CAST(last_seen AS DATE),CAST(CONCAT(first_month,'-01') AS DATE),
       active_flag,previous_flag,
       CASE WHEN active_flag=0 THEN '沉默' WHEN SUBSTR(month_value,1,7)=first_month THEN '首次'
            WHEN previous_flag=1 THEN '持续' ELSE '回流' END,
       CAST('${hivevar:coverage_end}' AS DATE),CAST('${hivevar:last_complete_month}' AS DATE)
FROM windowed;

-- Stable BI interface; currently a projection without additional calculations.
CREATE VIEW IF NOT EXISTS ads_seller_operation_month AS
SELECT as_of_date,purchase_month,seller_id,order_cnt,item_amount,freight_amount,last_purchase_date,
 first_active_month,active_flag,prev_active_flag,seller_status,coverage_end,last_complete_month
FROM dws_seller_month;
