#!/usr/bin/env bash
# Dọn dẹp TOÀN BỘ tài nguyên p012 ở 2 Region (chạy cuối mỗi buổi / sau khi nộp bài).
#   bash infra/cleanup.sh          # hỏi xác nhận
#   bash infra/cleanup.sh --yes    # không hỏi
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
    && echo "   ✔ đã xóa" || echo "   ! kiểm tra lại trên Console (CloudFormation → Events)"
done

echo "== 3. Xóa bucket artifacts, SSM Parameter, Log groups =="
for region in "$PRIMARY" "$SECONDARY"; do
  aws s3 rb "s3://p012-epmon-artifacts-$ACCOUNT-$region" --force --region "$region" 2>/dev/null || true
  aws ssm delete-parameter --region "$region" --name "$PARAM" 2>/dev/null && echo "   ✔ SSM $region" || true
  for lg in $(aws logs describe-log-groups --region "$region" --log-group-name-prefix /aws/lambda/p012-epmon \
                --query 'logGroups[].logGroupName' --output text 2>/dev/null); do
    aws logs delete-log-group --region "$region" --log-group-name "$lg" && echo "   ✔ $lg ($region)"
  done
done

echo "== 4. Kiểm tra còn sót tài nguyên có tag Project không =="
for region in "$PRIMARY" "$SECONDARY"; do
  echo "-- $region:"
  aws resourcegroupstaggingapi get-resources --region "$region" \
    --tag-filters Key=Project,Values=p012-aws-endpoint-monitor \
    --query 'ResourceTagMappingList[].ResourceARN' --output text
done
echo "Xong. Chụp ảnh màn hình này + Cost Explorer vào evidence/cost-cleanup/."
