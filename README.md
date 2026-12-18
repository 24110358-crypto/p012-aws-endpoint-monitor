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
├── config/            # file cấu hình endpoint mẫu
├── scripts/           # script tạo SSM Parameter ở 2 Region
├── src/               # code Lambda
│   ├── checker/           # kiểm tra endpoint, đẩy metric EndpointUp/LatencyMs
│   ├── incident-recorder/ # nhận SNS từ Alarm, ghi sự cố OPEN/CLOSED vào DynamoDB
│   ├── target-site/       # website mục tiêu (hỗ trợ giả lập down/slow)
│   └── status-publisher/  # tổng hợp CloudWatch + DynamoDB, ghi status.json lên S3
├── frontend/          # Status Page tĩnh (index.html)
├── infra/             # CloudFormation (template.yaml), deploy.sh, cleanup.sh, schedule.sh, dashboard.json
├── test-scripts/      # script kiểm thử alarm-test.sh, simulate.sh, status.sh & hướng dẫn
├── tests/             # unit test cho Lambda (unittest + moto)
├── docs/              # ghi chú kỹ thuật, quy chuẩn tag, worklog, nhật ký AI, báo cáo
└── evidence/          # ảnh minh chứng theo tuần (w1-w4, cost-cleanup)
```

## Hướng dẫn triển khai, kiểm thử và dọn dẹp (AWS CloudShell)

Tất cả script tuân thủ ràng buộc AWS Academy Learner Lab: chỉ dùng `us-east-1` & `us-west-2`, dùng sẵn `LabRole`, giới hạn `ReservedConcurrentExecutions = 5` (≤ 10), và gắn đủ tag `Project=P012-EndpointMonitor`, `Owner=24110358-24110328`.

### 1. Clone repo & triển khai 2 Region (CloudFormation)

```bash
git clone https://github.com/24110358-crypto/p012-aws-endpoint-monitor.git
cd p012-aws-endpoint-monitor

# Triển khai stack p012-epmon-primary (us-east-1) và p012-epmon-secondary (us-west-2)
# Đặt SCHEDULE_MINUTES=1 khi kiểm thử/demo để Alarm phản ứng nhanh (~2–3 phút), mặc định là 5
ALERT_EMAIL="email-sv1@example.com" \
ALERT_EMAIL_2="email-sv2@example.com" \
SCHEDULE_MINUTES=5 \
bash infra/deploy.sh
```

Sau khi deploy xong, mở hộp thư (kể cả Spam) bấm **Confirm subscription** cho 2 email SNS (`us-east-1` và `us-west-2`). Script sẽ in ra URL của `target-site`, **Status Page (S3)** và **CloudWatch Dashboard**.

### 2. Kiểm thử hệ thống

- **Kiểm thử nhanh vòng đời sự cố `OPEN` → `CLOSED` & email SNS (~1 phút)** bằng [`test-scripts/alarm-test.sh`](./test-scripts/alarm-test.sh):
  ```bash
  bash test-scripts/alarm-test.sh
  # Hoặc chỉ định Region & tên Alarm khác:
  bash test-scripts/alarm-test.sh us-east-1 p012-alarm-endpoint-down-use1
  ```
- **Kiểm thử chịu lỗi thực tế (TC1–TC6)** qua `target-site` (xem chi tiết tại [`test-scripts/README.md`](./test-scripts/README.md)):
  ```bash
  bash test-scripts/status.sh --now              # Chạy checker 2 Region + cập nhật status.json ngay
  bash test-scripts/simulate.sh down             # TC2: Major Outage (cả 2 Region Down)
  bash test-scripts/simulate.sh down-us-west-2   # TC3: Partial Outage (chỉ us-west-2 Down)
  bash test-scripts/simulate.sh slow 1500        # TC4: Degraded (độ trễ ~1500 ms > 1000 ms)
  bash test-scripts/simulate.sh ok               # TC5: Khôi phục về trạng thái bình thường
  ```
- **Chạy Unit Test cục bộ** (cần `boto3` và `moto`):
  ```bash
  python3 -m unittest tests/test_lambdas.py
  ```

### 3. Tạm dừng lịch chạy cuối buổi (tiết kiệm ngân sách Lab)

```bash
bash infra/schedule.sh off   # Tắt toàn bộ EventBridge rules ở 2 Region
bash infra/schedule.sh on    # Bật lại khi cần chạy kiểm thử/demo
```

### 4. Dọn dẹp toàn bộ tài nguyên

```bash
bash infra/cleanup.sh        # Nhập 'yes' để xác nhận xóa (hoặc truyền --yes)
```

Script tự động làm rỗng S3 Status Page, xóa 2 stack CloudFormation (`secondary` trước, `primary` sau), xóa tài nguyên tạo tay (nếu còn), SSM Parameter, Log groups, rồi kiểm tra lại bằng `resourcegroupstaggingapi` ở cả 2 Region để đảm bảo không còn sót tài nguyên mang tag `Project=P012-EndpointMonitor`.

## Tiến độ

- [x] Tuần 1: Nghiên cứu dịch vụ, vẽ sơ đồ v1, tạo repo, kiểm tra LabRole, tạo SSM ở 2 Region
- [x] Tuần 2: Lambda checker, EventBridge, DynamoDB, Status Page
- [x] Tuần 3: Alarm, SNS, Dashboard, CloudFormation
- [ ] Tuần 4: Kiểm thử, chi phí, dọn dẹp, báo cáo
