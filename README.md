# Olist CRM Data Warehouse

基于 Olist 平台的 B2B 商家客户全生命周期数据仓库建设

## 1. 项目背景

基于巴西电商平台 Olist 的真实脱敏数据，建设面向商家管理的
CRM 数据仓库，支持招商部门、销售部门及商家运营部门的数据分析需求。

围绕商家获客、销售转化、商家激活、商家经营、
商家分层及商家留存等业务场景展开建设。

## 2. 当前进度

- 当前阶段：HDFS 与 Hive 已连通。MySQL 已导入 8,000 条线索和 842 条签约记录。
- 下次先看 [启动和检查步骤](docs/08_environment.md)，再配置 Spark，准备两张招商表的 ODS 同步。
- [需求](docs/04_business_requirements.md) · [指标](docs/05_metric_dictionary.md) · [分层](docs/06_warehouse_layers.md) · [表结构](docs/07_table_design.md)
- 数据限制：842 家签约商家中，380 家能匹配到签约后的订单（45.13%）。未匹配不能视为未激活。至少 36 家签约后的可观察时间不足 30 天。

### 调研成果

[数据字典](docs/01_data_dictionary.md) · [表关系图](docs/02_er_diagram.md) · [质量报告](docs/03_data_quality.md) · [探索脚本](scripts/profile_olist.py)

将两套数据的 CSV 解压到 `data/raw/` 下，保留每张表一份文件。在安装了 pandas 的环境中，从项目根目录运行 `python scripts/profile_olist.py` 可重新生成上述三份文档。

## 3. 项目计划

- [x] 项目选题与可行性分析
- [x] 数据源调研
- [x] GitHub 仓库初始化
- [x] 原始数据获取
- [x] 数据探索与质量检查
- [x] 业务需求分析（初版）
- [x] 指标体系建设（初版）
- [ ] 技术选型与环境搭建
- [x] 数仓架构设计（初版）
- [x] 维度建模（初版）
- [ ] 数据采集与同步
- [ ] 数仓分层开发
- [ ] 工作流调度
- [ ] 数据质量管理
- [ ] 性能优化
- [ ] 数据可视化
- [ ] 项目复盘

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
