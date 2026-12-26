# 渠道获客报表：首批使用与验收

## 已完成

首批使用批次 `20261224-005034-5496`，包括两张 ODS 表、`dim_channel`、`dwd_lead_conversion`、`dws_channel_cohort_month` 和视图 `ads_channel_conversion_month`。另外两张 `raw_` 外部表仅负责读取 HDFS 原文件，不重复采集数据。

一行报表代表「统计截止日 × 首次接触月 × 渠道」。截止日当天接触的线索计入分母，签约时间早于次日零点才计入分子；因此回看过去不会提前看到后来的签约。空渠道和原本为 `unknown` 的渠道统一归未知。比率先保存分子、分母，在视图计算；分母为零时返回 NULL，跨渠道合计要重新用总分子除以总分母。

## 日常运行

先双击 `infra/start-crm.cmd` 启动环境，确认显示 `HIVE OK`。再双击 `infra/build-channel.cmd`，输入例如 `2018-03-31`，看到 `CHANNEL SNAPSHOT OK` 表示该统计日已刷新。此操作覆盖该日分区，其他统计日分区保留；运行日志保存在 `infra/`，不会进入 Git。命令行也可运行 `bash infra/build-channel.sh 2018-03-31`。

脚本使用 Hive 中**当前**的 DWD 和渠道维表，不重新采集。DWD、DIM 本身是单批次全量覆盖，历史汇总分区没有记录来源批次，报表视图也会关联当前渠道维表。切换数据批次或更改渠道名称后，应记录批次并重建需要使用的所有统计日，不能把不同批次的快照混为同一份结果。首次导入或切换批次前，需先检查 ODS 并运行 `sql/05_hive_dim_dwd.sql`。

查询示例（Hive 会话中）：

```sql
SET hive.execution.engine=mr;
SET mapreduce.framework.name=local;
SELECT * FROM olist_crm.ads_channel_conversion_month
WHERE as_of_date=DATE '2018-12-31'
ORDER BY contact_month, channel_code;
```

## 验收证据

- 完整样本截止 `2018-12-31`：8000 条线索、842 条已签约线索；截止 `2018-03-31`：5345 条线索、336 条已签约线索。
- 2018 年 3 月自然搜索：截止 3 月末，340 条线索、累计签约 26、当月签约 26；截止 12 月末，仍为 340 条线索，累计签约 52、当月签约 26，对应累计 15.29%、当月 7.65%。
- 同一截止日重跑后，两个快照的逐组结果仍与 DWD 独立汇总一致；组合键无重复、签约数不超过线索数、渠道名称不缺失。非法日期被拒绝。
- 验收脚本为 `sql/08_hive_channel_checks.sql`，本机日志为 `infra/channel-final-check.log`。当前样本汇总没有零分母行，视图包含零分母返回 NULL 的分支，但该分支尚未通过实际零分母行测试。
- 这套 Hive 中直接在分组表达式使用 `TRUNC(日期)` 会错误归入 1970 年。实现按日期字符串取年月后转换为日期，并用样例及逐组对账验证。现阶段查询使用本地 MapReduce，Tez 依赖问题仍待修复。
