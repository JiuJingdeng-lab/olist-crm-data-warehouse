USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

DESCRIBE dim_channel;
DESCRIBE dwd_lead_conversion;
SELECT COUNT(*) AS channels, COUNT(DISTINCT channel_code) AS distinct_channels,
       SUM(CASE WHEN channel_code IS NULL OR TRIM(channel_code)='' THEN 1 ELSE 0 END) AS empty_codes
FROM dim_channel;
SELECT channel_code, channel_name FROM dim_channel ORDER BY channel_code;
SELECT COUNT(*) AS leads, COUNT(DISTINCT mql_id) AS distinct_mql,
       SUM(CASE WHEN mql_id IS NULL OR TRIM(mql_id)='' THEN 1 ELSE 0 END) AS empty_mql,
       SUM(CASE WHEN seller_id IS NOT NULL THEN 1 ELSE 0 END) AS signed_rows,
       SUM(CASE WHEN seller_id IS NULL THEN 1 ELSE 0 END) AS unsigned_rows,
       SUM(CASE WHEN channel_code='unknown' THEN 1 ELSE 0 END) AS unknown_channel,
       SUM(CASE WHEN first_contact_date IS NULL THEN 1 ELSE 0 END) AS bad_contact_dates,
       SUM(CASE WHEN seller_id IS NOT NULL AND won_at IS NULL THEN 1 ELSE 0 END) AS bad_won_dates
FROM dwd_lead_conversion;
SELECT COUNT(*) AS missing_channel_rows FROM dwd_lead_conversion d
LEFT JOIN dim_channel c ON d.channel_code=c.channel_code WHERE c.channel_code IS NULL;
SELECT COUNT(*) AS differing_rows
FROM (SELECT * FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l
LEFT JOIN (SELECT * FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') s ON l.mql_id=s.mql_id
LEFT JOIN dwd_lead_conversion d ON l.mql_id=d.mql_id
WHERE d.mql_id IS NULL OR NOT (d.first_contact_date <=> CAST(l.first_contact_date AS DATE))
   OR NOT (d.channel_code <=> CASE WHEN l.origin IS NULL OR TRIM(l.origin)='' THEN 'unknown' ELSE TRIM(l.origin) END)
   OR NOT (d.landing_page_id <=> l.landing_page_id) OR NOT (d.seller_id <=> s.seller_id)
   OR NOT (d.sdr_id <=> s.sdr_id) OR NOT (d.sr_id <=> s.sr_id)
   OR NOT (d.business_segment <=> s.business_segment) OR NOT (d.won_at <=> CAST(s.won_date AS TIMESTAMP));
SELECT SUM(CASE WHEN origin IS NULL OR TRIM(origin)='' THEN 1 ELSE 0 END) AS blank_origin,
       SUM(CASE WHEN TRIM(origin)='unknown' THEN 1 ELSE 0 END) AS literal_unknown
FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}';
SELECT COUNT(*) AS negative_cycles
FROM dwd_lead_conversion WHERE won_at IS NOT NULL AND DATEDIFF(CAST(won_at AS DATE), first_contact_date)<0;
SELECT COUNT(*) AS incorrect_cycle_values
FROM dwd_lead_conversion
WHERE (won_at IS NULL AND cycle_days IS NOT NULL)
   OR (won_at IS NOT NULL AND DATEDIFF(CAST(won_at AS DATE), first_contact_date)<0 AND cycle_days IS NOT NULL)
   OR (won_at IS NOT NULL AND DATEDIFF(CAST(won_at AS DATE), first_contact_date)>=0
       AND (cycle_days IS NULL OR cycle_days<>DATEDIFF(CAST(won_at AS DATE), first_contact_date)));
SELECT COUNT(*) AS march_organic_leads,
       SUM(CASE WHEN won_at IS NOT NULL THEN 1 ELSE 0 END) AS eventually_signed,
       SUM(CASE WHEN won_at >= CAST('2018-03-01 00:00:00' AS TIMESTAMP)
                 AND won_at < CAST('2018-04-01 00:00:00' AS TIMESTAMP) THEN 1 ELSE 0 END) AS same_month_signed
FROM dwd_lead_conversion WHERE first_contact_date >= DATE '2018-03-01'
AND first_contact_date < DATE '2018-04-01' AND channel_code='organic_search';
