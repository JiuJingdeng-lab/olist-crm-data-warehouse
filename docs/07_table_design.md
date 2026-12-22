# 商家 CRM 表设计 v0.1

基于 [指标字典](05_metric_dictionary.md) 和 [分层设计](06_warehouse_layers.md)。以下为拟建结构，尚未执行建表。范围为历史样本复盘，按批次全量重算。共 11 张 ODS 表、1 张维表、2 张明细表、4 张汇总表和 5 个报表视图。第一批只建 5 张表和 1 个视图。

## 1. 首批开发顺序

1. 装载下表标为 A 的两张原始表，每次只读取同一批次。
2. 生成渠道维表和线索明细。先检查两表 mql_id 非空且唯一，检查签约表 seller_id 唯一。失败时停止并定位重复记录。
3. 按获客月和渠道汇总，最后由报表视图计算比例。先验收一张报表，再接入交易数据。

## 2. ODS 原始数据

保留原字段名，全部先按 STRING 读入，新增 source_file STRING 和 batch_id STRING（批次分区）。B 为其余报表必需，C 为扩展保留，首版不依赖。各字段解释见 [数据字典](01_data_dictionary.md)。

|批次|表名|每行代表|源字段|
|---|---|---|---|
|A|ods_marketing_qualified_leads|营销线索|mql_id, first_contact_date, landing_page_id, origin|
|A|ods_closed_deals|签约记录|mql_id, seller_id, sdr_id, sr_id, won_date, business_segment, lead_type, lead_behaviour_profile, has_company, has_gtin, average_stock, business_type, declared_product_catalog_size, declared_monthly_revenue|
|B|ods_orders|订单|order_id, customer_id, order_status, order_purchase_timestamp, order_approved_at, order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date|
|B|ods_order_items|订单商品明细|order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value|
|C|ods_sellers|商家|seller_id, seller_zip_code_prefix, seller_city, seller_state|
|C|ods_customers|客户记录|customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state|
|C|ods_products|商品|product_id, product_category_name, product_name_lenght, product_description_lenght, product_photos_qty, product_weight_g, product_length_cm, product_height_cm, product_width_cm|
|C|ods_order_payments|支付记录|order_id, payment_sequential, payment_type, payment_installments, payment_value|
|C|ods_order_reviews|评价记录|review_id, order_id, review_score, review_comment_title, review_comment_message, review_creation_date, review_answer_timestamp|
|C|ods_geolocation|坐标采样|geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, geolocation_state|
|C|ods_product_category_name_translation|品类译名|product_category_name, product_category_name_english|

## 3. DIM 与 DWD

除注明外，编号、代码和名称为 STRING，日期为 DATE，时刻为 TIMESTAMP，金额为 DECIMAL(18,2)，标记和天数为 INT，计数为 BIGINT。唯一键通过检查保证。明细使用当前批次全量覆盖。

### dim_channel · 每个渠道代码一行

channel_code（唯一）、channel_name。从 origin 去空格后取不同值，空值及空字符串归 unknown。未配置中文名称时展示原代码。渠道维表不保存线索数量。

### dwd_lead_conversion · 每条线索一行

以营销线索为左表，通过 mql_id 关联签约表。每个编号最多匹配一次。

|字段|来源或计算|
|---|---|
|mql_id|唯一键，取线索表|
|first_contact_date|首次接触日期|
|channel_code|与渠道维表使用同一清洗规则|
|landing_page_id|落地页编号|
|seller_id、sdr_id、sr_id|商家、销售开发人员、销售代表，未签约时允许为空|
|business_segment|签约记录中的行业|
|won_at|签约表 won_date，未签约为空|
|cycle_days|签约日减首次接触日，未签约或负值留空，负值另报异常|

签约标记在查询时按截止日期计算，避免用今天的结果覆盖过去。销售报表可复用同一张明细。

### dwd_order_item · 每笔订单的每项商品一行

唯一键 (order_id, order_item_id)。保留 product_id、seller_id、price、freight_value；从 orders 按 order_id 补充 order_status、order_purchase_timestamp、order_delivered_customer_date。先查订单号唯一性，缺主表的明细单列异常。不能在此表直接拼接多条支付或评价。

## 4. DWS 汇总

每张表都带 as_of_date DATE，指统计截至当天结束，按该日分区覆盖重跑。下列组合键均额外包含 as_of_date。月份用当月第一天 DATE 表示。签约及下单时间小于次日零点。交易复盘按最终 delivered 归购买月，回放历史日期时还要限制实际送达时间早于次日零点。

|表名|组合键其余字段|指标与属性|计算要点|
|---|---|---|---|
|dws_channel_cohort_month|contact_month, channel_code|lead_cnt, won_lead_cnt, same_month_won_cnt|按首次接触月归组，排除尚未接触的线索。统计已签约数及其中同月签约数|
|dws_sales_month|won_month, sr_id|signed_seller_cnt, valid_cycle_cnt, avg_cycle_days, median_cycle_days|按签约月归组，天数统计仅用有效周期，均值、中位数用 DOUBLE。跨组中位数回到明细重算|
|dws_activation_month|won_month, channel_code|signed_seller_cnt, eligible_30d_cnt, short_window_cnt, activated_30d_cnt|按商家找签约后第一笔有效订单，再左连签约记录。观察上限取统计截止与已确认交易覆盖边界的较早者。窗口为签约时刻起且不含第 30 天同一时刻|
|dws_seller_month|purchase_month, seller_id|order_cnt, item_amount, freight_amount, last_purchase_date, first_active_month, active_flag, prev_active_flag, seller_status|按商家去重订单并合计明细金额。首次活跃至最后完整月补齐缺月，金额与单数补零，最近下单日沿用此前最近日期。标记首次、持续、回流或沉默|

## 5. ADS 报表视图

前四个视图保留来源汇总表的键和指标。涉及渠道时关联 dim_channel 补 channel_name。比率使用 DOUBLE，分母为零返回 NULL，展示时再转百分比。看板每次仅选一个统计日。

|视图|来源|新增字段或输出|
|---|---|---|
|ads_channel_conversion_month|dws_channel_cohort_month|conversion_rate = won_lead_cnt / lead_cnt，same_month_rate = same_month_won_cnt / lead_cnt|
|ads_sales_month|dws_sales_month|直接展示销售汇总，不计算个人转化率|
|ads_activation_month|dws_activation_month|activation_30d_rate = activated_30d_cnt / eligible_30d_cnt|
|ads_seller_operation_month|dws_seller_month|展示商家经营字段和状态，支持筛选商家清单|
|ads_lifecycle_month|dws_seller_month|每统计日、观察月一行。输出 as_of_date、purchase_month、active_seller_cnt、retained_cnt、retention_rate。按同一统计日和商家匹配下一自然月，次月不完整时后两项留空|

## 6. 验收样例

- 全样本 8,000 条线索左连 842 条成交后仍为 8,000 行，7,158 条无签约。未知渠道参与总计。
- 2018 年 3 月 organic_search 共有 340 条线索。3 月末两种签约数均为 26。按样本结束日回看，同月签约仍为 26，累计为 52，比例分别为 7.65% 和 15.29%。
- 每张汇总表按完整组合键检查重复，预期为零。同一批次同一截止日重跑后计数不变。
- 各渠道累计签约数不超过线索数，30 天可见激活数不超过可观察商家数。跨渠道合计重新计算比率。
