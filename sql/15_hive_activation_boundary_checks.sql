USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(CAST('2018-01-01 12:00:00' AS TIMESTAMP) + INTERVAL '30' DAY = CAST('2018-01-31 12:00:00' AS TIMESTAMP));
SELECT ASSERT_TRUE(CAST('2018-01-31 11:59:59' AS TIMESTAMP) < CAST('2018-01-01 12:00:00' AS TIMESTAMP) + INTERVAL '30' DAY AND NOT (CAST('2018-01-31 12:00:00' AS TIMESTAMP) < CAST('2018-01-01 12:00:00' AS TIMESTAMP) + INTERVAL '30' DAY));
SELECT ASSERT_TRUE(COUNT(*)=0) FROM ads_activation_month
WHERE channel_name IS NULL OR signed_seller_cnt<>eligible_30d_cnt+short_window_cnt
   OR activated_30d_cnt>eligible_30d_cnt OR (eligible_30d_cnt=0 AND activation_30d_rate IS NOT NULL);
SELECT as_of_date, SUM(CASE WHEN eligible_30d_cnt=0 THEN 1 ELSE 0 END) zero_denominator_groups, SUM(CASE WHEN eligible_30d_cnt=0 AND activation_30d_rate IS NOT NULL THEN 1 ELSE 0 END) invalid_rates, SUM(signed_seller_cnt) signed_sellers, SUM(eligible_30d_cnt) eligible_sellers, SUM(activated_30d_cnt) activated FROM ads_activation_month GROUP BY as_of_date ORDER BY as_of_date;
