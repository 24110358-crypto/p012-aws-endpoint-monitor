# Ghi chú luồng hoạt động, Alarm, SNS và LabRole

- **Sinh viên thực hiện:** Phan Thị Thúy Trinh – `24110358`
- **Thời điểm:** Tuần 1 

## 1. Tổng quan luồng
1. **EventBridge** `p012-epmon-schedule-use1` / `-usw2` gọi Lambda checker mỗi Region theo `rate(5 minutes)`.
2. `p012-epmon-checker-use1` / `-usw2` đọc danh sách endpoint từ **SSM Parameter Store** cùng Region.
3. Checker gửi HTTP GET tới website, đo mã HTTP và độ trễ (timeout 5 giây).
4. Checker đẩy metric `EndpointUp` (1/0) và `LatencyMs` lên **CloudWatch**, namespace `P012/EndpointMonitor`, dimension `Endpoint` + `CheckerRegion`.
5. **CloudWatch Alarm** chuyển `ALARM` khi `EndpointUp < 1` trong 2/2 chu kỳ, gửi tới **SNS**. Khi hết lỗi, Alarm về `OK` và cũng gửi SNS.
6. **SNS** `p012-epmon-alerts-topic` gửi email cho Trinh và Thảo, đồng thời gọi Lambda `p012-epmon-incident-recorder` (us-east-1) để ghi sự cố vào **DynamoDB** `p012-epmon-incident-history`. SNS ở us-west-2 gọi chéo sang Lambda ở us-east-1.
7. **EventBridge** (us-east-1) gọi Lambda `p012-epmon-status-publisher` mỗi 5 phút.
8. Status publisher đọc CloudWatch của 2 Region và DynamoDB, rồi ghi `status.json` lên **S3** `p012-status-page-24110358-24110328`.
9. Người xem mở Status Page, trang tự tải `status.json`.

### Điều chỉnh so với kế hoạch ban đầu

Kế hoạch ghi checker tự ghi sự cố vào DynamoDB. Nhóm đổi sang dùng Lambda incident-recorder nhận thông báo từ SNS, vì:
- Checker ở us-west-2 không phải ghi chéo Region vào DynamoDB ở us-east-1.
- Sự cố chỉ được mở khi Alarm xác nhận lỗi 2 chu kỳ liên tiếp, tránh ghi nhầm khi mạng chập chờn 1 lần.
- Khi Alarm về `OK`, recorder đóng sự cố và tính thời lượng.

## 2. Cấu hình SSM Parameter `/p012/epmon/endpoints-config`

```json
{
  "endpoints": [
    { "name": "target-site", "url": "https://<function-url>", "timeoutSec": 5, "latencyThresholdMs": 1000 }
  ]
}
```
- Loại `String`, tier Standard, tạo giống nhau ở us-east-1 và us-west-2.
- Tag: `Project = P012-EndpointMonitor`, `Owner = 24110358-24110328`.
- Chỉ lưu thông tin không bí mật. Tạo bằng `scripts/w1-setup-labrole-ssm.sh`.

## 3. Alarm dự kiến (Tuần 3)

| Alarm | Metric | Điều kiện | Treat missing data |
| :-- | :-- | :-- | :-- |
| `p012-alarm-endpoint-down-use1` | `EndpointUp` (Average, 300 s) | `< 1`, 2/2 chu kỳ | `notBreaching` |
| `p012-alarm-endpoint-down-usw2` | `EndpointUp` (Average, 300 s) | `< 1`, 2/2 chu kỳ | `notBreaching` |
| `p012-alarm-high-latency-use1` | `LatencyMs` (Average, 300 s) | `> 1000`, 2/2 chu kỳ | `notBreaching` |

Lưu ý: nếu checker ngừng chạy thì không có dữ liệu `EndpointUp`, và với `notBreaching` thì Alarm Down sẽ không kêu. Nhóm dự kiến thêm Alarm theo metric `Errors` của Lambda checker để phát hiện trường hợp này.

## 4. Amazon SNS (`p012-epmon-alerts-topic`)

- Loại **Standard**, vì FIFO không gửi được email.
- Tạo ở mỗi Region, thêm email của cả hai thành viên. Phải bấm **Confirm subscription** (xem cả Spam) thì trạng thái mới thành `Confirmed`.
- Lambda incident-recorder là subscriber thứ hai. Cần cấp quyền cho SNS gọi Lambda (`lambda add-permission`).

## 5. Kiểm tra quyền `LabRole`

Không tạo IAM User/Group/Role mới. Mọi Lambda dùng `LabRole`.

### Kết quả kiểm tra thực tế (11/12/2026, Account `787188742486`)

- **ARN của `LabRole`:** `arn:aws:iam::787188742486:role/LabRole`
- **- Trust relationships**: LabRole cho phép khoảng 50 dịch vụ AWS dùng role này, trong đó có các dịch vụ nhóm cần: `lambda.amazonaws.com`, `events.amazonaws.com`, `sns.amazonaws.com`, `ssm.amazonaws.com`, `dynamodb.amazonaws.com`, `s3.amazonaws.com`, `cloudformation.amazonaws.com`. Vậy Lambda dùng LabRole làm execution role được. **[Đã làm – Tuần 1]**
- **Quyền `ssm:GetParameter`, `cloudwatch:PutMetricData`:** Có. Lambda checker chạy thử ở us-east-1 và us-west-2 đọc được SSM, trả về `"up": true, "status": 200`.
- **EventBridge gọi Lambda:** Được, sau khi thêm resource-based policy cho `events.amazonaws.com`.
- **Function URL `AuthType=NONE` trong Learner Lab:** Hoạt động, website mục tiêu trả về HTTP 200.