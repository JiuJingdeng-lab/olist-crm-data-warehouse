#!/bin/bash
set -euo pipefail
cd "$HOME/olist-hdfs"
sudo -v
d(){ sudo docker "$@"; }
hdfs(){ d compose -p olist-hdfs exec -T namenode hdfs "$@"; }
case "${1:-start}" in
 stop)
   d stop -t 40 olist-hive-v2
   d compose -p olist-hdfs stop datanode namenode
   exit ;;
 start)
   d info >/dev/null 2>&1 || sudo service docker start
   if [ "$(d inspect -f '{{.State.Running}}' olist-hive 2>/dev/null || true)" = true ]; then
     echo 'Stop legacy olist-hive first'; exit 1
   fi
   d compose -p olist-hdfs start namenode datanode
   for i in {1..20}; do
     if hdfs dfs -cat /olist/test/health.txt 2>/dev/null | grep -x olist-ok; then break; fi
     sleep 3
   done
   test "$(hdfs dfs -cat /olist/test/health.txt)" = olist-ok
   # Reading can succeed before NameNode leaves safe mode; Hive needs writes.
   hdfs dfsadmin -safemode wait
   d start olist-hive-v2 ;;
 check) ;;
 *) echo 'Use start, check or stop'; exit 2 ;;
esac
echo "Waiting for Hive SQL..."
retries=0
for i in {1..60}; do
  if [ "$(d inspect -f '{{.State.Running}}' olist-hive-v2)" != true ]; then break; fi
  if d exec olist-hive-v2 bash -c 'true >/dev/tcp/localhost/10000' 2>/dev/null; then
    echo "Hive port open, checking SQL"
    if timeout 60 sudo docker exec olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive --silent=true --showHeader=false --outputformat=tsv2 -e 'SELECT msg FROM olist_check.health LIMIT 1;' | grep -x olist-ok; then
      echo 'HIVE OK'
      exit 0
    fi
    retries=$((retries+1))
    if [ "$retries" -ge 3 ]; then break; fi
  fi
  sleep 4
done
echo 'Hive check failed'
d inspect -f '{{.State.Status}} OOM={{.State.OOMKilled}}' olist-hive-v2
d logs --tail 30 olist-hive-v2
d exec olist-hive-v2 bash -c 'find /tmp -name "hive*.log" -type f -exec tail -n 200 {} + | grep -Ei "error|exception|caused by|denied" | tail -25' || true
exit 1
