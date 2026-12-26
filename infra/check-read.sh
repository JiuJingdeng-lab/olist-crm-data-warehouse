#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
host=$(ip -4 route show default | awk 'NR==1 {print $3}')
[[ "$host" =~ ^[0-9.]+$ ]] || exit 1
sudo -v
echo 'Connecting to MySQL. Wait for Enter password:'
echo 'Starting MySQL client' > crm-read.log
sudo docker run --rm -it --network olist-hdfs_default --entrypoint mysql mysql:8.0 \
  --protocol=TCP --host="$host" --user=datax --password --ssl-mode=REQUIRED \
  --connect-timeout=10 --batch --skip-column-names --database=olist_crm \
  --execute="SELECT IF(COUNT(*)=8000 AND COUNT(d.mql_id)=842 AND (SELECT COUNT(*) FROM closed_deals)=842,'MYSQL READ OK','Check row counts'), COUNT(*), COUNT(d.mql_id), (SELECT COUNT(*) FROM closed_deals) FROM marketing_qualified_leads l LEFT JOIN closed_deals d ON l.mql_id=d.mql_id;" || { echo 'Client failed' >> crm-read.log; exit 1; }
echo 'Query completed; check counts in terminal' >> crm-read.log
