#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" -eq 3 ]; then as_of=$1; coverage=$2; last_month=$3
elif [ "$#" -eq 0 ]; then
  read -r -p 'As-of date (YYYY-MM-DD): ' as_of
  read -r -p 'Exclusive coverage boundary at 00:00 (YYYY-MM-DD): ' coverage
  read -r -p 'Last complete month, first day (YYYY-MM-01): ' last_month
else echo 'Usage: bash build-seller-operation.sh [AS_OF COVERAGE_END LAST_COMPLETE_MONTH]'; exit 1; fi
for value in "$as_of" "$coverage" "$last_month"; do
  if [[ ! "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || ! date -d "$value" +%F >/dev/null 2>&1; then
    echo 'Invalid date. Use YYYY-MM-DD.'; exit 1
  fi
done
if [ "$(docker inspect -f '{{.State.Running}}' olist-hive-v2 2>/dev/null || true)" != true ]; then
  echo 'Hive is not running. Start it with start-crm.cmd first.'; exit 1
fi
log="seller-operation-run-${as_of}-$(date +%Y%m%d-%H%M%S)-$$.log"
echo "Refreshing $as_of using coverage $coverage and last complete month $last_month; log: infra/$log"
docker exec -i olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive \
  --hivevar "as_of_date=$as_of" --hivevar "coverage_end=$coverage" --hivevar "last_complete_month=$last_month" \
  --silent=true --outputformat=tsv2 -f /dev/stdin < ../sql/16_hive_seller_operation.sql 2>&1 | tee "$log"
docker exec -i olist-hive-v2 /opt/hive/bin/beeline -u jdbc:hive2://localhost:10000/default -n hive \
  --silent=true --outputformat=tsv2 -f /dev/stdin < ../sql/17_hive_lifecycle_view.sql 2>&1 | tee -a "$log"
echo 'SELLER OPERATION AND LIFECYCLE SNAPSHOT OK'
