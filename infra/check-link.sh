#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
exec > >(tee crm-link.log) 2>&1
sudo -v
host=$(ip -4 route show default | awk 'NR==1 {print $3}')
[[ "$host" =~ ^[0-9.]+$ ]] || { echo 'Windows gateway unknown'; exit 1; }
probe=$(cat <<'END'
exec 3<>"/dev/tcp/$1/3306" || exit 1
echo "TCP OK"
bytes=$(head -c 7 <&3 | od -An -tu1)
set -- $bytes
case "$5" in
  10) echo "MySQL greeting OK";;
  255) echo "MySQL error code: $(($6+256*$7))";;
  *) echo "Unexpected greeting";;
esac
END
)
report(){ case "$1" in 124) echo "Timeout";; *) echo "Failed: $1";; esac; }
echo "WSL -> MySQL"
timeout 7 bash -c "$probe" _ "$host" || report "$?"
echo "Docker -> MySQL"
sudo docker run --rm --network olist-hdfs_default --entrypoint bash apache/hadoop:3.4.2 -c 'timeout 7 bash -c "$1" _ "$2"' _ "$probe" "$host" || report "$?"
echo "Docker -> HDFS"
sudo docker run --rm --network olist-hdfs_default --entrypoint bash apache/hadoop:3.4.2 -c 'timeout 20 hdfs dfs -cat hdfs://namenode:8020/olist/test/health.txt' | grep -Fx olist-ok && echo 'Docker -> HDFS OK'
