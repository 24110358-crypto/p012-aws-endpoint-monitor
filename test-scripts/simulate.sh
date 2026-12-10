#!/usr/bin/env bash
# Tuần 4 – Giả lập sự cố bằng cách đổi biến MODE của website mục tiêu (p012-epmon-target-site).
#
#   bash test-scripts/simulate.sh down             # TC2: Major Outage (cả 2 Region Down)
#   bash test-scripts/simulate.sh down-us-west-2   # TC3: Partial Outage (chỉ us-west-2 thấy Down)
#   bash test-scripts/simulate.sh slow 1500        # TC4: Degraded (độ trễ ~1500 ms > ngưỡng 1000 ms)
#   bash test-scripts/simulate.sh ok               # TC5: khôi phục
set -euo pipefail
MODE="${1:?Dùng: simulate.sh ok|down|slow [ms]|down-us-east-1|down-us-west-2}"
SLOW_MS="${2:-1500}"
case "$MODE" in ok|down|slow|down-us-east-1|down-us-west-2) ;; *) echo "MODE không hợp lệ: $MODE"; exit 1;; esac

aws lambda update-function-configuration --region us-east-1 --function-name p012-epmon-target-site \
  --environment "Variables={MODE=$MODE,SLOW_MS=$SLOW_MS}" \
  --query '[FunctionName,Environment.Variables.MODE,LastUpdateStatus]' --output text
aws lambda wait function-updated --region us-east-1 --function-name p012-epmon-target-site
echo "UTC $(date -u +%FT%TZ): target-site đã chuyển sang MODE=$MODE"
echo "Alarm cần 2 chu kỳ liên tiếp: ~2–3 phút nếu SCHEDULE_MINUTES=1, ~10–15 phút nếu =5."
echo "Theo dõi: bash test-scripts/status.sh"
