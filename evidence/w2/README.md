# Minh chứng Tuần 2

## Lê Thị Thu Thảo (`24110328`)

Account: `922268089042` · Region: `us-east-1` · Ngày chụp: 13/12/2026

| File | Nội dung |
| :-- | :-- |
| `thao-01-lambda-status-updater.png` | Lambda `p012-epmon-status-updater` (dùng `LabRole`, 4 Environment variables `BUCKET_NAME`, `REGIONS`, `SSM_PARAM`, `TABLE_NAME`) |
| `thao-02-lambda-test-succeeded.png` | Kết quả chạy Test hàm `p012-epmon-status-updater` thành công (`Succeeded`, trả về JSON trạng thái, 128 MB) |
| `thao-03-eventbridge-updater.png` | EventBridge Scheduled rule `p012-epmon-status-updater-schedule` (`Enabled`, Target gọi Lambda `p012-epmon-status-updater`) |
| `thao-04-dynamodb-incidents.png` | Dữ liệu sự cố thử nghiệm `target-site` (`DOWN`, `CLOSED`, `180s`, `us-east-1`) trong bảng DynamoDB `p012-epmon-incident-history` |
| `thao-05-s3-status-json.png` | S3 Bucket `p012-status-page-24110358-24110328` chứa đủ `index.html` và `status.json` tự động cập nhật |
| `thao-06-status-page-live.png` | Trang S3 Static Status Page chạy live: banner xanh, độ trễ 2 Region (`us-east-1`: 142 ms, `us-west-2`: 218 ms) và bảng *Sự cố gần đây* từ DynamoDB |
| `thao-07-log-retention-7days.png` | Tối ưu chi phí: cấu hình CloudWatch Log Retention `1 week` (7 ngày) cho `/aws/lambda/p012-epmon-status-updater` |

## Phan Thị Thúy Trinh (`24110358`)

Account: `787188742486` · Region: `us-east-1`, `us-west-2` · Ngày chụp: 14/12/2026

| File | Nội dung |
| :-- | :-- |
| `trinh-01-target-site-url.png` | Function URL của Lambda `p012-epmon-target-site` trả về `"status": "OK"` |
| `trinh-02-lambda-checker-use1.png` | Test `p012-epmon-checker-use1` (us-east-1, `LabRole`) thành công, `up = 2` |
| `trinh-03-lambda-checker-usw2.png` | Test `p012-epmon-checker-usw2` (us-west-2, `LabRole`) thành công, `up = 2` |
| `trinh-04-eventbridge-2regions.png` | Scheduled rule `p012-epmon-schedule-use1` và `-usw2`, `rate(5 minutes)`, `Enabled` |
| `trinh-05-cw-metrics-use1.png` | CloudWatch `P012/EndpointMonitor` → `EndpointUp`, `LatencyMs` có dữ liệu ở us-east-1 |
| `trinh-06-cw-metrics-usw2.png` | CloudWatch `P012/EndpointMonitor` → `EndpointUp`, `LatencyMs` có dữ liệu ở us-west-2 |
