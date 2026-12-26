USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

SHOW PARTITIONS ods_marketing_qualified_leads;
SHOW PARTITIONS ods_closed_deals;
DESCRIBE ods_marketing_qualified_leads;
DESCRIBE ods_closed_deals;

SELECT 'leads' AS dataset, COUNT(*) AS rows_total,
       SUM(CASE WHEN mql_id IS NULL OR TRIM(mql_id)='' THEN 1 ELSE 0 END) AS empty_mql,
       COUNT(DISTINCT mql_id) AS distinct_mql,
       SUM(CASE WHEN source_file IS NULL OR source_file='' THEN 1 ELSE 0 END) AS empty_source,
       SUM(CASE WHEN origin IS NULL OR TRIM(origin)='' THEN 1 ELSE 0 END) AS empty_origin
FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}';

SELECT 'deals' AS dataset, COUNT(*) AS rows_total,
       SUM(CASE WHEN mql_id IS NULL OR TRIM(mql_id)='' THEN 1 ELSE 0 END) AS empty_mql,
       COUNT(DISTINCT mql_id) AS distinct_mql,
       SUM(CASE WHEN seller_id IS NULL OR TRIM(seller_id)='' THEN 1 ELSE 0 END) AS empty_seller,
       COUNT(DISTINCT seller_id) AS distinct_seller,
       SUM(CASE WHEN source_file IS NULL OR source_file='' THEN 1 ELSE 0 END) AS empty_source
FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}';

SELECT COUNT(*) AS joined_rows,
       SUM(CASE WHEN d.mql_id IS NULL THEN 1 ELSE 0 END) AS unmatched_leads
FROM (SELECT * FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l
LEFT JOIN (SELECT * FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') d ON l.mql_id=d.mql_id;

SELECT COUNT(*) AS orphan_deals
FROM (SELECT * FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}') d
LEFT JOIN (SELECT * FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}') l ON d.mql_id=l.mql_id
WHERE l.mql_id IS NULL;

SELECT DISTINCT source_file FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}';
SELECT DISTINCT source_file FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}';

SELECT SUM(CASE WHEN mql_id IS NULL OR TRIM(mql_id)='' THEN 1 ELSE 0 END) AS mql_id_empty,
       SUM(CASE WHEN first_contact_date IS NULL OR TRIM(first_contact_date)='' THEN 1 ELSE 0 END) AS first_contact_date_empty,
       SUM(CASE WHEN landing_page_id IS NULL OR TRIM(landing_page_id)='' THEN 1 ELSE 0 END) AS landing_page_id_empty,
       SUM(CASE WHEN origin IS NULL OR TRIM(origin)='' THEN 1 ELSE 0 END) AS origin_empty
FROM ods_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}';

SELECT SUM(CASE WHEN mql_id IS NULL OR TRIM(mql_id)='' THEN 1 ELSE 0 END) AS mql_id_empty,
       SUM(CASE WHEN seller_id IS NULL OR TRIM(seller_id)='' THEN 1 ELSE 0 END) AS seller_id_empty,
       SUM(CASE WHEN sdr_id IS NULL OR TRIM(sdr_id)='' THEN 1 ELSE 0 END) AS sdr_id_empty,
       SUM(CASE WHEN sr_id IS NULL OR TRIM(sr_id)='' THEN 1 ELSE 0 END) AS sr_id_empty,
       SUM(CASE WHEN won_date IS NULL OR TRIM(won_date)='' THEN 1 ELSE 0 END) AS won_date_empty,
       SUM(CASE WHEN business_segment IS NULL OR TRIM(business_segment)='' THEN 1 ELSE 0 END) AS business_segment_empty,
       SUM(CASE WHEN lead_type IS NULL OR TRIM(lead_type)='' THEN 1 ELSE 0 END) AS lead_type_empty,
       SUM(CASE WHEN lead_behaviour_profile IS NULL OR TRIM(lead_behaviour_profile)='' THEN 1 ELSE 0 END) AS lead_behaviour_profile_empty,
       SUM(CASE WHEN has_company IS NULL OR TRIM(has_company)='' THEN 1 ELSE 0 END) AS has_company_empty,
       SUM(CASE WHEN has_gtin IS NULL OR TRIM(has_gtin)='' THEN 1 ELSE 0 END) AS has_gtin_empty,
       SUM(CASE WHEN average_stock IS NULL OR TRIM(average_stock)='' THEN 1 ELSE 0 END) AS average_stock_empty,
       SUM(CASE WHEN business_type IS NULL OR TRIM(business_type)='' THEN 1 ELSE 0 END) AS business_type_empty,
       SUM(CASE WHEN declared_product_catalog_size IS NULL OR TRIM(declared_product_catalog_size)='' THEN 1 ELSE 0 END) AS declared_product_catalog_size_empty,
       SUM(CASE WHEN declared_monthly_revenue IS NULL OR TRIM(declared_monthly_revenue)='' THEN 1 ELSE 0 END) AS declared_monthly_revenue_empty
FROM ods_closed_deals WHERE batch_id='${hivevar:batch_id}';
