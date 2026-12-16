#!/usr/bin/env bash
set -euo pipefail
REGION="${1:-us-west-2}"
ALARM="${2:-p012-alarm-endpoint-down-usw2}"

show_incidents() {
  aws dynamodb query --region us-east-1 --table-name p012-epmon-incident-history \
    --key-condition-expression "endpoint = :e" --expression-attribute-values '{":e":{"S":"target-site"}}' \
    --no-scan-index-forward --limit 3 \
    --query 'Items[].[startedAt.S,alarmName.S,type.S,checkerRegion.S,status.S,durationSec.N]' --output table
}

echo "UTC $(date -u +%FT%TZ)"
echo "1. $ALARM -> ALARM"
aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$ALARM" --state-value ALARM --state-reason "test w3"
sleep 30
show_incidents

echo "2. $ALARM -> OK"
aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$ALARM" --state-value OK --state-reason "test w3"
sleep 30
show_incidents
