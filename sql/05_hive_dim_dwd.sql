-- Run with --hivevar batch_id=<one existing, validated ODS batch>.
-- Beeline must stop on the first error (do not use --force=true).
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

-- Quality gate before creating or overwriting downstream data.
SELECT ASSERT_TRUE(l.n > 0 AND d.n > 0 AND l.n = l.keys_ok AND l.n = l.keys_distinct
                   AND d.n = d.keys_ok AND d.n = d.keys_distinct
                   AND d.n = d.sellers_ok AND d.n = d.sellers_distinct
                   AND l.bad_dates = 0 AND d.bad_dates = 0 AND o.orphans = 0)
FROM
 (SELECT COUNT(*) n, COUNT(CASE WHEN mql_id IS NOT NULL AND TRIM(mql_id)<>'' THEN 1 END) keys_ok,
         COUNT(DISTINCT mql_id) keys_distinct,
         SUM(CASE WHEN CAST(first_contact_date AS DATE) IS NULL THEN 1 ELSE 0 END) bad_dates
  FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l
CROSS JOIN
 (SELECT COUNT(*) n, COUNT(CASE WHEN mql_id IS NOT NULL AND TRIM(mql_id)<>'' THEN 1 END) keys_ok,
         COUNT(DISTINCT mql_id) keys_distinct,
         COUNT(CASE WHEN seller_id IS NOT NULL AND TRIM(seller_id)<>'' THEN 1 END) sellers_ok,
         COUNT(DISTINCT seller_id) sellers_distinct,
         SUM(CASE WHEN CAST(won_date AS TIMESTAMP) IS NULL THEN 1 ELSE 0 END) bad_dates
  FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') d
CROSS JOIN
 (SELECT COUNT(*) orphans
  FROM (SELECT mql_id FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') d
  LEFT JOIN (SELECT mql_id FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l
  ON d.mql_id=l.mql_id WHERE l.mql_id IS NULL) o;

CREATE TABLE IF NOT EXISTS dim_channel (channel_code STRING, channel_name STRING) STORED AS ORC;
CREATE TABLE IF NOT EXISTS dwd_lead_conversion (
 mql_id STRING, first_contact_date DATE, channel_code STRING, landing_page_id STRING,
 seller_id STRING, sdr_id STRING, sr_id STRING, business_segment STRING,
 won_at TIMESTAMP, cycle_days INT
) STORED AS ORC;

INSERT OVERWRITE TABLE dim_channel
SELECT channel_code, CASE WHEN channel_code='unknown' THEN '未知' ELSE channel_code END
FROM (SELECT DISTINCT CASE WHEN origin IS NULL OR TRIM(origin)='' THEN 'unknown'
                           ELSE TRIM(origin) END AS channel_code
      FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') c;

INSERT OVERWRITE TABLE dwd_lead_conversion
SELECT l.mql_id, CAST(l.first_contact_date AS DATE),
       CASE WHEN l.origin IS NULL OR TRIM(l.origin)='' THEN 'unknown' ELSE TRIM(l.origin) END,
       l.landing_page_id, d.seller_id, d.sdr_id, d.sr_id, d.business_segment,
       CAST(d.won_date AS TIMESTAMP),
       CASE WHEN DATEDIFF(CAST(d.won_date AS DATE), CAST(l.first_contact_date AS DATE)) >= 0
            THEN DATEDIFF(CAST(d.won_date AS DATE), CAST(l.first_contact_date AS DATE)) ELSE NULL END
FROM (SELECT * FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l
LEFT JOIN (SELECT * FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') d
ON l.mql_id=d.mql_id;
