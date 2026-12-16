#!/usr/bin/env bash
# Xoa het tai nguyen p012 o 2 Region (chay cuoi ky de khong ton budget Lab)
# Cach chay: bash infra/cleanup.sh   (them --yes de bo qua buoc hoi)
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

PRIMARY=us-east-1
SECONDARY=us-west-2
PARAM="/p012/epmon/endpoints-config"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)

if [ "${1:-}" != "--yes" ]; then
  read -r -p "Xóa toàn bộ tài nguyên p012 trong account $ACCOUNT? Gõ 'yes' để tiếp tục: " ans
  [ "$ans" = "yes" ] || { echo "Đã hủy."; exit 0; }
fi

echo "== 1. Làm rỗng bucket Status Page (CloudFormation không xóa được bucket còn file) =="
aws s3 rm "s3://p012-status-page-$ACCOUNT" --recursive --region "$PRIMARY" 2>/dev/null || true

echo "== 2. Xóa stack (secondary trước, primary sau) =="
for pair in "$SECONDARY:secondary" "$PRIMARY:primary"; do
  region=${pair%%:*}; role=${pair##*:}
  aws cloudformation delete-stack --region "$region" --stack-name "p012-epmon-$role" 2>/dev/null
  echo "   đang chờ p012-epmon-$role ($region) bị xóa..."
  aws cloudformation wait stack-delete-complete --region "$region" --stack-name "p012-epmon-$role" 2>/dev/null \
    && echo "   OK đã xóa" || echo "   LOI: kiểm tra lại trên Console (CloudFormation → Events)"
done

echo "== 3. Xóa tài nguyên tạo tay (Console) ở tuần 1–2 còn sót, nếu có =="
# Tài nguyên tạo bằng Console không thuộc stack nên delete-stack không xóa, và sẽ làm
# CloudFormation báo "already exists" khi dựng lại -> xóa theo đúng tên chuẩn.
for region in "$PRIMARY" "$SECONDARY"; do
  for rule in $(aws events list-rules --region "$region" --name-prefix p012-epmon- --query 'Rules[].Name' --output text 2>/dev/null); do
    ids=$(aws events list-targets-by-rule --region "$region" --rule "$rule" --query 'Targets[].Id' --output text)
    [ -n "$ids" ] && aws events remove-targets --region "$region" --rule "$rule" --ids $ids >/dev/null
    aws events delete-rule --region "$region" --name "$rule" && echo "   OK rule $rule ($region)"
  done
  for fn in $(aws lambda list-functions --region "$region" --query 'Functions[?starts_with(FunctionName, `p012-epmon-`)].FunctionName' --output text 2>/dev/null); do
    aws lambda delete-function --region "$region" --function-name "$fn" && echo "   OK lambda $fn ($region)"
  done
  alarms=$(aws cloudwatch describe-alarms --region "$region" --alarm-name-prefix p012-alarm- --query 'MetricAlarms[].AlarmName' --output text 2>/dev/null)
  [ -n "$alarms" ] && aws cloudwatch delete-alarms --region "$region" --alarm-names $alarms && echo "   OK alarm $alarms ($region)"
  aws sns delete-topic --region "$region" --topic-arn "arn:aws:sns:$region:$ACCOUNT:p012-epmon-alerts-topic" 2>/dev/null || true
done
aws dynamodb delete-table --region "$PRIMARY" --table-name p012-epmon-incident-history >/dev/null 2>&1 \
  && echo "   OK DynamoDB p012-epmon-incident-history" || true
aws cloudwatch delete-dashboards --region "$PRIMARY" --dashboard-names P012-MultiRegion-Endpoint-Dashboard 2>/dev/null || true

echo "== 4. Xóa bucket artifacts, SSM Parameter, Log groups =="
for region in "$PRIMARY" "$SECONDARY"; do
  aws s3 rb "s3://p012-epmon-artifacts-$ACCOUNT-$region" --force --region "$region" 2>/dev/null || true
  aws ssm delete-parameter --region "$region" --name "$PARAM" 2>/dev/null && echo "   OK SSM $region" || true
  for lg in $(aws logs describe-log-groups --region "$region" --log-group-name-prefix /aws/lambda/p012-epmon \
                --query 'logGroups[].logGroupName' --output text 2>/dev/null); do
    aws logs delete-log-group --region "$region" --log-group-name "$lg" && echo "   OK $lg ($region)"
  done
done

echo "== 5. Kiểm tra còn sót tài nguyên có tag Project không =="
for region in "$PRIMARY" "$SECONDARY"; do
  echo "-- $region:"
  aws resourcegroupstaggingapi get-resources --region "$region" \
    --tag-filters Key=Project,Values=P012-EndpointMonitor \
    --query 'ResourceTagMappingList[].ResourceARN' --output text
done
echo "Hoàn tất dọn dẹp tài nguyên p012."
