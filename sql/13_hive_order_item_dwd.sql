-- --hivevar batch_id=<one validated transaction ODS batch>.
-- Full refresh of current transaction detail. Stop on any quality-gate failure.
USE olist_crm;
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT order_id)
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR order_status IS NULL OR TRIM(order_status)=''
                   OR CAST(order_purchase_timestamp AS TIMESTAMP) IS NULL
                   OR (NULLIF(TRIM(order_delivered_customer_date),'') IS NOT NULL
                       AND CAST(order_delivered_customer_date AS TIMESTAMP) IS NULL)
              THEN 1 ELSE 0 END)=0)
FROM ods_orders WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)>0 AND COUNT(*)=COUNT(DISTINCT CONCAT(order_id,':',order_item_id))
 AND SUM(CASE WHEN order_id IS NULL OR TRIM(order_id)='' OR CAST(order_item_id AS INT) IS NULL
                   OR CAST(order_item_id AS INT)<=0 OR product_id IS NULL OR TRIM(product_id)=''
                   OR seller_id IS NULL OR TRIM(seller_id)='' OR CAST(price AS DECIMAL(18,2)) IS NULL
                   OR CAST(freight_value AS DECIMAL(18,2)) IS NULL OR CAST(price AS DECIMAL(18,2))<0
                   OR CAST(freight_value AS DECIMAL(18,2))<0 THEN 1 ELSE 0 END)=0)
FROM ods_order_items WHERE batch_id='${hivevar:batch_id}';
SELECT ASSERT_TRUE(COUNT(*)=0)
FROM (SELECT order_id FROM ods_order_items WHERE batch_id='${hivevar:batch_id}') i
LEFT JOIN (SELECT order_id FROM ods_orders WHERE batch_id='${hivevar:batch_id}') o
ON i.order_id=o.order_id WHERE o.order_id IS NULL;

CREATE TABLE IF NOT EXISTS dwd_order_item (
 order_id STRING, order_item_id INT, product_id STRING, seller_id STRING,
 price DECIMAL(18,2), freight_value DECIMAL(18,2), order_status STRING,
 order_purchase_timestamp TIMESTAMP, order_delivered_customer_date TIMESTAMP
) STORED AS ORC;

INSERT OVERWRITE TABLE dwd_order_item
SELECT i.order_id, CAST(i.order_item_id AS INT), i.product_id, i.seller_id,
       CAST(i.price AS DECIMAL(18,2)), CAST(i.freight_value AS DECIMAL(18,2)), o.order_status,
       CAST(o.order_purchase_timestamp AS TIMESTAMP), CAST(NULLIF(TRIM(o.order_delivered_customer_date),'') AS TIMESTAMP)
FROM (SELECT * FROM ods_order_items WHERE batch_id='${hivevar:batch_id}') i
LEFT JOIN (SELECT * FROM ods_orders WHERE batch_id='${hivevar:batch_id}') o
ON i.order_id=o.order_id;
