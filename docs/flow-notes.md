# Ghi chú luồng hoạt động, Alarm, SNS và LabRole

- **Sinh viên thực hiện:** Phan Thị Thúy Trinh – `<MSSV>`
- **Thời điểm:** Tuần 1 (chuẩn bị cho triển khai Tuần 2)

---

## 1. Tổng quan luồng (theo số trên `architecture/architecture-diagram.png`)

1. **EventBridge** (mỗi Region) kích hoạt Lambda `checker` theo `rate(5 minutes)`.
2. `checker` đọc cấu hình từ **SSM Parameter Store** cùng Region, rồi gọi HTTP GET tới từng endpoint (timeout theo cấu hình, mặc định 5 giây).
3. `checker` đẩy `Up` (1/0) và `LatencyMs` vào **CloudWatch** (`PutMetricData`, namespace `UptimeMonitor`, dimension `Endpoint` + `CheckerRegion`).
4. **CloudWatch Alarm** `Up < 1` trong 2/2 chu kỳ chuyển sang `ALARM`.
5. Alarm gửi tới **SNS** `p012-epmon-alerts` → email cho cả hai thành viên và Lambda ghi sự cố (SNS của `us-west-2` gọi Lambda ở `us-east-1`).
6. Lambda ghi sự cố vào **DynamoDB** (`ALARM` mở sự cố, `OK` đóng sự cố và tính thời lượng).
7. **EventBridge** (`us-east-1`) kích hoạt Lambda `status-updater`.
8. `status-updater` đọc CloudWatch hai Region (`GetMetricData`) và DynamoDB, rồi ghi `status.json` lên **S3**.
9. Người xem mở Status Page, trang tự `fetch('status.json')`.

---

## 2. Cấu hình SSM Parameter `/p012/epmon/endpoints-config`

```json
{
  "endpoints": [
    { "name": "target-site", "url": "https://<url-cua-nhom>", "timeoutSec": 5, "latencyThresholdMs": 1000 }
  ]
}
```

- Loại `String`, tier Standard, tạo giống nhau ở `us-east-1` và `us-west-2`.
- Gắn tag `Project`, `Owner`. Chỉ lưu thông tin không bí mật.
- Tạo bằng `scripts/w1-setup-labrole-ssm.sh`.

## 3. Alarm dự kiến cho Tuần 2

| Alarm | Metric | Điều kiện | Treat missing data |
| :-- | :-- | :-- | :-- |
| `p012-epmon-down-<endpoint>-<region>` | `Up` (Average, 300 s) | `< 1`, 2/2 chu kỳ | `notBreaching` |
| `p012-epmon-slow-<endpoint>-<region>` | `LatencyMs` (Average, 300 s) | `> 1000`, 2/2 chu kỳ | `notBreaching` |
| `p012-epmon-lambda-errors-<region>` | `AWS/Lambda` `Errors` | `>= 1` | `notBreaching` |

Lưu ý: nếu `checker` ngừng chạy thì metric `Up` không có dữ liệu. Với `notBreaching`, Alarm Down sẽ không kêu, vì vậy cần Alarm `Lambda Errors` riêng để phát hiện checker hỏng.

## 4. Amazon SNS (`p012-epmon-alerts`)

- **Loại Standard** (FIFO không hỗ trợ Email).
- Tạo ở mỗi Region; thêm email của **cả hai thành viên**; phải bấm **Confirm subscription** (kiểm tra cả Spam) để trạng thái thành `Confirmed`.
- Lambda ghi sự cố đăng ký làm subscriber thứ hai; cần `lambda add-permission` cho SNS.

## 5. Kiểm tra quyền `LabRole` (tuân thủ giới hạn Learner Lab)

Không được tạo IAM User/Group/Role mới; mọi Lambda dùng `LabRole`.

### Kết quả kiểm tra thực tế (điền sau khi chạy script, chỉ điền cái đã thấy)

- **ARN của `LabRole`:** `arn:aws:iam::<AccountID>:role/LabRole`
- **Trust relationships:** `<ghi các service principal thực tế thấy trong IAM>`
- **LabRole có `ssm:GetParameter`, `cloudwatch:PutMetricData` không:** `<kết quả thử thật>`
- **EventBridge gọi Lambda được không (resource-based policy):** `<kết quả thử thật>`
