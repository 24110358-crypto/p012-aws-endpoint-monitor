#!/usr/bin/env bash
# Tuần 3 – Kiểm tra nhanh luồng Alarm -> SNS -> email + incident-recorder -> DynamoDB
# mà KHÔNG cần làm sập website (giả lập sập thật là Tuần 4, simulate.sh).
#
#   bash test-scripts/alarm-test.sh                      # mặc định: p012-alarm-endpoint-down-usw2 ở us-west-2
#   bash test-scripts/alarm-test.sh us-east-1 p012-alarm-high-latency-use1
#
# Lưu ý: set-alarm-state chỉ đổi trạng thái tạm thời. Ở chu kỳ đánh giá kế tiếp CloudWatch
# tự đưa Alarm về đúng trạng thái theo số liệu thật (OK), nên script tự đặt lại OK luôn.
set -euo pipefail
REGION="${1:-us-west-2}"
ALARM="${2:-p012-alarm-endpoint-down-usw2}"
WAIT="${WAIT:-30}"

ddb() {
  aws dynamodb query --region us-east-1 --table-name p012-epmon-incident-history \
    --key-condition-expression "endpoint = :e" --expression-attribute-values '{":e":{"S":"target-site"}}' \
    --no-scan-index-forward --limit 3 \
    --query 'Items[].[startedAt.S,alarmName.S,type.S,checkerRegion.S,status.S,durationSec.N]' --output table
}

echo "== UTC $(date -u +%FT%TZ) · Account $(aws sts get-caller-identity --query Account --output text)"
echo "== 1. Đặt $ALARM ($REGION) = ALARM"
aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$ALARM" \
  --state-value ALARM --state-reason "W3 test: kiem tra SNS va incident-recorder"
echo "   chờ ${WAIT}s cho SNS gửi email và gọi Lambda..."; sleep "$WAIT"
ddb

echo "== 2. Đặt $ALARM ($REGION) = OK"
aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$ALARM" \
  --state-value OK --state-reason "W3 test: khoi phuc"
echo "   chờ ${WAIT}s..."; sleep "$WAIT"
ddb

echo "== 3. Log gần nhất của incident-recorder (us-east-1)"
aws logs tail /aws/lambda/p012-epmon-incident-recorder --region us-east-1 --since 5m --format short | tail -n 6 || true
echo "Mong đợi: dòng mới nhất status = CLOSED, có durationSec; hộp thư nhận 2 email (ALARM rồi OK)."
