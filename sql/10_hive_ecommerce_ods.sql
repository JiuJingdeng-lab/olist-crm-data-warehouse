-- --hivevar batch_id=<one complete transaction DataX batch>
-- This snapshot expects the Olist sample counts checked in MySQL.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;

CREATE EXTERNAL TABLE IF NOT EXISTS raw_orders (
 order_id STRING, customer_id STRING, order_status STRING, order_purchase_timestamp STRING,
 order_approved_at STRING, order_delivered_carrier_date STRING, order_delivered_customer_date STRING,
 order_estimated_delivery_date STRING
) PARTITIONED BY (batch_id STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '\t' STORED AS TEXTFILE;
CREATE EXTERNAL TABLE IF NOT EXISTS raw_order_items (
 order_id STRING, order_item_id STRING, product_id STRING, seller_id STRING,
 shipping_limit_date STRING, price STRING, freight_value STRING
) PARTITIONED BY (batch_id STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '\t' STORED AS TEXTFILE;

ALTER TABLE raw_orders ADD IF NOT EXISTS PARTITION (batch_id='${hivevar:batch_id}')
 LOCATION 'hdfs://namenode:8020/olist/ods/${hivevar:batch_id}/orders';
ALTER TABLE raw_order_items ADD IF NOT EXISTS PARTITION (batch_id='${hivevar:batch_id}')
 LOCATION 'hdfs://namenode:8020/olist/ods/${hivevar:batch_id}/order_items';

-- Reject a missing/incomplete batch before replacing ODS partitions.
SELECT ASSERT_TRUE(COUNT(*)=99441 AND COUNT(DISTINCT order_id)=99441
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' THEN 1 ELSE 0 END)=0)
FROM raw_orders WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)=112650 AND COUNT(DISTINCT CONCAT(order_id,':',order_item_id))=112650
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR order_item_id IS NULL OR TRIM(order_item_id)='' THEN 1 ELSE 0 END)=0)
FROM raw_order_items WHERE batch_id='${hivevar:batch_id}';

CREATE TABLE IF NOT EXISTS ods_orders (
 order_id STRING, customer_id STRING, order_status STRING, order_purchase_timestamp STRING,
 order_approved_at STRING, order_delivered_carrier_date STRING, order_delivered_customer_date STRING,
 order_estimated_delivery_date STRING, source_file STRING
) PARTITIONED BY (batch_id STRING) STORED AS ORC;
CREATE TABLE IF NOT EXISTS ods_order_items (
 order_id STRING, order_item_id STRING, product_id STRING, seller_id STRING,
 shipping_limit_date STRING, price STRING, freight_value STRING, source_file STRING
) PARTITIONED BY (batch_id STRING) STORED AS ORC;

INSERT OVERWRITE TABLE ods_orders PARTITION (batch_id='${hivevar:batch_id}')
SELECT order_id, customer_id, order_status, order_purchase_timestamp, order_approved_at,
       order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date, INPUT__FILE__NAME
FROM raw_orders WHERE batch_id='${hivevar:batch_id}';
INSERT OVERWRITE TABLE ods_order_items PARTITION (batch_id='${hivevar:batch_id}')
SELECT order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value, INPUT__FILE__NAME
FROM raw_order_items WHERE batch_id='${hivevar:batch_id}';
