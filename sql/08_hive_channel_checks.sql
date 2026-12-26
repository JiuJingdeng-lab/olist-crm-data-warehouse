-- Acceptance checks for the two example snapshots created by 07_hive_channel.sql.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

SELECT ASSERT_TRUE(COUNT(*)=2 AND SUM(CASE WHEN as_of_date=DATE '2018-03-31'
  AND lead_cnt=340 AND won_lead_cnt=26 AND same_month_won_cnt=26 THEN 1
  WHEN as_of_date=DATE '2018-12-31' AND lead_cnt=340 AND won_lead_cnt=52
  AND same_month_won_cnt=26 THEN 1 ELSE 0 END)=2)
FROM ads_channel_conversion_month WHERE as_of_date IN (DATE '2018-03-31', DATE '2018-12-31')
AND contact_month=DATE '2018-03-01' AND channel_code='organic_search';

SELECT ASSERT_TRUE(COUNT(*)=1 AND MAX(leads)=8000 AND MAX(wins)=842)
FROM (SELECT as_of_date, SUM(lead_cnt) leads, SUM(won_lead_cnt) wins
      FROM dws_channel_cohort_month WHERE as_of_date=DATE '2018-12-31' GROUP BY as_of_date) t;

SELECT ASSERT_TRUE(COUNT(*)=0) FROM (
 SELECT as_of_date, contact_month, channel_code, COUNT(*) n
 FROM dws_channel_cohort_month WHERE as_of_date IN (DATE '2018-03-31', DATE '2018-12-31')
 GROUP BY as_of_date,contact_month,channel_code HAVING COUNT(*)<>1) t;
SELECT ASSERT_TRUE(COUNT(*)=0) FROM dws_channel_cohort_month
WHERE as_of_date IN (DATE '2018-03-31', DATE '2018-12-31')
AND (lead_cnt<=0 OR won_lead_cnt>lead_cnt OR same_month_won_cnt>won_lead_cnt
     OR contact_month IS NULL OR channel_code IS NULL);
SELECT ASSERT_TRUE(COUNT(*)=0) FROM ads_channel_conversion_month
WHERE as_of_date IN (DATE '2018-03-31', DATE '2018-12-31') AND channel_name IS NULL;
SELECT ASSERT_TRUE(COUNT(*)=0) FROM ads_channel_conversion_month
WHERE as_of_date IN (DATE '2018-03-31', DATE '2018-12-31') AND
 (ABS(conversion_rate-CAST(won_lead_cnt AS DOUBLE)/lead_cnt)>0.000000001
 OR ABS(same_month_rate-CAST(same_month_won_cnt AS DOUBLE)/lead_cnt)>0.000000001);
-- Midnight boundary: the cutoff day is inclusive, the next day is not.
SELECT ASSERT_TRUE(CAST('2018-03-31 23:59:59' AS TIMESTAMP)<CAST(DATE_ADD(DATE '2018-03-31',1) AS TIMESTAMP)
 AND NOT (CAST('2018-04-01 00:00:00' AS TIMESTAMP)<CAST(DATE_ADD(DATE '2018-03-31',1) AS TIMESTAMP)));

-- Compare each snapshot with a separate aggregation directly over the DWD.
WITH dates AS (SELECT DATE '2018-03-31' AS dt UNION ALL SELECT DATE '2018-12-31'),
expected AS (
 SELECT x.dt, CAST(CONCAT(SUBSTR(CAST(d.first_contact_date AS STRING),1,7),'-01') AS DATE) contact_month, d.channel_code,
        COUNT(*) leads,
        SUM(CASE WHEN d.won_at < CAST(DATE_ADD(x.dt,1) AS TIMESTAMP) THEN 1 ELSE 0 END) wins,
        SUM(CASE WHEN d.won_at < CAST(DATE_ADD(x.dt,1) AS TIMESTAMP)
          AND SUBSTR(CAST(d.won_at AS STRING),1,7)=SUBSTR(CAST(d.first_contact_date AS STRING),1,7) THEN 1 ELSE 0 END) same_month
 FROM dwd_lead_conversion d CROSS JOIN dates x WHERE d.first_contact_date<=x.dt
 GROUP BY x.dt, SUBSTR(CAST(d.first_contact_date AS STRING),1,7), d.channel_code),
actual AS (SELECT * FROM dws_channel_cohort_month WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31'))
SELECT ASSERT_TRUE(COUNT(*)=0) FROM expected e FULL OUTER JOIN actual a
ON e.dt=a.as_of_date AND e.contact_month=a.contact_month AND e.channel_code=a.channel_code
WHERE e.dt IS NULL OR a.as_of_date IS NULL OR e.leads<>a.lead_cnt OR e.wins<>a.won_lead_cnt
   OR e.same_month<>a.same_month_won_cnt;

SELECT as_of_date,contact_month,channel_code,lead_cnt,won_lead_cnt,same_month_won_cnt,
       ROUND(conversion_rate*100,2) conversion_pct,ROUND(same_month_rate*100,2) same_month_pct
FROM ads_channel_conversion_month WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31')
AND contact_month=DATE '2018-03-01' AND channel_code='organic_search' ORDER BY as_of_date;
SELECT as_of_date,SUM(lead_cnt) leads,SUM(won_lead_cnt) wins FROM dws_channel_cohort_month
WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31') GROUP BY as_of_date ORDER BY as_of_date;
