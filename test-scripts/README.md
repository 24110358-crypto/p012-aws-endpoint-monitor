# Kịch bản kiểm thử (Tuần 4)

Khi test nên deploy với `SCHEDULE_MINUTES=1` để Alarm phản ứng trong ~2–3 phút thay vì ~10–15 phút.
Sau khi test xong, deploy lại với `SCHEDULE_MINUTES=5` hoặc chạy `infra/cleanup.sh`.

| TC | Mục tiêu | Lệnh | Kết quả mong đợi | Minh chứng (`evidence/w4/`) |
| :-- | :-- | :-- | :-- | :-- |
| TC1 | Hệ thống bình thường | `bash test-scripts/status.sh --now` | Alarm `OK`, status.json `operational`, Status Page xanh | `tc1-normal.png` |
| TC2 | Major Outage | `bash test-scripts/simulate.sh down` | Sau 2 chu kỳ: Alarm `down-*` ở **cả 2 Region** = `ALARM`; 2 email; 2 dòng `OPEN` trong DynamoDB; Status Page đỏ "Gián đoạn nghiêm trọng" | `tc2-alarm.png`, `tc2-email.png`, `tc2-ddb.png`, `tc2-page.png` |
| TC3 | Partial Outage | `bash test-scripts/simulate.sh down-us-west-2` | Chỉ Alarm `us-west-2` = `ALARM`; Status Page cam "Gián đoạn một phần" | `tc3-*.png` |
| TC4 | Degraded | `bash test-scripts/simulate.sh slow 1500` | `LatencyMs` > 1000; Alarm `high-latency-*` = `ALARM`; Status Page cam "Hiệu năng giảm" | `tc4-*.png` |
| TC5 | Khôi phục | `bash test-scripts/simulate.sh ok` | Alarm về `OK`; email OK; sự cố chuyển `CLOSED` có `durationSec` | `tc5-*.png` |
| TC6 | Checker hỏng | Console SSM: sửa giá trị parameter us-west-2 thành `{}` rồi `status.sh --now` | Alarm `p012-alarm-checker-errors-usw2` = `ALARM`. **Nhớ khôi phục** bằng `bash scripts/w1-setup-labrole-ssm.sh` | `tc6-*.png` |

Mỗi ảnh phải thấy **Account ID, Region, giờ**. Ghi giờ bắt đầu/kết thúc từng TC vào báo cáo để so với `startedAt`/`endedAt` trong DynamoDB.
