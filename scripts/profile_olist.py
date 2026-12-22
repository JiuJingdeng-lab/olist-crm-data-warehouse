"""Python 3.10+ / pandas 2.2.3. Run from repo: python scripts/profile_olist.py"""
import sys
from pathlib import Path
import pandas as pd

root = Path(__file__).resolve().parents[1]
raw = Path(sys.argv[1]) if len(sys.argv)>1 else root/'data/raw'
docs = root/'docs'
docs.mkdir(exist_ok=True)
schema = """
marketing_qualified_leads 营销线索 mql_id 线索编号 首次接触日期 落地页编号 渠道
closed_deals 签约线索 mql_id 线索编号 商家编号 销售开发人员编号 销售代表编号 签约时间 行业细分 线索类型 行为画像 是否有公司 是否有全球贸易项目代码 平均库存档位 业务类型 自报商品目录规模 自报月收入
sellers 商家 seller_id 商家编号 邮编前缀 城市 州
orders 订单 order_id 订单编号 订单客户编号 订单状态 下单时间 审核时间 交承运商时间 送达时间 预计送达时间
order_items 订单明细 order_id,order_item_id 订单编号 单内明细序号 商品编号 商家编号 发货截止时间 商品金额 运费
order_payments 支付记录 order_id,payment_sequential 订单编号 单内支付序号 支付方式 分期数 支付金额
order_reviews 订单评价 review_id,order_id 评价编号 订单编号 评分 标题 正文 评价创建时间 回复时间
customers 订单客户记录 customer_id 订单客户编号 跨订单消费者编号 邮编前缀 城市 州
products 商品 product_id 商品编号 葡语品类 商品名长度 描述长度 图片数 重量克 长厘米 高厘米 宽厘米
product_category_name_translation 品类翻译 product_category_name 葡语品类 英文品类
geolocation 邮编坐标采样点 - 邮编前缀 纬度 经度 城市 州
"""
def dtype(k):
    if k in ('order_item_id','payment_sequential','payment_installments','review_score'): return 'INT'
    if k=='first_contact_date': return 'DATE'
    if k.endswith(('_date','_timestamp','_at')): return 'DATETIME'
    if k.startswith(('declared_','geolocation_lat','geolocation_lng')) or k in ('price','freight_value','payment_value'): return 'DECIMAL'
    if k.startswith('product_') and k.endswith(('_lenght','_qty','_g','_cm')): return 'INT'
    return 'TEXT'

D=['# 商家 CRM 数据字典','类型为建议入仓类型，原始字段按文本读取，仅空字符串计为空。保留编号和邮编的前导零。']
Q=['# 原始数据质量检查','项目根目录运行 python scripts/profile_olist.py 重建三份文档。依赖 pandas，实测版本 2.2.3。','\n|表|行数|候选键|空键行|非空键重复多出的行|','|---|---:|---|---:|---:|']
T={}
for spec in schema.strip().splitlines():
    name,grain,key,*labels=spec.split()
    paths=list(raw.rglob(name+'.csv'))+list(raw.rglob('olist_'+name+'_dataset.csv'))
    if len(paths)!=1: raise ValueError((name,paths))
    df=T[name]=pd.read_csv(paths[0],dtype=str,keep_default_na=False,na_values=[''])
    assert len(df.columns)==len(labels),name
    bad=dup='未设键'
    if key!='-':
        keys=df[key.split(',')]
        bad=len(keys)-len(keys.dropna())
        dup=keys.dropna().duplicated().sum()
    Q.append(f'|{name}|{len(df):,}|{key}|{bad}|{dup}|')
    D.extend([f'\n## {name}',f'每行代表一条{grain}记录。共 {len(df):,} 行。来源为 {paths[0].relative_to(raw).as_posix()}。','\n|字段|含义|建议类型|空值数|空值率|','|---|---|---|---:|---:|'])
    for (k,n),label in zip(df.isna().sum().items(),labels):
        D.append(f'|{k}|{label}|{dtype(k)}|{n}|{n/len(df):.2%}|')

leads=T['marketing_qualified_leads']
deals=T['closed_deals']
orders=T['orders']
items=T['order_items']
joined=leads.merge(deals,on='mql_id',how='left',validate='1:1')
won=pd.to_datetime(deals.won_date)
end=pd.to_datetime(orders.order_purchase_timestamp).max()
pairs=items.merge(orders,on='order_id',validate='m:1').merge(deals,on='seller_id',validate='m:1')
post=pairs[pairs.order_purchase_timestamp>=pairs.won_date]
m=pairs.seller_id.nunique()
Q+=['\n## 招商与交易覆盖',
f'线索左连接签约表后 {len(joined)} 行，匹配 {joined.seller_id.count()} 条，样本成交占比 {joined.seller_id.notna().mean():.2%}。',
f'{len(deals)} 家签约商家中 {m} 家在订单明细出现，覆盖 {m/len(deals):.2%}。其中 {post.seller_id.nunique()} 家可观察到签约后下单（含同一时刻，不限状态）。',
f'最后下单时间 {end}，最后签约时间 {won.max()}。{(won>end).sum()} 家签约晚于最后下单时间。按该上限，{(won+pd.Timedelta(days=30)>end).sum()} 家无法观察满30天。抽样和时间范围都会影响匹配，未匹配不能认定为未出单。',
'\n## 关联风险',
f'- 地理表仅 {T["geolocation"].geolocation_zip_code_prefix.nunique()} 个不同邮编前缀，先汇总再关联。']
for name in ['order_items','order_payments','order_reviews']:
    c=T[name].order_id.value_counts()
    Q.append(f'- {name} 中 {(c>1).sum()} 个订单号出现多次，主表中 {(~orders.order_id.isin(c.index)).sum()} 笔订单未匹配。')
Q.append(f'- {items.groupby("order_id").seller_id.nunique().gt(1).sum()} 笔订单涉及多个商家。支付先按订单汇总，不能把整单实付归给每一家。')
E="""# 商家 CRM 表关系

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
"""
for file,content in [('01_data_dictionary',D),('02_er_diagram',[E]),('03_data_quality',Q)]:
    (docs/(file+'.md')).write_text('\n'.join(content)+'\n',encoding='utf8')
print('\n'.join(Q))

