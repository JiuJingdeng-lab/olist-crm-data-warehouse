# Power BI 报表原型

本目录保存 Power BI Desktop 项目定义：`Olist.pbip`、`Olist.Report/` 和 `Olist.SemanticModel/`。页面为渠道分析、销售签约与商家月度经营；统计截止日固定为 2018-12-31。

## 数据与限制

- 报表使用从 Hive ADS 结果导出的聚合快照，而不是直接连接 Hive。仓库不包含原始数据、导出 CSV 或 Power BI 本地数据缓存。
- 三个语义模型表 `Channels`、`Sales` 和 `Operation` 当前指向示例路径 `D:\PowerBIData` 下的 `channels_20181231.csv`、`Sales.csv`、`Operation.csv`。换电脑后必须自行准备结构对应的 CSV，并修改数据源路径；示例路径不代表仓库已包含这些数据。
- 渠道和销售页面曾在 Power BI Desktop 显示数据并核对总数；界面刷新曾出现 `Operation` 循环引用错误，原因尚未查明。模型接口曾成功加载数据，但尚未证明界面刷新和重新打开均可稳定工作。
- 商家经营页使用 2018-09-01 作为示例完整性边界，该假设未经证实。页面的跨月留存数量是各月数量相加，不是去重商家数。
- PBIP 保存的是报表和模型定义；不包含导入数据时，打开后需要可用的数据文件与成功刷新。不要将截图视为自动刷新已通过的证据。

截图请见项目 README 的 Power BI 报表原型部分。
