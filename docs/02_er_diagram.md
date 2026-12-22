# 商家 CRM 表关系

每条线索最多匹配一次签约。商家经营分析从订单明细取商家编号，订单表提供下单时间。

~~~mermaid
erDiagram
 marketing_qualified_leads ||--o| closed_deals : mql_id
 closed_deals |o--o| sellers : seller_id
 sellers ||--o{ order_items : seller_id
 products ||--o{ order_items : product_id
 product_category_name_translation |o--o{ products : product_category_name
 customers ||--|| orders : customer_id
 orders ||--o{ order_items : order_id
 orders ||--o{ order_payments : order_id
 orders ||--o{ order_reviews : order_id
 geolocation }o..o{ customers : zip_prefix
 geolocation }o..o{ sellers : zip_prefix
~~~

图示为样本关联关系。邮编连线表示多对多，使用各表以 zip_code_prefix 结尾的字段。先将坐标按前缀聚合成一行。消费者跨订单识别使用 customer_unique_id。订单明细和支付直接关联会产生行数相乘，按订单分别汇总后再连接。

