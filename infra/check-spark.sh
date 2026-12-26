#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash run.sh start
echo 'Checking Spark SQL against HDFS...'
sudo docker run --rm --network olist-hdfs_default --memory 1600m --cpus 2 \
  --entrypoint /opt/spark/bin/spark-sql apache/spark:3.5.5 \
  --master 'local[2]' --driver-memory 768m --conf spark.ui.enabled=false \
  --conf spark.sql.warehouse.dir=file:///tmp/warehouse \
  --conf spark.hadoop.dfs.replication=1 \
  --conf 'spark.driver.extraJavaOptions=-Dderby.system.home=/tmp' \
  -e 'SELECT value FROM text.`hdfs://namenode:8020/olist/test/health.txt`;' | grep -Fx olist-ok
echo 'SPARK HDFS OK'
