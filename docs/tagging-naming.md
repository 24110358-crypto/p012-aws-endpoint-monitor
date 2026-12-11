# Quy chuẩn Tagging / Naming
Thống nhất giữa Phan Thị Thúy Trinh và Lê Thị Thu Thảo 

## Tag bắt buộc
| Key | Value | Ghi chú |
| --- | --- | --- |
| Project | `P012-EndpointMonitor` | Giống nhau cho cả nhóm |
| Owner | `24110358-24110328` | MSSV Trinh - MSSV Thảo |

## Quy tắc đặt tên
- Tiền tố chung `p012-epmon-`, chữ thường, nối bằng dấu gạch ngang.
- Tài nguyên tạo ở từng Region thêm đuôi `-use1` (us-east-1) hoặc `-usw2` (us-west-2).
- Tên S3 bucket không được có chữ in hoa, dấu `_` hay `< >`.

| Loại | Tên | Phụ trách | Tình trạng |
| --- | --- | --- | --- |
| SSM Parameter | `/p012/epmon/endpoints-config` (2 Region) | Trinh | Đã tạo – Tuần 1 |
| Lambda checker | `p012-epmon-checker-use1`, `p012-epmon-checker-usw2` | Trinh | Tuần 2 |
| EventBridge rule | `p012-epmon-schedule-use1`, `p012-epmon-schedule-usw2` | Trinh | Tuần 2 |
| CloudWatch namespace | `P012/EndpointMonitor` | Trinh | Tuần 2 |
| CloudWatch Alarm | `p012-alarm-endpoint-down-use1`, `p012-alarm-endpoint-down-usw2`, `p012-alarm-high-latency-use1` | Trinh | Tuần 3 |
| SNS topic | `p012-epmon-alerts-topic` | Trinh | Tuần 3 |
| Lambda ghi sự cố | `p012-epmon-incident-recorder` | Trinh | Tuần 3 |
| DynamoDB | `p012-epmon-incident-history` | Thảo | Tuần 1–2 |
| Lambda publisher | `p012-epmon-status-publisher` | Thảo | Tuần 2 |
| S3 bucket | `p012-status-page-24110358-24110328` | Thảo | Tuần 1–2 |
| CloudWatch Dashboard | `P012-MultiRegion-Endpoint-Dashboard` | Thảo | Tuần 3 |

## Kiểm tra tag bằng CloudShell

```bash
aws resourcegroupstaggingapi get-resources --region us-east-1 \
  --tag-filters Key=Project,Values=P012-EndpointMonitor --no-cli-pager
aws resourcegroupstaggingapi get-resources --region us-west-2 \
  --tag-filters Key=Project,Values=P012-EndpointMonitor --no-cli-pager
```


## Schema DynamoDB & Status Page (thống nhất)
- **Bảng `p012-epmon-incident-history`:** Partition Key `endpoint` (String), Sort Key `startedAt` (String, ISO-8601 UTC), Capacity mode: `On-Demand`.
- **Các thuộc tính sự cố:** `alarmName`, `checkerRegion`, `type` (`DOWN`/`SLOW`), `status` (`OPEN`/`CLOSED`), `endedAt`, `durationSec`, `reason`.
- **File `status.json` trên S3:** Gồm `generatedAt`, `overall`, danh sách `endpoints` theo 2 Region (`us-east-1`, `us-west-2`) và mảng `incidents`.
