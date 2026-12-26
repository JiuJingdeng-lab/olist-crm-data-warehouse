# 单机数仓环境与重启

2026-12-23 · Windows + WSL2 Ubuntu 24.04 + Docker Engine。本文用于恢复本机已有环境。Git 只保留配置，数据卷和数据库需另行备份。

## 每次开机

在 PowerShell 中运行 `wsl -d Ubuntu-24.04`。进入 Ubuntu 后执行以下命令。默认启动已有容器，不创建或格式化存储。

~~~bash
bash /mnt/d/Moon1.0/users/chatgpt/olist-crm-data-warehouse/infra/run.sh
~~~

成功标记为 olist-ok 和 HIVE OK。只验证时在命令末尾加空格和 check。结束工作时加空格和 stop，先停 Hive 再停 HDFS。MySQL80 是独立 Windows 服务，采集前另行确认已启动。

## 环境清单

|组件|运行配置|如何检查|
|---|---|---|
|HDFS|apache/hadoop:3.4.2，项目 olist-hdfs，NameNode 和 DataNode 各限 900 MB，单副本|http://localhost:9870 查看一个在线节点，/olist/test/health.txt 为 8 字节|
|HiveServer2|apache/hive:4.0.1，olist-hive-v2，限 1800 MB，容器内 Beeline 连接 10000|查询 olist_check.health 应返回 olist-ok|
|存储|HDFS 卷 nn 和 dn，Derby 卷 olist-hive-meta 挂载到 /persist|不要执行 docker compose down -v 或删除卷|

## 已验证配置与排错

- HDFS 使用 Ubuntu 的 ~/olist-hdfs 目录，infra 中的 compose.yaml、core.xml、hdfs.xml 为修复脚本生成的副本。默认地址 hdfs://namenode:8020。副本数放在 hdfs-site.xml，单节点只设 1，不具备冗余。
- Hive 的 warehouse、scratch、check 目录在 /olist/hive 下。HDFS 缓存目录 /tmp/hive/_resultscache_ 归 hive 所有，权限 700。不要开放根目录写权限。
- 旧容器 olist-hive 保持停止。新版分离临时 PID 文件与 Derby 元数据，两版不能同时使用该卷。仅在新版容器已丢失、原卷和网络仍存在时执行 bash infra/restore-hive.sh（从仓库根目录运行），再执行 bash infra/run.sh check。
- 旧日志中有 SLF4J 和 .beeline 警告，实测测试查询成功。若启动失败，在 Ubuntu 运行 sudo docker logs --tail 30 olist-hive-v2。
- 初次环境测试验证了 Hive 读取 HDFS 测试文件；后续 ODS 进度见下方补充。

## 2026-12-24 ODS 与启动补充

- 批次 `20261224-005034-5496` 已在 Hive 的 `olist_crm` 库中装入两张 ODS 表。原始目录通过两张 `raw_` 外部表读取，ODS 使用 ORC 按批次分区，`source_file` 取自 `INPUT__FILE__NAME`。脚本 `sql/03_hive_ods.sql` 对指定批次执行覆盖，不影响其他批次；运行前应确认原始分区位置和批次参数。
- `sql/04_hive_ods_checks.sql` 检查字段、分区、空值、唯一性、来源及关联。两表分别 8000、842 行；两表 mql_id 和成交 seller_id 非空唯一；左连 8000 行、未匹配 7158 行、孤立成交 0。重跑同一批次后上述结果不变。线索 origin 空白 60 条；成交表业务字段存在空白，以检查 SQL 的结果为准。
- 此批 DataX 文件中缺失值表现为空字段；无法仅凭文件区分源头 NULL 与空字符串。ODS 按原始字符串保留，后续清洗时同时处理 NULL 和空白。日志 `infra/ods-final-check.log`、`infra/ods-rerun-check.log` 为本机验证证据，不进 Git。
- 实测 Hive 启动时需要 Tez 的 dag jar。当前容器内已链接 `/opt/tez/tez-dag-0.10.4.jar` 到 `/opt/hive/lib/` 并通过健康查询；恢复容器脚本增加 Tez classpath，但尚未重建容器验证。`run.sh` 增加等待 HDFS 退出安全模式；完整关停后重启尚待验证。WSL 无活动会话时可能退出并停止 Docker 服务。

## 2026-12-24 渠道维表与线索明细

- `sql/05_hive_dim_dwd.sql` 对指定单批次先检查编号非空唯一、成交孤立、日期可解析，再全量覆盖 `dim_channel` 和 `dwd_lead_conversion`。空批次试运行会失败并停止。两表代表当前批次，不保留历史快照；重新运行会替换当前内容。Beeline 不应使用 `--force=true`。
- 批次 `20261224-005034-5496` 重跑后，维表 10 个不同渠道，明细 8000 条、842 条有成交、7158 条无成交；逐字段与 ODS 比较差异为 0，渠道维度无遗漏。未知渠道 1159 条：其中 60 条原渠道空白、1099 条源代码本身为 `unknown`。
- 一条成交的签约日期早于首次接触日期，`cycle_days` 按设计留空；该异常不是数据修复。2018 年 3 月自然搜索 340 条线索、当月 26 条签约、最终 52 条签约。检查 SQL 为 `sql/06_hive_dim_dwd_checks.sql`，本机证据为 `infra/dim-dwd-final-check.log` 和 `infra/dim-dwd-gate-test.log`，日志不进 Git。
- 当前 Hive 默认 Tez 查询仍缺少运行类 `InputSplitInfo`，普通聚合可能失败。现有建表和检查 SQL 显式设置 `hive.execution.engine=mr`、`mapreduce.framework.name=local` 并已验证；临时查询也需先设置这两项。现有启动修复仅证明服务能启动，不能视作 Tez 引擎已修复。
