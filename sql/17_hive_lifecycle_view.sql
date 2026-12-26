USE olist_crm;
-- Next-month retention is unknown when the next month is not complete.
CREATE VIEW IF NOT EXISTS ads_lifecycle_month AS
SELECT d.as_of_date,d.purchase_month,
       SUM(CASE WHEN d.active_flag=1 THEN 1 ELSE 0 END) AS active_seller_cnt,
       CASE WHEN CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)<=d.last_complete_month
            THEN SUM(CASE WHEN d.active_flag=1 AND n.active_flag=1 THEN 1 ELSE 0 END)
            ELSE CAST(NULL AS BIGINT) END AS retained_cnt,
       CASE WHEN CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)>d.last_complete_month
                 OR SUM(CASE WHEN d.active_flag=1 THEN 1 ELSE 0 END)=0 THEN CAST(NULL AS DOUBLE)
            ELSE CAST(SUM(CASE WHEN d.active_flag=1 AND n.active_flag=1 THEN 1 ELSE 0 END) AS DOUBLE)
                 / CAST(SUM(CASE WHEN d.active_flag=1 THEN 1 ELSE 0 END) AS DOUBLE) END AS retention_rate,
       d.coverage_end,d.last_complete_month
FROM dws_seller_month d LEFT JOIN dws_seller_month n
 ON d.as_of_date=n.as_of_date AND d.seller_id=n.seller_id
 AND n.purchase_month=CAST(ADD_MONTHS(d.purchase_month,1) AS DATE)
 AND d.coverage_end=n.coverage_end AND d.last_complete_month=n.last_complete_month
GROUP BY d.as_of_date,d.purchase_month,d.coverage_end,d.last_complete_month;
