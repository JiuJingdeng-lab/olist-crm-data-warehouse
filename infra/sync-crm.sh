#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
exec > >(tee crm-sync.log) 2>&1
trap 'echo "Stopped at line $LINENO"' ERR
sudo -v
d(){ sudo docker "$@"; }
h(){ d compose -f "$HOME/olist-hdfs/compose.yaml" -p olist-hdfs exec -T namenode hdfs dfs "$@"; }
h -cat /olist/test/health.txt | grep -x olist-ok
cache="$HOME/.cache/olist-crm"
mkdir -p "$cache"
if ! test -f "$cache/full/ready"; then
  echo 'Fetching DataX release details...'
  curl -fsSL --retry 2 --max-time 45 https://api.github.com/repos/alibaba/DataX/releases/latest -o "$cache/release.json"
  python3 - "$cache/release.json" > "$cache/asset" <<'PY'
import json,sys,re
a=next(x for x in json.load(open(sys.argv[1]))["assets"] if re.fullmatch(r"datax(-v[\w.-]+)?\.tar\.gz",x["name"]))
assert re.fullmatch(r"sha256:[0-9a-f]{64}",a["digest"])
print(a["browser_download_url"],a["digest"][7:])
PY
  read -r url digest < "$cache/asset"
  echo 'Downloading DataX...'
  curl -fSL --retry 3 --connect-timeout 20 --speed-limit 512 --speed-time 90 -C - "$url" -o "$cache/$digest.gz"
  echo "$digest  $cache/$digest.gz" | sha256sum -c -
  mkdir -p "$cache/full"
  tar -xzf "$cache/$digest.gz" -C "$cache/full"
  test -s "$cache/full/datax/bin/datax.sh"
  test -s "$cache/full/datax"/lib/datax-core-*.jar
  test -s "$cache/full/datax"/plugin/reader/mysqlreader/mysqlreader-*.jar
  test -s "$cache/full/datax"/plugin/writer/hdfswriter/hdfswriter-*.jar
  echo "$digest" > "$cache/full/ready"
  rm -- "$cache/$digest.gz"
fi
image=eclipse-temurin:8-jdk
d image inspect "$image" >/dev/null 2>&1 || d pull "$image"
sudo -v
host=$(ip -4 route show default | awk 'NR==1 {print $3}')
[[ "$host" =~ ^[0-9.]+$ ]]
batch=$(date +%Y%m%d-%H%M%S)-$$
base=/olist/_staging/$batch
h -mkdir -p /olist/ods /olist/_staging
h -mkdir "$base"
read -rsp 'MySQL datax password: ' pw </dev/tty
echo
for t in marketing_qualified_leads closed_deals; do
  echo "Loading $t"
  h -mkdir "$base/$t"
  printf '%s' "$pw" | python3 crm-job.py "$host" "$base" "$t" | d run --rm -i --network olist-hdfs_default -e HADOOP_USER_NAME=hadoop -v "$cache/full/datax:/dx:ro" --tmpfs /job:mode=0700 "$image" bash -ec '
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
    echo "MySQL driver 8.0.33"
    bash bin/datax.sh --jvm="-Xms128m -Xmx512m" /job/task.json >/job/run.log 2>&1 || {
      grep -Eo "Connection refused|Connection timed out|No appropriate protocol|handshake_failure|PKIX path building failed|No suitable driver|Access denied|Communications link failure|[[:alnum:].]+Exception|Permission denied|No such file or directory|Could not find or load main class|[A-Za-z]+-[0-9]{2,}" /job/run.log | sort -u | head -20
      exit 1
    }'
  if [[ "$t" == closed_deals ]]; then n=842; fields=14; else n=8000; fields=4; fi
  h -cat "$base/$t/part*" | awk -F '\t' -v n="$n" -v f="$fields" '{if(NF!=f || length($1)!=32 || seen[$1]++) bad++} END{print NR,"rows,",bad+0,"invalid";exit (NR!=n || bad>0)}'
done
unset pw
dest=/olist/ods/$batch
h -mv "$base" "$dest"
echo "SYNC OK $dest"
