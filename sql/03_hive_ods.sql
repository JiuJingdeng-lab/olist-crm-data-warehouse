-- Run with --hivevar batch_id=<existing batch>. Never move the raw files.
-- DataX emits empty fields for missing values in this batch; preserve them as strings.
CREATE DATABASE IF NOT EXISTS olist_crm;
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

CREATE EXTERNAL TABLE IF NOT EXISTS raw_marketing_qualified_leads (
  mql_id STRING, first_contact_date STRING, landing_page_id STRING, origin STRING
)
PARTITIONED BY (batch_id STRING)
ROW FORMAT DELIMITED FIELDS TERMINATED BY '\t'
STORED AS TEXTFILE;

CREATE EXTERNAL TABLE IF NOT EXISTS raw_closed_deals (
  mql_id STRING, seller_id STRING, sdr_id STRING, sr_id STRING, won_date STRING,
  business_segment STRING, lead_type STRING, lead_behaviour_profile STRING,
  has_company STRING, has_gtin STRING, average_stock STRING, business_type STRING,
  declared_product_catalog_size STRING, declared_monthly_revenue STRING
)
PARTITIONED BY (batch_id STRING)
ROW FORMAT DELIMITED FIELDS TERMINATED BY '\t'
STORED AS TEXTFILE;

ALTER TABLE raw_marketing_qualified_leads ADD IF NOT EXISTS PARTITION (batch_id='${hivevar:batch_id}')
LOCATION 'hdfs://namenode:8020/olist/ods/${hivevar:batch_id}/marketing_qualified_leads';
ALTER TABLE raw_closed_deals ADD IF NOT EXISTS PARTITION (batch_id='${hivevar:batch_id}')
LOCATION 'hdfs://namenode:8020/olist/ods/${hivevar:batch_id}/closed_deals';

CREATE TABLE IF NOT EXISTS ods_marketing_qualified_leads (
  mql_id STRING, first_contact_date STRING, landing_page_id STRING, origin STRING, source_file STRING
)
PARTITIONED BY (batch_id STRING) STORED AS ORC;

CREATE TABLE IF NOT EXISTS ods_closed_deals (
  mql_id STRING, seller_id STRING, sdr_id STRING, sr_id STRING, won_date STRING,
  business_segment STRING, lead_type STRING, lead_behaviour_profile STRING,
  has_company STRING, has_gtin STRING, average_stock STRING, business_type STRING,
  declared_product_catalog_size STRING, declared_monthly_revenue STRING, source_file STRING
)
PARTITIONED BY (batch_id STRING) STORED AS ORC;

-- Only the explicitly named batch is replaced; other partitions are untouched.
INSERT OVERWRITE TABLE ods_marketing_qualified_leads PARTITION (batch_id='${hivevar:batch_id}')
SELECT mql_id, first_contact_date, landing_page_id, origin, INPUT__FILE__NAME
FROM raw_marketing_qualified_leads WHERE batch_id='${hivevar:batch_id}';

INSERT OVERWRITE TABLE ods_closed_deals PARTITION (batch_id='${hivevar:batch_id}')
SELECT mql_id, seller_id, sdr_id, sr_id, won_date, business_segment, lead_type,
       lead_behaviour_profile, has_company, has_gtin, average_stock, business_type,
       declared_product_catalog_size, declared_monthly_revenue, INPUT__FILE__NAME
FROM raw_closed_deals WHERE batch_id='${hivevar:batch_id}';
