# 原始数据质量检查
项目根目录运行 python scripts/profile_olist.py 重建三份文档。依赖 pandas，实测版本 2.2.3。

|表|行数|候选键|空键行|非空键重复多出的行|
|---|---:|---|---:|---:|
|marketing_qualified_leads|8,000|mql_id|0|0|
|closed_deals|842|mql_id|0|0|
|sellers|3,095|seller_id|0|0|
|orders|99,441|order_id|0|0|
|order_items|112,650|order_id,order_item_id|0|0|
|order_payments|103,886|order_id,payment_sequential|0|0|
|order_reviews|99,224|review_id,order_id|0|0|
|customers|99,441|customer_id|0|0|
|products|32,951|product_id|0|0|
|product_category_name_translation|71|product_category_name|0|0|
|geolocation|1,000,163|-|未设键|未设键|

## 招商与交易覆盖
线索左连接签约表后 8000 行，匹配 842 条，样本成交占比 10.53%。
842 家签约商家中 380 家在订单明细出现，覆盖 45.13%。其中 380 家可观察到签约后下单（含同一时刻，不限状态）。
最后下单时间 2018-10-17 17:30:18，最后签约时间 2018-11-14 18:04:19。17 家签约晚于最后下单时间。按该上限，36 家无法观察满30天。抽样和时间范围都会影响匹配，未匹配不能认定为未出单。

## 关联风险
- 地理表仅 19015 个不同邮编前缀，先汇总再关联。
- order_items 中 9803 个订单号出现多次，主表中 775 笔订单未匹配。
- order_payments 中 2961 个订单号出现多次，主表中 1 笔订单未匹配。
- order_reviews 中 547 个订单号出现多次，主表中 768 笔订单未匹配。
- 1278 笔订单涉及多个商家。支付先按订单汇总，不能把整单实付归给每一家。
