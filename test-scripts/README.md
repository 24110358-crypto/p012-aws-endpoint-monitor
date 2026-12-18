# Hướng dẫn kiểm thử hệ thống (`test-scripts/`)

Chạy các script từ thư mục gốc của repo trên **AWS CloudShell** (sau khi đã triển khai hệ thống bằng `infra/deploy.sh` và xác nhận email SNS).

---

## 1. Kiểm thử nhanh chuỗi Alarm → SNS → Incident Recorder → DynamoDB (`alarm-test.sh`)

Script [`test-scripts/alarm-test.sh`](./alarm-test.sh) dùng `aws cloudwatch set-alarm-state` để kích hoạt thủ công 1 CloudWatch Alarm sang `ALARM`, chờ 30 giây, truy vấn bảng DynamoDB `p012-epmon-incident-history`, sau đó đưa Alarm về `OK`, chờ 30 giây và truy vấn lại. Cách này giúp kiểm chứng vòng đời sự cố `OPEN` → `CLOSED` và gửi email SNS chỉ trong ~1 phút mà không cần chờ nhiều chu kỳ EventBridge.

### Cách chạy

```bash
# Chạy mặc định: test Alarm p012-alarm-endpoint-down-usw2 ở us-west-2
bash test-scripts/alarm-test.sh

# Hoặc chỉ định Region và tên Alarm bất kỳ:
bash test-scripts/alarm-test.sh us-east-1 p012-alarm-endpoint-down-use1
bash test-scripts/alarm-test.sh us-west-2 p012-alarm-high-latency-usw2
```

### Tham số

| Tham số | Mặc định | Ý nghĩa |
| :--- | :--- | :--- |
| `$1` (`REGION`) | `us-west-2` | AWS Region chứa Alarm cần test (`us-east-1` hoặc `us-west-2`) |
| `$2` (`ALARM`) | `p012-alarm-endpoint-down-usw2` | Tên CloudWatch Alarm cần chuyển trạng thái |

### Kết quả mong đợi

1. Sau bước `1. <ALARM> -> ALARM` (~30 giây):
   - Hộp thư nhận email thông báo `ALARM` từ SNS `p012-epmon-alerts-topic`.
   - Bảng DynamoDB `p012-epmon-incident-history` xuất hiện 1 dòng mới có `status = OPEN` (cột `durationSec` rỗng).
2. Sau bước `2. <ALARM> -> OK` (~30 giây):
   - Hộp thư nhận email thông báo `OK`.
   - Bản ghi DynamoDB tương ứng chuyển thành `status = CLOSED` và tự động tính `durationSec` (~30–35 giây).

---

## 2. Kịch bản kiểm thử chịu lỗi End-to-End (Tuần 4)

Khi test chịu lỗi thực tế qua website mục tiêu (`p012-epmon-target-site`), nên deploy với `SCHEDULE_MINUTES=1` để Alarm phản ứng trong ~2–3 phút thay vì ~10–15 phút.
Sau khi test xong, deploy lại với `SCHEDULE_MINUTES=5`, tạm dừng lịch bằng `bash infra/schedule.sh off`, hoặc dọn dẹp bằng `bash infra/cleanup.sh`.

| TC | Mục tiêu | Lệnh | Kết quả mong đợi | Minh chứng (`evidence/w4/`) |
| :-- | :-- | :-- | :-- | :-- |
| TC1 | Hệ thống bình thường | `bash test-scripts/status.sh --now` | Alarm `OK`, status.json `operational`, Status Page xanh | `tc1-normal.png` |
| TC2 | Major Outage | `bash test-scripts/simulate.sh down` | Sau 2 chu kỳ: Alarm `down-*` ở **cả 2 Region** = `ALARM`; 2 email; 2 dòng `OPEN` trong DynamoDB; Status Page đỏ "Gián đoạn nghiêm trọng" | `tc2-alarm.png`, `tc2-email.png`, `tc2-ddb.png`, `tc2-page.png` |
| TC3 | Partial Outage | `bash test-scripts/simulate.sh down-us-west-2` | Chỉ Alarm `us-west-2` = `ALARM`; Status Page cam "Gián đoạn một phần" | `tc3-*.png` |
| TC4 | Degraded | `bash test-scripts/simulate.sh slow 1500` | `LatencyMs` > 1000; Alarm `high-latency-*` = `ALARM`; Status Page cam "Hiệu năng giảm" | `tc4-*.png` |
| TC5 | Khôi phục | `bash test-scripts/simulate.sh ok` | Alarm về `OK`; email OK; sự cố chuyển `CLOSED` có `durationSec` | `tc5-*.png` |
| TC6 | Checker hỏng | Console SSM: sửa giá trị parameter us-west-2 thành `{}` rồi `status.sh --now` | Alarm `p012-alarm-checker-errors-usw2` = `ALARM`. **Nhớ khôi phục** bằng `bash scripts/w1-setup-labrole-ssm.sh` | `tc6-*.png` |

Mỗi ảnh phải thấy **Account ID, Region, giờ**. Ghi giờ bắt đầu/kết thúc từng TC vào báo cáo để so với `startedAt`/`endedAt` trong DynamoDB.
