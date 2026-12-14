# p012 – AWS Endpoint Monitor (Website Uptime Monitoring and Status Page)

**Môn học:** Cloud Computing – HK1 2026–2027  
**GVHD:** Huỳnh Xuân Phụng  
**Nhóm:**
- Phan Thị Thúy Trinh – 24110358
- Lê Thị Thu Thảo – 24110328

## Giới thiệu
Nhóm xây dựng hệ thống Serverless để kiểm tra website định kỳ từ 2 Region (us-east-1, us-west-2). Hệ thống đo độ trễ, mã HTTP, gửi email khi website lỗi, lưu lịch sử sự cố vào DynamoDB và hiển thị Status Page trên S3.

## Dịch vụ sử dụng
| Dịch vụ | Dùng để |
| --- | --- |
| Lambda | Checker ở 2 Region, ghi sự cố, cập nhật Status Page |
| EventBridge | Chạy checker mỗi 5 phút |
| CloudWatch | Lưu metric `EndpointUp`, `LatencyMs`, tạo Alarm và Dashboard |
| SNS | Gửi email cảnh báo (`p012-epmon-alerts-topic`) |
| DynamoDB | Lưu lịch sử sự cố (`p012-epmon-incident-history`) |
| S3 | Chứa Status Page (`index.html`, `status.json`) |
| SSM Parameter Store | Lưu danh sách website cần kiểm tra (`/p012/epmon/endpoints-config`) |
| CloudFormation | Dựng và xóa hệ thống |

## Phân công

| Thành viên | Phụ trách |
| --- | --- |
| Trinh | Kiến trúc, SSM, Lambda checker, EventBridge, CloudWatch Alarm, SNS, script dọn dẹp |
| Thảo | DynamoDB, Lambda status publisher, S3 Status Page, Dashboard, script deploy |

## Cấu trúc thư mục

```text
p012-aws-endpoint-monitor/
├── architecture/      # sơ đồ kiến trúc (.drawio, .png)
├── config/            # file cấu hình endpoint 
├── scripts/           # script tạo SSM Parameter ở 2 Region
├── src/               # code Lambda
│   ├── checker/           # kiểm tra endpoint, đẩy metric
│   ├── target-site/       # website mục tiêu
│   └── status-publisher/  # ghi status.json lên S3
├── frontend/          # Status Page
├── infra/             # CloudFormation, deploy, cleanup
├── test-scripts/      # script kiểm tra trạng thái hệ thống
├── tests/             # unit test cho Lambda
├── docs/              # ghi chú kỹ thuật, quy chuẩn tag, worklog
└── evidence/          # ảnh minh chứng theo tuần (w1-w4)
```

## Tiến độ

- [x] Tuần 1: Nghiên cứu dịch vụ, vẽ sơ đồ v1, tạo repo, kiểm tra LabRole, tạo SSM ở 2 Region
- [x] Tuần 2: Lambda checker, EventBridge, DynamoDB, Status Page
- [ ] Tuần 3: Alarm, SNS, Dashboard, CloudFormation
- [ ] Tuần 4: Kiểm thử, chi phí, dọn dẹp, báo cáo
