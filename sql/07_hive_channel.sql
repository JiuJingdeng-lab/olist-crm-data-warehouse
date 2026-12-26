-- Use --hivevar as_of_date=YYYY-MM-DD. Run without --force=true.
-- One run replaces only that date's snapshot; it uses the current DWD and DIM.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

SELECT ASSERT_TRUE(CAST('${hivevar:as_of_date}' AS DATE) IS NOT NULL
 AND CAST(CAST('${hivevar:as_of_date}' AS DATE) AS STRING)='${hivevar:as_of_date}');
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT mql_id)
 AND COUNT(*)=COUNT(first_contact_date) AND COUNT(*)=COUNT(channel_code))
FROM dwd_lead_conversion;
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT channel_code)
 AND COUNT(*)=COUNT(channel_code) AND COUNT(*)=COUNT(channel_name)) FROM dim_channel;
SELECT ASSERT_TRUE(COUNT(*)=0) FROM dwd_lead_conversion d LEFT JOIN dim_channel c
 ON d.channel_code=c.channel_code WHERE c.channel_code IS NULL;

CREATE TABLE IF NOT EXISTS dws_channel_cohort_month (
 contact_month DATE, channel_code STRING, lead_cnt BIGINT, won_lead_cnt BIGINT,
 same_month_won_cnt BIGINT
) PARTITIONED BY (as_of_date DATE) STORED AS ORC;

INSERT OVERWRITE TABLE dws_channel_cohort_month PARTITION (as_of_date='${hivevar:as_of_date}')
SELECT CAST(CONCAT(SUBSTR(CAST(first_contact_date AS STRING),1,7),'-01') AS DATE) AS contact_month, channel_code,
       COUNT(*) AS lead_cnt,
       SUM(CASE WHEN won_at < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
                THEN 1 ELSE 0 END) AS won_lead_cnt,
       SUM(CASE WHEN won_at < CAST(DATE_ADD(CAST('${hivevar:as_of_date}' AS DATE),1) AS TIMESTAMP)
                 AND SUBSTR(CAST(won_at AS STRING),1,7)=SUBSTR(CAST(first_contact_date AS STRING),1,7)
                THEN 1 ELSE 0 END) AS same_month_won_cnt
FROM dwd_lead_conversion WHERE first_contact_date <= CAST('${hivevar:as_of_date}' AS DATE)
GROUP BY SUBSTR(CAST(first_contact_date AS STRING),1,7),channel_code;

CREATE VIEW IF NOT EXISTS ads_channel_conversion_month AS
SELECT d.as_of_date, d.contact_month, d.channel_code, c.channel_name,
       d.lead_cnt, d.won_lead_cnt, d.same_month_won_cnt,
       CASE WHEN d.lead_cnt=0 THEN CAST(NULL AS DOUBLE)
            ELSE CAST(d.won_lead_cnt AS DOUBLE)/CAST(d.lead_cnt AS DOUBLE) END AS conversion_rate,
       CASE WHEN d.lead_cnt=0 THEN CAST(NULL AS DOUBLE)
            ELSE CAST(d.same_month_won_cnt AS DOUBLE)/CAST(d.lead_cnt AS DOUBLE) END AS same_month_rate
FROM dws_channel_cohort_month d LEFT JOIN dim_channel c ON d.channel_code=c.channel_code;
