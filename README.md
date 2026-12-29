# Olist CRM Data Warehouse

基于 Olist 平台的 B2B 商家客户全生命周期数据仓库建设

## 1. 项目背景

基于巴西电商平台 Olist 的真实脱敏数据，建设面向商家管理的
CRM 数据仓库，支持招商部门、销售部门及商家运营部门的数据分析需求。

围绕商家获客、销售转化、商家激活、商家经营、
商家分层及商家留存等业务场景展开建设。

## 2. 当前进度

- 当前阶段：渠道获客、销售成交已验收；商家激活、经营和生命周期演示报表已完成独立核对。交易覆盖边界尚未确认，相关结果仅供口径演示。
- [本地看板](docs/14_dashboard.md) · [渠道报表](docs/09_channel_report.md) · [销售报表](docs/11_sales_report.md) · [激活报表](docs/12_activation_report.md) · [经营与生命周期](docs/13_seller_operation_lifecycle.md) · [交易接入](docs/10_ecommerce_preparation.md) · [环境启动和检查](docs/08_environment.md) · [本地调度、性能对比与复盘](docs/15_workflow_performance_review.md)。
- [需求](docs/04_business_requirements.md) · [指标](docs/05_metric_dictionary.md) · [分层](docs/06_warehouse_layers.md) · [表结构](docs/07_table_design.md)
- 数据限制：842 家签约商家中，380 家能匹配到签约后的订单（45.13%）。未匹配不能视为未激活。至少 36 家签约后的可观察时间不足 30 天。

### 调研成果

[数据字典](docs/01_data_dictionary.md) · [表关系图](docs/02_er_diagram.md) · [质量报告](docs/03_data_quality.md) · [探索脚本](scripts/profile_olist.py)

将两套数据的 CSV 解压到 `data/raw/` 下，保留每张表一份文件。在安装了 pandas 的环境中，从项目根目录运行 `python scripts/profile_olist.py` 可重新生成上述三份文档。

## 数仓分层与数据流

下面展示当前实际实现：公开 CSV 导入 MySQL，模拟业务数据库；DataX 将四张表采集到 HDFS，Hive 读取文件并分层处理。箭头表示数据来源与处理方向，DIM 不要求经过 DWD 或 DWS 才能被使用。

```mermaid
flowchart LR
  CSV["公开 CSV<br/>线索 · 签约 · 订单 · 订单商品"] --> MYSQL["MySQL · olist_crm<br/>marketing_qualified_leads<br/>closed_deals<br/>orders<br/>order_items"]
  MYSQL -->|DataX 全量采集| HDFS["HDFS 文本文件<br/>按表与采集批次存放"]
  subgraph HIVE["Hive 数仓"]
    direction LR
    subgraph RAW["读取层 · 外部表"]
      R1["raw_marketing_qualified_leads<br/>raw_closed_deals"]
      R2["raw_orders<br/>raw_order_items"]
    end
    subgraph ODS["ODS · 原始数据"]
      O1["ods_marketing_qualified_leads<br/>ods_closed_deals"]
      O2["ods_orders<br/>ods_order_items"]
    end
    DIM["DIM · 渠道维表<br/>dim_channel"]
    subgraph DWD["DWD · 明细"]
      D1["dwd_lead_conversion<br/>线索签约明细"]
      D2["dwd_order_item<br/>订单商品明细"]
    end
    subgraph DWS["DWS · 汇总"]
      W1["dws_channel_cohort_month<br/>渠道月度"]
      W2["dws_sales_month<br/>销售月度"]
      W3["dws_activation_month<br/>商家激活"]
      W4["dws_seller_month<br/>商家月度经营"]
    end
    subgraph ADS["ADS · 报表视图"]
      A1["ads_channel_conversion_month<br/>渠道转化"]
      A2["ads_sales_month<br/>销售月度"]
      A3["ads_activation_month<br/>商家激活"]
      A4["ads_seller_operation_month<br/>商家经营"]
      A5["ads_lifecycle_month<br/>商家留存"]
      A6["ads_crm_seller_month →<br/>ads_crm_channel_retention_month<br/>签约商家渠道留存"]
      A7["ads_lead_cycle_anomalies<br/>签约周期异常"]
    end
    R1 --> O1
    R2 --> O2
    O1 --> DIM
    O1 --> D1
    O2 --> D2
    D1 --> W1 & W2 & W3
    D2 --> W3 & W4
    W1 --> A1
    W2 --> A2
    W3 --> A3
    W4 --> A4 & A5 & A6
    D1 --> A6 & A7
    DIM --> A1 & A3
  end
  HDFS --> R1 & R2
  A1 & A2 & A3 & A4 & A5 & A6 --> EXPORT["导出聚合数据<br/>本地演示看板"]
```

- `raw_` 外部表负责读取 HDFS 文件；ODS 表保留源字段、采集批次及来源文件。DWD 线索明细每行代表一条线索，订单商品明细每行代表一条订单商品记录。
- ADS 当前是 Hive 视图；本地看板和 Power BI 原型读取导出的聚合数据。Power BI 并行刷新曾报循环引用；逐表刷新和重新打开曾通过本机检查，根因仍未确认。
- 激活、商家经营与留存依赖交易数据覆盖完整性的假设；当前覆盖边界未经确认，结果仅供口径演示。

## Power BI 报表原型

基于截至 **2018-12-31** 的 ADS 聚合结果制作了四个页面：渠道分析、销售签约、全平台商家月度经营、CRM 签约商家经营。以下为 Power BI Desktop 的实际截图。原型目前是固定截止日快照；经营页依赖未经证实的交易数据完整性假设，仅作演示。

| 渠道分析 | 销售签约 | 全平台经营（示例） | CRM 签约商家（示例） |
|---|---|---|---|
| [查看截图](docs/images/powerbi-channel.png) | [查看截图](docs/images/powerbi-sales.png) | [查看截图](docs/images/powerbi-operation.png) | [查看截图](docs/images/powerbi-crm.png) |

[Power BI 项目文件与说明](powerbi/README.md)。仓库只保存报表和模型定义，不包含导出的数据、Power BI 数据缓存或个人本地设置。界面逐表刷新和保存后重开已通过本机检查；先前并行刷新报错的底层原因尚未确认。截图来自 Power BI Desktop 中加载的聚合数据。

### 关键口径与数据陷阱

- 线索 → 签约关联保留未签约线索；签约周期为负的 1 条记录不参与周期计算，另用 `ads_lead_cycle_anomalies` 提供异常明细，不更改源数据。
- 订单商品是一对多明细；商家订单计数按商家、月份对订单编号去重，跨商家相加不可视作全平台去重订单数。
- 全平台经营与 CRM 签约商家分开展示。CRM 口径只纳入截至统计日已经签约且当月活跃的商家，并从签约后的第一个完整月开始统计，不把签约前订单解释成签约后行为。已签约但从未产生有效订单的商家不会出现在活跃留存分母。
- 2018-09-01 交易覆盖边界未经证实；时间窗口不足和未知次月留存不计为 0。销售线索只覆盖至 2018-05，后续签约周期受到样本组成影响，不能据此判断销售效率变化。
- 两个 ADS 视图 `ads_sales_month` 与 `ads_seller_operation_month` 当前主要是稳定报表接口，不做额外转换；需要性能或层次精简时可评估合并。

## 3. 项目计划

- [x] 项目选题与可行性分析
- [x] 数据源调研
- [x] GitHub 仓库初始化
- [x] 原始数据获取
- [x] 数据探索与质量检查
- [x] 业务需求分析（初版）
- [x] 指标体系建设（初版）
- [x] 技术选型与环境搭建（本地初版）
- [x] 数仓架构设计（初版）
- [x] 维度建模（初版）
- [x] 数据采集与同步（本地初版）
- [x] 数仓分层开发（本地初版）
- [x] 工作流调度（本机已有快照的定时导出）
- [x] 数据质量管理（本地初版）
- [x] 性能优化（报表导出合并会话与单次对照）
- [x] 数据可视化（本地演示初版）
- [x] 项目复盘（业务价值、限制与后续方向）

## 4. 数据来源

- [招商营销数据集](https://www.kaggle.com/datasets/olistbr/marketing-funnel-olist)
- [电商交易数据集](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

## 5. 开发日志

| 日期 | 完成事项 | 下一步 |
|---|---|---|
| 2026-12-21 | 完成选题及数据源调研 | 创建项目仓库 |
| 2026-12-22 | 初始化 GitHub 仓库及项目文档 | 获取原始数据 |
| 2026-12-22 | 完成 11 张表的数据探索，提交字典、关系图、质量报告及脚本（8ace0cc） | 梳理招商渠道的签约与首单需求 |
| 2026-12-22 | 完成设计初稿和 MySQL 招商数据入库 | 搭建本地存储与查询环境 |
| 2026-12-23 | HDFS 单副本配置及 Hive 外部表查询验证通过 | 配置 Spark，准备 ODS 首批采集 |
| 2026-12-26 | 完成渠道获客首批分层与历史截止日验收 | 核对交易数据并规划下一批采集 |
| 2026-12-26 | 订单与订单明细导入 MySQL，经 DataX 同步并完成 Hive ODS 验收 | 建设销售成交与交易明细 |
| 2026-12-26 | 完成销售成交月报表，独立核对两个截止日的计数与周期统计 | 建设交易明细，确认激活观察边界 |
| 2026-12-26 | 完成订单商品明细，并与 112,650 条原始记录逐行核对 | 明确交易覆盖边界，建设商家激活报表 |
| 2026-12-26 | 完成商家激活演示快照，独立核对截止日和 30 天窗口 | 确认交易覆盖边界，建设商家经营报表 |
| 2026-12-26 | 完成商家经营和生命周期演示快照、本地看板，并与原始数据独立对账 | 确认覆盖边界，完善工程化与项目复盘 |
