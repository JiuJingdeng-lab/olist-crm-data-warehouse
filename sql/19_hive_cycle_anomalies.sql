-- Report, do not modify, source records whose signing precedes initial contact.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
CREATE VIEW IF NOT EXISTS ads_lead_cycle_anomalies AS
SELECT mql_id,seller_id,first_contact_date,won_at,
       DATEDIFF(CAST(won_at AS DATE),first_contact_date) AS signed_cycle_days,
       'signing_before_first_contact' AS anomaly_type
FROM dwd_lead_conversion
WHERE won_at IS NOT NULL AND first_contact_date IS NOT NULL
  AND DATEDIFF(CAST(won_at AS DATE),first_contact_date)<0;
