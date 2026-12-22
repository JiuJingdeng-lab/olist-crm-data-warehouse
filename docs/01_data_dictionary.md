# 商家 CRM 数据字典
类型为建议入仓类型，原始字段按文本读取，仅空字符串计为空。保留编号和邮编的前导零。

## marketing_qualified_leads
每行代表一条营销线索记录。共 8,000 行。来源为 marketing/archive/olist_marketing_qualified_leads_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|mql_id|线索编号|TEXT|0|0.00%|
|first_contact_date|首次接触日期|DATE|0|0.00%|
|landing_page_id|落地页编号|TEXT|0|0.00%|
|origin|渠道|TEXT|60|0.75%|

## closed_deals
每行代表一条签约线索记录。共 842 行。来源为 marketing/archive/olist_closed_deals_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|mql_id|线索编号|TEXT|0|0.00%|
|seller_id|商家编号|TEXT|0|0.00%|
|sdr_id|销售开发人员编号|TEXT|0|0.00%|
|sr_id|销售代表编号|TEXT|0|0.00%|
|won_date|签约时间|DATETIME|0|0.00%|
|business_segment|行业细分|TEXT|1|0.12%|
|lead_type|线索类型|TEXT|6|0.71%|
|lead_behaviour_profile|行为画像|TEXT|177|21.02%|
|has_company|是否有公司|TEXT|779|92.52%|
|has_gtin|是否有全球贸易项目代码|TEXT|778|92.40%|
|average_stock|平均库存档位|TEXT|776|92.16%|
|business_type|业务类型|TEXT|10|1.19%|
|declared_product_catalog_size|自报商品目录规模|DECIMAL|773|91.81%|
|declared_monthly_revenue|自报月收入|DECIMAL|0|0.00%|

## sellers
每行代表一条商家记录。共 3,095 行。来源为 ecommerce/archive (1)/olist_sellers_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|seller_id|商家编号|TEXT|0|0.00%|
|seller_zip_code_prefix|邮编前缀|TEXT|0|0.00%|
|seller_city|城市|TEXT|0|0.00%|
|seller_state|州|TEXT|0|0.00%|

## orders
每行代表一条订单记录。共 99,441 行。来源为 ecommerce/archive (1)/olist_orders_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|order_id|订单编号|TEXT|0|0.00%|
|customer_id|订单客户编号|TEXT|0|0.00%|
|order_status|订单状态|TEXT|0|0.00%|
|order_purchase_timestamp|下单时间|DATETIME|0|0.00%|
|order_approved_at|审核时间|DATETIME|160|0.16%|
|order_delivered_carrier_date|交承运商时间|DATETIME|1783|1.79%|
|order_delivered_customer_date|送达时间|DATETIME|2965|2.98%|
|order_estimated_delivery_date|预计送达时间|DATETIME|0|0.00%|

## order_items
每行代表一条订单明细记录。共 112,650 行。来源为 ecommerce/archive (1)/olist_order_items_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|order_id|订单编号|TEXT|0|0.00%|
|order_item_id|单内明细序号|INT|0|0.00%|
|product_id|商品编号|TEXT|0|0.00%|
|seller_id|商家编号|TEXT|0|0.00%|
|shipping_limit_date|发货截止时间|DATETIME|0|0.00%|
|price|商品金额|DECIMAL|0|0.00%|
|freight_value|运费|DECIMAL|0|0.00%|

## order_payments
每行代表一条支付记录记录。共 103,886 行。来源为 ecommerce/archive (1)/olist_order_payments_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|order_id|订单编号|TEXT|0|0.00%|
|payment_sequential|单内支付序号|INT|0|0.00%|
|payment_type|支付方式|TEXT|0|0.00%|
|payment_installments|分期数|INT|0|0.00%|
|payment_value|支付金额|DECIMAL|0|0.00%|

## order_reviews
每行代表一条订单评价记录。共 99,224 行。来源为 ecommerce/archive (1)/olist_order_reviews_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|review_id|评价编号|TEXT|0|0.00%|
|order_id|订单编号|TEXT|0|0.00%|
|review_score|评分|INT|0|0.00%|
|review_comment_title|标题|TEXT|87656|88.34%|
|review_comment_message|正文|TEXT|58247|58.70%|
|review_creation_date|评价创建时间|DATETIME|0|0.00%|
|review_answer_timestamp|回复时间|DATETIME|0|0.00%|

## customers
每行代表一条订单客户记录记录。共 99,441 行。来源为 ecommerce/archive (1)/olist_customers_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|customer_id|订单客户编号|TEXT|0|0.00%|
|customer_unique_id|跨订单消费者编号|TEXT|0|0.00%|
|customer_zip_code_prefix|邮编前缀|TEXT|0|0.00%|
|customer_city|城市|TEXT|0|0.00%|
|customer_state|州|TEXT|0|0.00%|

## products
每行代表一条商品记录。共 32,951 行。来源为 ecommerce/archive (1)/olist_products_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|product_id|商品编号|TEXT|0|0.00%|
|product_category_name|葡语品类|TEXT|610|1.85%|
|product_name_lenght|商品名长度|INT|610|1.85%|
|product_description_lenght|描述长度|INT|610|1.85%|
|product_photos_qty|图片数|INT|610|1.85%|
|product_weight_g|重量克|INT|2|0.01%|
|product_length_cm|长厘米|INT|2|0.01%|
|product_height_cm|高厘米|INT|2|0.01%|
|product_width_cm|宽厘米|INT|2|0.01%|

## product_category_name_translation
每行代表一条品类翻译记录。共 71 行。来源为 ecommerce/archive (1)/product_category_name_translation.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|product_category_name|葡语品类|TEXT|0|0.00%|
|product_category_name_english|英文品类|TEXT|0|0.00%|

## geolocation
每行代表一条邮编坐标采样点记录。共 1,000,163 行。来源为 ecommerce/archive (1)/olist_geolocation_dataset.csv。

|字段|含义|建议类型|空值数|空值率|
|---|---|---|---:|---:|
|geolocation_zip_code_prefix|邮编前缀|TEXT|0|0.00%|
|geolocation_lat|纬度|DECIMAL|0|0.00%|
|geolocation_lng|经度|DECIMAL|0|0.00%|
|geolocation_city|城市|TEXT|0|0.00%|
|geolocation_state|州|TEXT|0|0.00%|
