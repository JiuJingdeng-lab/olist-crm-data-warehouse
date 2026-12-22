USE olist_crm;

CREATE TABLE IF NOT EXISTS marketing_qualified_leads (
    mql_id CHAR(32) NOT NULL COMMENT '营销线索编号',
    first_contact_date DATE NOT NULL COMMENT '首次接触日期',
    landing_page_id CHAR(32) NOT NULL COMMENT '落地页编号',
    origin VARCHAR(50) COMMENT '获客渠道',
    PRIMARY KEY (mql_id)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COMMENT='营销线索表';
SHOW TABLES;

DESC marketing_qualified_leads;

USE olist_crm;

CREATE TABLE IF NOT EXISTS closed_deals (
    mql_id CHAR(32) NOT NULL COMMENT '营销线索编号',
    seller_id CHAR(32) NOT NULL COMMENT '商家编号',
    sdr_id CHAR(32) NOT NULL COMMENT '销售开发人员编号',
    sr_id CHAR(32) NOT NULL COMMENT '销售代表编号',
    won_date DATETIME NOT NULL COMMENT '签约时间',
    business_segment VARCHAR(100) COMMENT '所属行业',
    lead_type VARCHAR(50) COMMENT '线索类型',
    lead_behaviour_profile VARCHAR(50) COMMENT '行为特征',
    has_company BOOLEAN COMMENT '是否拥有公司',
    has_gtin BOOLEAN COMMENT '是否拥有全球贸易项目代码',
    average_stock VARCHAR(20) COMMENT '平均库存区间',
    business_type VARCHAR(50) COMMENT '业务类型',
    declared_product_catalog_size INT COMMENT '自报商品目录规模',
    declared_monthly_revenue DECIMAL(15,2) COMMENT '自报月收入',
    PRIMARY KEY (mql_id),
    UNIQUE KEY uk_seller_id (seller_id)
) ENGINE=InnoDB
DEFAULT CHARSET=utf8mb4
COMMENT='成交商机表';
SHOW TABLES;

DESC closed_deals;

USE olist_crm;

SELECT * FROM marketing_qualified_leads LIMIT 10;

SELECT * FROM closed_deals LIMIT 10;