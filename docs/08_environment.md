# 单机数仓环境与重启

2026-12-23 · Windows + WSL2 Ubuntu 24.04 + Docker Engine。本文用于恢复本机已有环境。Git 只保留配置，数据卷和数据库需另行备份。

## 每次开机

在 PowerShell 中运行 `wsl -d Ubuntu-24.04`。进入 Ubuntu 后执行以下命令。默认启动已有容器，不创建或格式化存储。

~~~bash
bash /mnt/d/Projects/olist-crm-data-warehouse/infra/run.sh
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
- 本次实测验证了 Hive 读取 HDFS 测试文件。重启脚本仅做静态检查，待下次启停验收。业务数据仍在 MySQL，尚未加载到 ODS。
