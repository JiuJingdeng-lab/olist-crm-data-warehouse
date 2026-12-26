#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" -gt 1 ]; then echo 'Usage: bash build-channel.sh [YYYY-MM-DD]'; exit 1; fi
if [ "$#" -eq 1 ]; then as_of=$1; else read -r -p 'As-of date (YYYY-MM-DD): ' as_of; fi
if [[ ! "$as_of" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || ! date -d "$as_of" +%F >/dev/null 2>&1; then
  echo 'Invalid date. Use YYYY-MM-DD.'; exit 1
fi
if [ "$(docker inspect -f '{{.State.Running}}' olist-hive-v2 2>/dev/null || true)" != true ]; then
  echo 'Hive is not running. Start it with start-crm.cmd first.'; exit 1
fi
log="channel-run-${as_of}-$(date +%Y%m%d-%H%M%S)-$$.log"
echo "Refreshing snapshot $as_of; log: infra/$log"
docker exec -i olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive \
  --hivevar "as_of_date=$as_of" --silent=true --outputformat=tsv2 -f /dev/stdin \
  < ../sql/07_hive_channel.sql 2>&1 | tee "$log"
echo 'CHANNEL SNAPSHOT OK'
