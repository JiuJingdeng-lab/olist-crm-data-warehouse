#!/bin/bash
set -uo pipefail
cd "$(dirname "$0")"
host=$(ip -4 route show default | awk 'NR==1 {print $3}')
if [[ ! "$host" =~ ^[0-9.]+$ ]]; then echo 'Could not find the Windows gateway.'; exit 1; fi
if ! docker image inspect mysql:8.0 >/dev/null 2>&1; then echo 'MySQL client image is unavailable.'; exit 1; fi
log="ecommerce-datax-check-$(date +%Y%m%d-%H%M%S)-$$.log"
echo 'DataX account read-only permission check. Enter the datax password when prompted.'
docker run --rm -it --network olist-hdfs_default --entrypoint mysql mysql:8.0 \
  --protocol=TCP --host="$host" --user=datax --password --ssl-mode=REQUIRED \
  --connect-timeout=10 --batch --skip-column-names --database=olist_crm \
  --execute="SELECT 'orders',COUNT(*) FROM orders UNION ALL SELECT 'order_items',COUNT(*) FROM order_items;" \
  2>&1 | tee "$log"
result=${PIPESTATUS[0]}
echo "EXIT_CODE=$result" | tee -a "$log"
if [ "$result" -ne 0 ]; then echo 'Read check failed; no permissions were changed.'; exit "$result"; fi
echo 'Read check finished; counts are above.'
