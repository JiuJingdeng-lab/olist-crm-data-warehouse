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
   d start olist-hive-v2 ;;
 check) ;;
 *) echo 'Use start, check or stop'; exit 2 ;;
esac
for i in {1..40}; do
  if d exec olist-hive-v2 bash -c 'true >/dev/tcp/localhost/10000' 2>/dev/null; then
    if timeout 60 sudo docker exec olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive --silent=true --showHeader=false --outputformat=tsv2 -e 'SELECT msg FROM olist_check.health LIMIT 1;' | grep -x olist-ok; then
      echo 'HIVE OK'
      exit 0
    fi
    break
  fi
  sleep 3
done
d logs --tail 15 olist-hive-v2
exit 1
