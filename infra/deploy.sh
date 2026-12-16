#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

PRIMARY=us-east-1
SECONDARY=us-west-2
PROJECT_TAG="${PROJECT_TAG:-P012-EndpointMonitor}"
OWNER_TAG="${OWNER_TAG:-24110358-24110328}"
ALERT_EMAIL="${ALERT_EMAIL:?Chua dat ALERT_EMAIL}"
ALERT_EMAIL_2="${ALERT_EMAIL_2:-}"
SCHEDULE_MINUTES="${SCHEDULE_MINUTES:-5}"
CONFIG="config/endpoints-config.json"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
mkdir -p build

echo "Account: $ACCOUNT"

tao_bucket_code() {
  local region=$1
  local bucket="p012-epmon-artifacts-$ACCOUNT-$region"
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

deploy_stack() {
  local region=$1
  local role=$2
  local bucket
  bucket=$(tao_bucket_code "$region")

  echo "[$region] package"
  aws cloudformation package --region "$region" --template-file infra/template.yaml \
    --s3-bucket "$bucket" --s3-prefix "p012-epmon" \
    --output-template-file "build/packaged-$region.yaml" >/dev/null

  echo "[$region] deploy p012-epmon-$role"
  aws cloudformation deploy --region "$region" --stack-name "p012-epmon-$role" \
    --template-file "build/packaged-$region.yaml" \
    --parameter-overrides StackRole="$role" AlertEmail="$ALERT_EMAIL" AlertEmail2="$ALERT_EMAIL_2" \
        ScheduleMinutes="$SCHEDULE_MINUTES" PrimaryRegion="$PRIMARY" SecondaryRegion="$SECONDARY" \
    --tags Project="$PROJECT_TAG" Owner="$OWNER_TAG" \
    --no-fail-on-empty-changeset
}

lay_output() {
  aws cloudformation describe-stacks --region "$1" --stack-name "$2" \
    --query "Stacks[0].Outputs[?OutputKey=='$3'].OutputValue" --output text
}

deploy_stack "$PRIMARY" primary
TARGET_URL=$(lay_output "$PRIMARY" p012-epmon-primary TargetSiteUrl)
BUCKET=$(lay_output "$PRIMARY" p012-epmon-primary StatusBucketName)
PAGE_URL=$(lay_output "$PRIMARY" p012-epmon-primary StatusPageUrl)

# Luon ghi URL hien tai cua target-site vao config (URL doi moi lan stack bi xoa va dung lai)
[ -f "$CONFIG" ] || cp config/endpoints-config.example.json "$CONFIG"
python3 - "$CONFIG" "$TARGET_URL" <<'PY'
import json, sys
path, url = sys.argv[1], sys.argv[2]
cfg = json.load(open(path))
for ep in cfg["endpoints"]:
    if ep.get("name") == "target-site":
        ep["url"] = url
json.dump(cfg, open(path, "w"), indent=2)
PY
OWNER_TAG="$OWNER_TAG" PROJECT_TAG="$PROJECT_TAG" bash scripts/w1-setup-labrole-ssm.sh

deploy_stack "$SECONDARY" secondary

for f in index.html:text/html style.css:text/css app.js:application/javascript; do
  [ -f "frontend/${f%%:*}" ] || continue      # repo co the chi co index.html
  aws s3 cp "frontend/${f%%:*}" "s3://$BUCKET/${f%%:*}" --content-type "${f#*:}; charset=utf-8" \
    --cache-control "no-cache" --region "$PRIMARY"
done

for pair in "$PRIMARY:use1" "$SECONDARY:usw2"; do
  r=${pair%%:*}
  aws lambda invoke --region "$r" --function-name "p012-epmon-checker-${pair##*:}" "build/checker-$r.json" >/dev/null
  echo "[$r] $(cat "build/checker-$r.json")"
done
aws lambda invoke --region "$PRIMARY" --function-name p012-epmon-status-publisher build/status.json >/dev/null

# Log Lambda chi giu 7 ngay cho do ton budget Lab
for r in "$PRIMARY" "$SECONDARY"; do
  for lg in $(aws logs describe-log-groups --region "$r" --log-group-name-prefix /aws/lambda/p012-epmon \
                --query 'logGroups[].logGroupName' --output text); do
    aws logs put-retention-policy --region "$r" --log-group-name "$lg" --retention-in-days 7
  done
done

echo
echo "!!! Mo email (ca thu muc Spam) va bam 'Confirm subscription' cho 2 email AWS Notification (us-east-1 va us-west-2)."
echo "Website: $TARGET_URL"
echo "Status Page: $PAGE_URL"
echo "Dashboard: $(lay_output "$PRIMARY" p012-epmon-primary DashboardUrl)"