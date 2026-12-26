import json, sys
tables = {
    "marketing_qualified_leads": "mql_id first_contact_date landing_page_id origin",
    "closed_deals": "mql_id seller_id sdr_id sr_id won_date business_segment lead_type lead_behaviour_profile has_company has_gtin average_stock business_type declared_product_catalog_size declared_monthly_revenue",
    "orders": "order_id customer_id order_status order_purchase_timestamp order_approved_at order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date",
    "order_items": "order_id order_item_id product_id seller_id shipping_limit_date price freight_value",
}
host, base, table = sys.argv[1:]
columns = tables[table].split()
url = "jdbc:mysql://" + host + ":3306/olist_crm?useSSL=true&requireSSL=true&sslMode=REQUIRED&serverTimezone=Asia/Shanghai&tinyInt1isBit=false"
reader = dict(driverVersion="8.0.33", username="datax", password=sys.stdin.read(), column=columns,
              connection=[dict(jdbcUrl=[url], table=[table])])
writer = dict(defaultFS="hdfs://namenode:8020", fileType="text",
              path=base+"/"+table, fileName="part", writeMode="nonConflict",
              fieldDelimiter="\t", nullFormat="\\N",
              column=[dict(name=c,type="string") for c in columns])
task = dict(reader=dict(name="mysqlreader",parameter=reader),
            writer=dict(name="hdfswriter",parameter=writer))
json.dump(dict(job=dict(setting=dict(speed=dict(channel=1),errorLimit=dict(record=0)),content=[task])),sys.stdout,ensure_ascii=False)
