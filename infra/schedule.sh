#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  on) action=enable-rule ;;
  off) action=disable-rule ;;
  *) echo "Dùng: schedule.sh on|off"; exit 1 ;;
esac
for region in us-east-1 us-west-2; do
  for rule in $(aws events list-rules --region "$region" --name-prefix p012-epmon- --query 'Rules[].Name' --output text); do
    aws events "$action" --region "$region" --name "$rule"
  done
  aws events list-rules --region "$region" --name-prefix p012-epmon- --query 'Rules[].[Name,State]' --output table
done
