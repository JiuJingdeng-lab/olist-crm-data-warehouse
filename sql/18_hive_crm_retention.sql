-- CRM cohort: a signed merchant enters at the first FULL calendar month after signing.
-- Uses current DWD and existing seller-month snapshots; rebuild after input batch changes.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(COUNT(*)=COUNT(DISTINCT seller_id))
FROM dwd_lead_conversion WHERE seller_id IS NOT NULL;
SELECT ASSERT_TRUE(COUNT(*)=COUNT(DISTINCT CONCAT(CAST(as_of_date AS STRING),':',CAST(purchase_month AS STRING),':',seller_id)))
FROM dws_seller_month;

CREATE VIEW IF NOT EXISTS ads_crm_seller_month AS
SELECT d.as_of_date,d.purchase_month,d.seller_id,c.channel_code,c.won_at,
       d.active_flag,d.order_cnt,d.coverage_end,d.last_complete_month
FROM dws_seller_month d JOIN dwd_lead_conversion c ON d.seller_id=c.seller_id
WHERE c.won_at < CAST(DATE_ADD(d.as_of_date,1) AS TIMESTAMP)
  AND d.purchase_month >= CAST(ADD_MONTHS(CONCAT(SUBSTR(CAST(c.won_at AS STRING),1,7),'-01'),1) AS DATE);

CREATE VIEW IF NOT EXISTS ads_crm_channel_retention_month AS
SELECT d.as_of_date,d.purchase_month,d.channel_code,
       COUNT(*) AS active_seller_cnt,
       CASE WHEN CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)<=d.last_complete_month
            THEN SUM(CASE WHEN n.active_flag=1 THEN 1 ELSE 0 END)
            ELSE CAST(NULL AS BIGINT) END AS retained_cnt,
       CASE WHEN CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)<=d.last_complete_month
            THEN CAST(SUM(CASE WHEN n.active_flag=1 THEN 1 ELSE 0 END) AS DOUBLE)/CAST(COUNT(*) AS DOUBLE)
            ELSE CAST(NULL AS DOUBLE) END AS retention_rate,
       d.coverage_end,d.last_complete_month
FROM ads_crm_seller_month d LEFT JOIN ads_crm_seller_month n
 ON d.as_of_date=n.as_of_date AND d.seller_id=n.seller_id
 AND n.purchase_month=CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)
 AND d.coverage_end=n.coverage_end AND d.last_complete_month=n.last_complete_month
WHERE d.active_flag=1
GROUP BY d.as_of_date,d.purchase_month,d.channel_code,d.coverage_end,d.last_complete_month;
