#!/bin/bash
# Only recreate a missing container with the existing Derby volume.
set -euo pipefail
sudo -v
d(){ sudo docker "$@"; }
if d inspect olist-hive >/dev/null 2>&1; then
  test "$(d inspect -f '{{.State.Status}}' olist-hive)" = exited
fi
test -f "$HOME/olist-hdfs/core.xml"
test -f "$HOME/olist-hdfs/hdfs.xml"
d volume inspect olist-hive-meta >/dev/null
d run --rm --network none -v olist-hive-meta:/persist:ro --entrypoint /bin/bash apache/hive:4.0.1 -ec 'test -f /persist/olist-meta/metastore_db/service.properties || { echo "Check metadata location"; find /persist -name service.properties; exit 1; }'
d run -d --init --name olist-hive-v2 --network olist-hdfs_default --memory 1800m   -v "$HOME/olist-hdfs/core.xml:/opt/hive/conf/core-site.xml:ro"   -v "$HOME/olist-hdfs/hdfs.xml:/opt/hive/conf/hdfs-site.xml:ro"   -v olist-hive-meta:/persist   -e HADOOP_HEAPSIZE=768 -e HADOOP_CLIENT_OPTS=-Dderby.system.home=/persist/olist-meta   --entrypoint /bin/bash apache/hive:4.0.1 -ec '
    cd /persist/olist-meta
    export HIVE_PID_DIR=$(mktemp -d)
    export HIVESERVER2_PID_DIR="$HIVE_PID_DIR"
    export HADOOP_CLASSPATH="/opt/tez/*:/opt/tez/lib/*:${HADOOP_CLASSPATH:-}"
    exec /opt/hive/bin/hiveserver2 --hiveconf hive.server2.enable.doAs=false --hiveconf hive.metastore.warehouse.dir=hdfs://namenode:8020/olist/hive/warehouse --hiveconf hive.exec.scratchdir=hdfs://namenode:8020/olist/hive/scratch
  '
