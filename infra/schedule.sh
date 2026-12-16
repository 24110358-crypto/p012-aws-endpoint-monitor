#!/usr/bin/env bash
# Bat/tat cac rule EventBridge cua p012 o 2 Region (tat cuoi buoi de khong ton budget Lab).
#   bash infra/schedule.sh off     # Disable
#   bash infra/schedule.sh on      # Enable lai truoc khi demo/test
set -euo pipefail
case "${1:-}" in on) action=enable-rule ;; off) action=disable-rule ;; *) echo "Dùng: schedule.sh on|off"; exit 1 ;; esac
for region in us-east-1 us-west-2; do
  for rule in $(aws events list-rules --region "$region" --name-prefix p012-epmon- --query 'Rules[].Name' --output text); do
    aws events "$action" --region "$region" --name "$rule"
  done
  echo "-- $region:"
  aws events list-rules --region "$region" --name-prefix p012-epmon- --query 'Rules[].[Name,State,ScheduleExpression]' --output table
done
