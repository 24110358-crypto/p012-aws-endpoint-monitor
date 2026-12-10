# Ghi chú thiết kế kỹ thuật – Tuần 1

- **Người viết:** Phan Thị Thúy Trinh
- **Phạm vi:** Lambda, EventBridge, CloudWatch Custom Metrics, SNS, giới hạn LabRole, SSM Parameter Store
- **Mục đích:** nền tảng để thiết kế luồng kiểm tra 2 Region (`us-east-1`, `us-west-2`)

> Mục "Cần kiểm chứng trên Learner Lab" ở cuối mỗi phần là điều **chưa chắc chắn**, phải thử thật rồi ghi kết quả vào đây.

---

## 1. AWS Lambda

- Chạy code theo sự kiện, không quản lý máy chủ. Dùng runtime **Python 3.12**.
- Thư viện chuẩn `urllib` đủ để gọi HTTP và đo thời gian, không cần đóng gói thư viện ngoài. `boto3` có sẵn trong runtime.
- **Timeout** của hàm phải lớn hơn timeout HTTP khi gọi endpoint (checker gọi 5 giây, Lambda timeout đặt cao hơn, ví dụ 15–30 giây).
- Learner Lab: tối đa **10 lượt thực thi đồng thời**. Checker chạy 5 phút/lần nên rất thấp.
- Lambda dùng **execution role = `LabRole`** (không tạo role mới).
- Lambda là dịch vụ **theo Region**: `checker` phải được tạo riêng ở mỗi Region.
- Cần kiểm chứng: Function URL (`AuthType=NONE`) có hoạt động trong Learner Lab không.

## 2. Amazon EventBridge

- Dùng **rule dạng lịch** `rate(5 minutes)` làm target là Lambda `checker`.
- Rule cũng **theo Region**, nên tạo 2 rule.
- Cần cấp quyền cho EventBridge gọi Lambda bằng resource-based policy (`lambda add-permission`), không cần tạo IAM role.
- Với website của nhóm khi test có thể hạ xuống `rate(1 minute)`. Với trang công khai phải để tần suất thấp.

## 3. CloudWatch Custom Metrics và Alarm

- Lambda đẩy số liệu bằng `PutMetricData` vào namespace tự đặt: `UptimeMonitor`.
- Metric: `Up` (1/0) và `LatencyMs`. Dimension: `Endpoint`, `CheckerRegion`.
- **Mỗi tổ hợp dimension là một metric riêng** và được tính phí theo metric, nên giữ số dimension ít.
- Metric nằm **trong Region nơi Lambda chạy**: dữ liệu của `us-west-2` ở CloudWatch `us-west-2`. Dashboard/status-updater cần đọc cả hai Region.
- **Alarm** dự kiến: `Up < 1` trong 2/2 chu kỳ 5 phút. Cần chọn *treat missing data* (`notBreaching` dự kiến) và thêm alarm `Lambda Errors`.
- Cần kiểm chứng: Dashboard có hiển thị được metric từ 2 Region trong cùng một dashboard không.

## 4. Amazon SNS

- Dùng topic loại **Standard** (email không dùng được với FIFO).
- Đăng ký email cần **bấm link xác nhận**. Subscription chưa confirm sẽ không nhận thư.
- Một topic có thể gửi đồng thời email và gọi Lambda (`incident-recorder`).
- SNS cũng theo Region: mỗi Region có topic riêng.

## 5. LabRole và giới hạn Learner Lab

| Mục | Quy định (theo đề) |
| :-- | :-- |
| Region | Chỉ `us-east-1` và `us-west-2` |
| IAM | Dùng `LabRole`; **không** tạo IAM User/Group/Role |
| Lambda | Tối đa 10 lượt thực thi đồng thời |
| Tag | Gắn `Project`, `Owner` cho tài nguyên hỗ trợ tag |
| Ngân sách | Không vượt; dừng/xóa tài nguyên sau mỗi buổi |

- ARN LabRole có dạng `arn:aws:iam::<AccountID>:role/LabRole` (lấy bằng IAM hoặc `aws iam get-role --role-name LabRole`).
- Hệ quả cho IaC (Tuần 3): template chỉ **tham chiếu** ARN, không có `AWS::IAM::Role`.
- Cần kiểm chứng: LabRole có quyền `ssm:GetParameter` và `cloudwatch:PutMetricData` không.

## 6. SSM Parameter Store (cấu hình endpoint)

- Lưu danh sách endpoint tại `/p012/epmon/endpoints-config` (loại `String`, tier Standard, dạng JSON).
- Lý do: đổi hoặc thêm endpoint không cần sửa code; tách cấu hình khỏi mã nguồn.
- Parameter **theo Region** nên tạo cùng nội dung ở cả `us-east-1` và `us-west-2`.
- Chỉ lưu thông tin không bí mật (tên, URL, timeout, ngưỡng).
- Parameter hỗ trợ tag (`Project`, `Owner`).

## 7. Luồng kiểm tra 2 Region (tóm tắt thiết kế)

1. EventBridge (mỗi Region) gọi Lambda `checker`.
2. `checker` đọc cấu hình từ SSM (cùng Region), gọi từng endpoint, đo độ trễ và mã HTTP.
3. Đẩy `Up`, `LatencyMs` lên CloudWatch cùng Region.
4. Alarm `Up < 1` → SNS (email) → Lambda ghi sự cố vào DynamoDB (phần của Thu Thảo).
5. Lambda cập nhật `status.json` lên S3 đọc metric từ 2 Region.

Suy luận trạng thái: cả 2 Region Up → Operational; một Region Down → Partial Outage; cả hai Down → Major Outage; độ trễ vượt ngưỡng → Degraded.
