# Minh chứng Tuần 3

## Lê Thị Thu Thảo (`24110328`)

Account: `922268089042` · Region: `us-east-1` · Cập nhật: 15/12/2026

| File | Nội dung |
| :-- | :-- |
| `thao-00-code-namespace-synced.png` | Code Lambda `status-publisher` đã đồng bộ sang namespace `P012/EndpointMonitor` và metric `EndpointUp` + Deploy thành công |
| `thao-01-put-metrics-cloudshell.png` | CloudShell đẩy dữ liệu metric `EndpointUp` và `LatencyMs` theo namespace mới `P012/EndpointMonitor` cho 2 Region (`us-east-1`, `us-west-2`) |
| `thao-02-status-updater-synced.png` | Kết quả Test Lambda sau khi đồng bộ namespace `P012/EndpointMonitor` |
| `thao-03-status-page-synced.png` | Kiểm tra S3 Bucket (`status.json` cập nhật lúc `10:25:17 15/12/2026`) sau khi đồng bộ |
| `thao-04-cw-dashboard-multiregion.png` | CloudWatch Dashboard `P012-MultiRegion-Endpoint-Dashboard` so sánh `LatencyMs` (kèm ngưỡng `1000 ms`) và `EndpointUp` giữa `us-east-1` và `us-west-2` |
| `thao-05-security-encryption.png` | Rà soát bảo mật S3 Bucket `p012-status-page-24110358-24110328`: bật Default encryption (`SSE-S3`) và `Bucket Key` |

## Phan Thị Thúy Trinh (`24110358`)

Account: `787188742486` · Region: `us-east-1`, `us-west-2` · Cập nhật: 16/12/2026

| File | Nội dung |
| :-- | :-- |
| `trinh-w3-01-account-concurrency.png` | Account, ARN `LabRole`, giới hạn concurrency của account (1000) |
| `trinh-w3-02-deploy-output.png` | Output `infra/deploy.sh`: checker 2 Region `up: 1`, link Website / Status Page / Dashboard |
| `trinh-w3-03-cfn-probe-2regions.png` | Stack `p012-epmon-primary` (us-east-1) và `p012-epmon-secondary` (us-west-2) `CREATE_COMPLETE` |
| `trinh-w3-04-sns-email-alert.png` | SNS `p012-epmon-alerts-topic` gửi email cảnh báo `ALARM` và `OK` |
| `trinh-w3-05-cw-alarms-2regions.png` | Alarm 2 Region (`endpoint-down`, `high-latency`, `checker-errors`) trạng thái `OK` |
| `trinh-w3-06-recorder-triggers.png` | `p012-epmon-incident-recorder` có 2 trigger SNS, role `LabRole`, reserved concurrency 5 |
| `trinh-w3-07-alarm-test-cloudshell.png` | `alarm-test.sh`: sự cố `OPEN` rồi `CLOSED` trong DynamoDB |
| `trinh-w3-08-sns-subscriptions.png` | Subscription email + Lambda `Confirmed`, us-west-2 gọi chéo về us-east-1 |
| `trinh-w3-09-dynamodb-incidents.png` | Bảng `p012-epmon-incident-history` có sự cố `CLOSED` |
| `trinh-w3-10-schedule-off.png` | Rule EventBridge 2 Region `DISABLED` |