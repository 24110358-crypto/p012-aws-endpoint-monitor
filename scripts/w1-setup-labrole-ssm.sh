#!/usr/bin/env bash
# Tuần 1 – Trinh: kiểm tra ARN LabRole và tạo SSM Parameter cấu hình endpoint ở 2 Region.
# Chạy trong AWS CloudShell, từ thư mục gốc của repo:   bash scripts/w1-setup-labrole-ssm.sh
#
# Trước khi chạy: sao chép config/endpoints-config.example.json -> config/endpoints-config.json
# và thay REPLACE_ME_WITH_FUNCTION_URL bằng URL thật của website của nhóm (KHÔNG chứa bí mật).
set -euo pipefail
cd "$(dirname "$0")/.."

PARAM="/p012/epmon/endpoints-config"
PROJECT_TAG="${PROJECT_TAG:-p012-aws-endpoint-monitor}"
OWNER_TAG="${OWNER_TAG:?Hãy đặt OWNER_TAG, ví dụ: export OWNER_TAG=phanthithuytrinh}"
CONFIG="config/endpoints-config.json"

[ -f "$CONFIG" ] || { echo "Thiếu $CONFIG (sao chép từ file .example.json)"; exit 1; }
if grep -q "REPLACE_ME" "$CONFIG"; then echo "Còn REPLACE_ME trong $CONFIG – hãy điền URL thật"; exit 1; fi
python3 -c "import json,sys; json.load(open('$CONFIG'))" || { echo "$CONFIG không phải JSON hợp lệ"; exit 1; }

echo "== Thông tin tài khoản (chụp ảnh đoạn này) =="
aws sts get-caller-identity --no-cli-pager
date -u +"UTC now: %FT%TZ"
echo "LabRole ARN: $(aws iam get-role --role-name LabRole --query 'Role.Arn' --output text)"

for REGION in us-east-1 us-west-2; do
  echo; echo "== Region: $REGION =="
  if aws ssm get-parameter --region "$REGION" --name "$PARAM" >/dev/null 2>&1; then
    echo "Đã tồn tại -> cập nhật giá trị và tag"
    aws ssm put-parameter --region "$REGION" --name "$PARAM" --type String --overwrite \
      --value "file://$CONFIG" --no-cli-pager
    aws ssm add-tags-to-resource --region "$REGION" --resource-type Parameter --resource-id "$PARAM" \
      --tags Key=Project,Value="$PROJECT_TAG" Key=Owner,Value="$OWNER_TAG"
  else
    aws ssm put-parameter --region "$REGION" --name "$PARAM" --type String --tier Standard \
      --description "p012 endpoints to monitor" --value "file://$CONFIG" \
      --tags Key=Project,Value="$PROJECT_TAG" Key=Owner,Value="$OWNER_TAG" --no-cli-pager
  fi
  echo "-- Giá trị đã lưu:"
  aws ssm get-parameter --region "$REGION" --name "$PARAM" --query 'Parameter.[Name,Version,Value]' --output text
  echo "-- Tag:"
  aws ssm list-tags-for-resource --region "$REGION" --resource-type Parameter --resource-id "$PARAM" \
    --query 'TagList' --output table
done
echo; echo "Xong. Chụp ảnh từng Region (thấy Account ID, Region, giờ) vào evidence/w1/."
