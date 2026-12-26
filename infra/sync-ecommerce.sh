#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
log="ecommerce-sync-$(date +%Y%m%d-%H%M%S)-$$.log"
exec > >(tee "$log") 2>&1
trap 'echo "SYNC FAILED at line $LINENO; any staging files were retained"' ERR
cache="$HOME/.cache/olist-crm"
test -f "$cache/full/ready" || { echo 'Existing DataX installation is missing'; exit 1; }
docker image inspect eclipse-temurin:8-jdk >/dev/null
docker inspect -f '{{.State.Running}}' olist-hdfs-namenode-1 | grep -Fx true
h() { docker exec olist-hdfs-namenode-1 hdfs dfs "$@"; }
h -cat /olist/test/health.txt | grep -Fx olist-ok
host=$(ip -4 route show default | awk 'NR==1 {print $3}')
[[ "$host" =~ ^[0-9.]+$ ]]
read -rsp 'MySQL datax password: ' pw </dev/tty
echo
batch=$(date +%Y%m%d-%H%M%S)-$$
base=/olist/_staging/$batch
h -mkdir -p /olist/ods /olist/_staging
h -mkdir "$base"
for t in orders order_items; do
  echo "Loading $t"
  h -mkdir "$base/$t"
  printf '%s' "$pw" | python3 crm-job.py "$host" "$base" "$t" | docker run --rm -i \
    --network olist-hdfs_default -e HADOOP_USER_NAME=hadoop -v "$cache/full/datax:/dx:ro" \
    --tmpfs /job:mode=0700 eclipse-temurin:8-jdk bash -ec '
      umask 077
      cat >/job/task.json
      mkdir /tmp/datax
      cd /tmp/datax
      ln -s /dx/{lib,conf,jars} .
      mkdir -p plugin/reader
      ln -s /dx/plugin/writer plugin/
      cp -r /dx/plugin/reader/mysqlreader plugin/reader/
      cp -r /dx/bin .
      sed -i "s/5[.]1[.]49/8.0.33/g" plugin/reader/mysqlreader/plugin.json
      bash bin/datax.sh --jvm="-Xms128m -Xmx512m" /job/task.json >/job/run.log 2>&1 || {
        grep -Eo "Connection refused|Connection timed out|Access denied|Communications link failure|[[:alnum:].]+Exception|Permission denied|No such file or directory|[A-Za-z]+-[0-9]{2,}" /job/run.log | sort -u | head -20 || true
        exit 1
      }'
  if [[ "$t" == orders ]]; then n=99441; fields=8; else n=112650; fields=7; fi
  h -cat "$base/$t/part*" | awk -F '\t' -v n="$n" -v f="$fields" -v table="$t" '
    {key=$1; if(table=="order_items") key=$1 SUBSEP $2;
     if(NF!=f || length($1)!=32 || (table=="order_items" && $2 !~ /^[1-9][0-9]*$/) || seen[key]++) bad++}
    END{print NR,"rows,",bad+0,"invalid"; exit (NR!=n || bad>0)}'
done
unset pw
dest=/olist/ods/$batch
h -mv "$base" "$dest"
echo "SYNC OK $dest"
