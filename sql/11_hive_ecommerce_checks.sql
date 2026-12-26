USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SHOW PARTITIONS ods_orders;
SHOW PARTITIONS ods_order_items;
DESCRIBE ods_orders;
DESCRIBE ods_order_items;
SELECT COUNT(*) AS rows_total,COUNT(DISTINCT order_id) AS distinct_ids,
       SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' THEN 1 ELSE 0 END) AS empty_id,
       SUM(CASE WHEN source_file IS NULL OR source_file='' THEN 1 ELSE 0 END) AS empty_source,
       SUM(CASE WHEN order_purchase_timestamp IS NULL OR TRIM(order_purchase_timestamp)='' THEN 1 ELSE 0 END) AS empty_purchase,
       SUM(CASE WHEN order_approved_at IS NULL OR TRIM(order_approved_at)='' THEN 1 ELSE 0 END) AS empty_approved,
       SUM(CASE WHEN order_delivered_customer_date IS NULL OR TRIM(order_delivered_customer_date)='' THEN 1 ELSE 0 END) AS empty_delivered
FROM ods_orders WHERE batch_id='${hivevar:batch_id}';
SELECT COUNT(*) AS rows_total,COUNT(DISTINCT CONCAT(order_id,':',order_item_id)) AS distinct_keys,
       SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR order_item_id IS NULL OR TRIM(order_item_id)='' THEN 1 ELSE 0 END) AS empty_key,
       SUM(CASE WHEN source_file IS NULL OR source_file='' THEN 1 ELSE 0 END) AS empty_source
FROM ods_order_items WHERE batch_id='${hivevar:batch_id}';
SELECT COUNT(*) AS orphan_items FROM
 (SELECT order_id FROM ods_order_items WHERE batch_id='${hivevar:batch_id}') i
 LEFT JOIN (SELECT order_id FROM ods_orders WHERE batch_id='${hivevar:batch_id}') o
 ON i.order_id=o.order_id WHERE o.order_id IS NULL;
SELECT DISTINCT source_file FROM ods_orders WHERE batch_id='${hivevar:batch_id}';
SELECT DISTINCT source_file FROM ods_order_items WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)=99441 AND COUNT(DISTINCT order_id)=99441
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR source_file IS NULL OR source_file='' THEN 1 ELSE 0 END)=0)
FROM ods_orders WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)=112650 AND COUNT(DISTINCT CONCAT(order_id,':',order_item_id))=112650
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR order_item_id IS NULL OR TRIM(order_item_id)=''
                   OR source_file IS NULL OR source_file='' THEN 1 ELSE 0 END)=0)
FROM ods_order_items WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)=0) FROM
 (SELECT order_id FROM ods_order_items WHERE batch_id='${hivevar:batch_id}') i
 LEFT JOIN (SELECT order_id FROM ods_orders WHERE batch_id='${hivevar:batch_id}') o
 ON i.order_id=o.order_id WHERE o.order_id IS NULL;
SELECT COUNT(*) AS differing_order_rows FROM
 (SELECT * FROM raw_orders WHERE batch_id='${hivevar:batch_id}') r
 LEFT JOIN (SELECT * FROM ods_orders WHERE batch_id='${hivevar:batch_id}') d ON r.order_id=d.order_id
 WHERE d.order_id IS NULL OR NOT (r.customer_id <=> d.customer_id) OR NOT (r.order_status <=> d.order_status)
 OR NOT (r.order_purchase_timestamp <=> d.order_purchase_timestamp) OR NOT (r.order_approved_at <=> d.order_approved_at)
 OR NOT (r.order_delivered_carrier_date <=> d.order_delivered_carrier_date)
 OR NOT (r.order_delivered_customer_date <=> d.order_delivered_customer_date)
 OR NOT (r.order_estimated_delivery_date <=> d.order_estimated_delivery_date);
SELECT COUNT(*) AS differing_item_rows FROM
 (SELECT * FROM raw_order_items WHERE batch_id='${hivevar:batch_id}') r
 LEFT JOIN (SELECT * FROM ods_order_items WHERE batch_id='${hivevar:batch_id}') d
 ON r.order_id=d.order_id AND r.order_item_id=d.order_item_id
 WHERE d.order_id IS NULL OR NOT (r.product_id <=> d.product_id) OR NOT (r.seller_id <=> d.seller_id)
 OR NOT (r.shipping_limit_date <=> d.shipping_limit_date) OR NOT (r.price <=> d.price)
 OR NOT (r.freight_value <=> d.freight_value);
