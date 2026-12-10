#!/usr/bin/env bash
# Xem nhanh toàn bộ trạng thái để chụp minh chứng: target-site, Alarm 2 Region, sự cố DynamoDB, status.json.
#   bash test-scripts/status.sh          # xem 1 lần
#   bash test-scripts/status.sh --now    # chạy checker 2 Region + status-updater ngay rồi mới xem
set -uo pipefail
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
mkdir -p /tmp/p012

if [ "${1:-}" = "--now" ]; then
  for r in us-east-1 us-west-2; do
    aws lambda invoke --region "$r" --function-name p012-epmon-checker /tmp/p012/c.json >/dev/null
    echo "checker [$r]: $(cat /tmp/p012/c.json)"
  done
  aws lambda invoke --region us-east-1 --function-name p012-epmon-status-updater /tmp/p012/s.json >/dev/null
fi

echo "== UTC $(date -u +%FT%TZ) · Account $ACCOUNT =="
URL=$(aws lambda get-function-url-config --region us-east-1 --function-name p012-epmon-target-site \
        --query FunctionUrl --output text 2>/dev/null)
echo "-- target-site MODE: $(aws lambda get-function-configuration --region us-east-1 \
        --function-name p012-epmon-target-site --query Environment.Variables.MODE --output text)"
[ -n "$URL" ] && curl -s -o /dev/null -w "-- curl target-site: HTTP %{http_code}, %{time_total}s\n" "$URL"

for r in us-east-1 us-west-2; do
  echo "-- Alarm $r:"
  aws cloudwatch describe-alarms --region "$r" --alarm-name-prefix p012-epmon- \
    --query 'MetricAlarms[].[AlarmName,StateValue,StateUpdatedTimestamp]' --output table
done

echo "-- 5 sự cố gần nhất (DynamoDB):"
aws dynamodb query --region us-east-1 --table-name p012-epmon-incident-history \
  --key-condition-expression "endpoint = :e" --expression-attribute-values '{":e":{"S":"target-site"}}' \
  --no-scan-index-forward --limit 5 \
  --query 'Items[].[startedAt.S,type.S,checkerRegion.S,status.S,durationSec.N]' --output table

echo "-- status.json:"
aws s3 cp "s3://p012-status-page-$ACCOUNT/status.json" - 2>/dev/null \
  | python3 -c "import json,sys; d=json.load(sys.stdin); print('overall =', d['overall']); \
[print(' ', e['name'], e['status'], [(r['region'], r['state'], r['latencyMs']) for r in e['regions']]) for e in d['endpoints']]"
