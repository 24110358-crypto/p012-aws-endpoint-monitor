#!/usr/bin/env bash
# Tuần 3 – Triển khai toàn bộ hệ thống bằng CloudFormation lên 2 Region.
# Chạy trong AWS CloudShell, từ thư mục gốc repo:
#
#   export OWNER_TAG=phanthithuytrinh
#   export ALERT_EMAIL=trinh@example.com
#   export ALERT_EMAIL_2=thao@example.com      # tùy chọn
#   export SCHEDULE_MINUTES=5                  # 1 khi demo/test
#   bash infra/deploy.sh
set -euo pipefail
cd "$(dirname "$0")/.."

PRIMARY=us-east-1
SECONDARY=us-west-2
PROJECT_TAG="${PROJECT_TAG:-p012-aws-endpoint-monitor}"
OWNER_TAG="${OWNER_TAG:?Hãy đặt OWNER_TAG, ví dụ: export OWNER_TAG=phanthithuytrinh}"
ALERT_EMAIL="${ALERT_EMAIL:?Hãy đặt ALERT_EMAIL, ví dụ: export ALERT_EMAIL=ban@gmail.com}"
ALERT_EMAIL_2="${ALERT_EMAIL_2:-}"
SCHEDULE_MINUTES="${SCHEDULE_MINUTES:-5}"
CONFIG="config/endpoints-config.json"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
mkdir -p build

echo "== Account: $ACCOUNT · UTC: $(date -u +%FT%TZ) · Schedule: ${SCHEDULE_MINUTES} phút =="

ensure_artifact_bucket() {   # bucket chứa code Lambda đã đóng gói (mỗi Region một bucket)
  local region=$1 bucket="p012-epmon-artifacts-$ACCOUNT-$1"
  if ! aws s3api head-bucket --bucket "$bucket" 2>/dev/null; then
    if [ "$region" = "us-east-1" ]; then
      aws s3api create-bucket --bucket "$bucket" --region "$region" >/dev/null
    else
      aws s3api create-bucket --bucket "$bucket" --region "$region" \
        --create-bucket-configuration LocationConstraint="$region" >/dev/null
    fi
    aws s3api put-bucket-tagging --bucket "$bucket" \
      --tagging "TagSet=[{Key=Project,Value=$PROJECT_TAG},{Key=Owner,Value=$OWNER_TAG}]"
  fi
  echo "$bucket"
}

deploy_stack() {   # $1 = region, $2 = primary|secondary
  local region=$1 role=$2 bucket
  bucket=$(ensure_artifact_bucket "$region")
  echo; echo "== [$region] Đóng gói code Lambda -> s3://$bucket =="
  aws cloudformation package --region "$region" --template-file infra/template.yaml \
    --s3-bucket "$bucket" --s3-prefix "p012-epmon" \
    --output-template-file "build/packaged-$region.yaml" >/dev/null
  echo "== [$region] Deploy stack p012-epmon-$role (mất 1–3 phút) =="
  aws cloudformation deploy --region "$region" --stack-name "p012-epmon-$role" \
    --template-file "build/packaged-$region.yaml" \
    --parameter-overrides StackRole="$role" AlertEmail="$ALERT_EMAIL" AlertEmail2="$ALERT_EMAIL_2" \
        ScheduleMinutes="$SCHEDULE_MINUTES" PrimaryRegion="$PRIMARY" SecondaryRegion="$SECONDARY" \
    --tags Project="$PROJECT_TAG" Owner="$OWNER_TAG" \
    --no-fail-on-empty-changeset
}

output() {   # $1 = region, $2 = stack, $3 = OutputKey
  aws cloudformation describe-stacks --region "$1" --stack-name "$2" \
    --query "Stacks[0].Outputs[?OutputKey=='$3'].OutputValue" --output text
}

# 1) Stack chính (us-east-1): target-site, checker, SNS, Alarm, DynamoDB, recorder, S3, status-updater, Dashboard
deploy_stack "$PRIMARY" primary
TARGET_URL=$(output "$PRIMARY" p012-epmon-primary TargetSiteUrl)
BUCKET=$(output "$PRIMARY" p012-epmon-primary StatusBucketName)
PAGE_URL=$(output "$PRIMARY" p012-epmon-primary StatusPageUrl)

# 2) Cấu hình endpoint: tự điền URL target-site nếu file còn REPLACE_ME hoặc chưa có
if [ ! -f "$CONFIG" ]; then cp config/endpoints-config.example.json "$CONFIG"; fi
if grep -q "REPLACE_ME" "$CONFIG"; then
  sed -i "s#REPLACE_ME_WITH_FUNCTION_URL#${TARGET_URL}#" "$CONFIG"
  echo "Đã điền URL target-site vào $CONFIG: $TARGET_URL"
fi
OWNER_TAG="$OWNER_TAG" PROJECT_TAG="$PROJECT_TAG" bash scripts/w1-setup-labrole-ssm.sh   # ghi SSM ở cả 2 Region

# 3) Stack phụ (us-west-2): checker, SNS (gọi recorder ở us-east-1), Alarm
deploy_stack "$SECONDARY" secondary

# 4) Upload Status Page và chạy thử một vòng
echo; echo "== Upload frontend/index.html -> s3://$BUCKET =="
aws s3 cp frontend/index.html "s3://$BUCKET/index.html" --content-type "text/html; charset=utf-8" \
  --cache-control "no-cache" --region "$PRIMARY"

echo "== Chạy checker ở 2 Region + status-updater ngay một lần =="
for r in "$PRIMARY" "$SECONDARY"; do
  aws lambda invoke --region "$r" --function-name p012-epmon-checker "build/checker-$r.json" >/dev/null
  echo "[$r] $(cat "build/checker-$r.json")"
done
aws lambda invoke --region "$PRIMARY" --function-name p012-epmon-status-updater build/status.json >/dev/null

cat <<EOF

================= XONG =================
Website của nhóm (target) : $TARGET_URL
Status Page               : $PAGE_URL
Dashboard                 : $(output "$PRIMARY" p012-epmon-primary DashboardUrl)

VIỆC CẦN LÀM NGAY: mở hộp thư (kể cả Spam) của $ALERT_EMAIL ${ALERT_EMAIL_2:+và $ALERT_EMAIL_2}
và bấm "Confirm subscription" cho CẢ 2 email từ us-east-1 và us-west-2 (tổng 2 thư / người).
Chụp ảnh minh chứng vào evidence/w3/.
EOF
