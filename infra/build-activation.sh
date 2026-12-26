#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" -eq 2 ]; then as_of=$1; coverage=$2
elif [ "$#" -eq 0 ]; then
  read -r -p 'As-of date (YYYY-MM-DD): ' as_of
  read -r -p 'Exclusive coverage boundary at 00:00 (YYYY-MM-DD): ' coverage
else echo 'Usage: bash build-activation.sh [YYYY-MM-DD YYYY-MM-DD]'; exit 1; fi
for value in "$as_of" "$coverage"; do
  if [[ ! "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || ! date -d "$value" +%F >/dev/null 2>&1; then
    echo 'Invalid date. Use YYYY-MM-DD.'; exit 1
  fi
done
if [ "$(docker inspect -f '{{.State.Running}}' olist-hive-v2 2>/dev/null || true)" != true ]; then
  echo 'Hive is not running. Start it with start-crm.cmd first.'; exit 1
fi
log="activation-run-${as_of}-$(date +%Y%m%d-%H%M%S)-$$.log"
echo "Refreshing activation snapshot $as_of with exclusive coverage boundary $coverage; log: infra/$log"
docker exec -i olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive \
  --hivevar "as_of_date=$as_of" --hivevar "coverage_end=$coverage" --silent=true --outputformat=tsv2 \
  -f /dev/stdin < ../sql/14_hive_activation.sql 2>&1 | tee "$log"
echo 'ACTIVATION SNAPSHOT OK'
