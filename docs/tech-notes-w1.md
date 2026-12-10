# Ghi chú kỹ thuật – Tuần 1
Người viết: Phan Thị Thúy Trinh – 24110358
Tuần 1 em tìm hiểu các dịch vụ AWS dùng cho phần kiểm tra website ở 2 Region (us-east-1, us-west-2) và các giới hạn của Learner Lab. Mỗi ý có ghi trạng thái:
- **[Đã làm – Tuần 1]**: đã làm hoặc đã thử thật trên Learner Lab (Account 787188742486, ngày 11/12/2026)
- **[Tuần 2] / [Tuần 3] / [Tuần 4]**: dự kiến làm ở tuần đó
Để kiểm tra quyền của LabRole, em có chạy thử một bản code checker trên Learner Lab. Các tên tài nguyên chính thức theo quy chuẩn (`docs/tagging-naming.md`) sẽ tạo lại ở Tuần 2–3.

## 1. Lambda
- Lambda chạy code khi có sự kiện, không cần quản lý server. Nhóm dùng Python 3.12.
- Dùng thư viện `urllib` có sẵn để gọi HTTP và đo thời gian, `boto3` cũng có sẵn, nên không cần cài thêm.
- Timeout của Lambda phải lớn hơn thời gian chờ website (5 giây), đặt khoảng 15–30 giây.
- Learner Lab chỉ cho tối đa 10 Lambda chạy cùng lúc. Checker 5 phút chạy 1 lần nên không vượt.
- Lambda dùng LabRole, không tạo role mới.
- Function URL (AuthType = NONE) dùng được trên Learner Lab, mở link trả về HTTP 200. **[Đã làm – Tuần 1]**
- Lambda tạo theo từng Region nên sẽ tạo 2 hàm `p012-epmon-checker-use1` và `p012-epmon-checker-usw2`. **[Tuần 2]**

## 2. EventBridge
- Dùng rule theo lịch `rate(5 minutes)` để gọi Lambda checker.
- Rule cũng theo Region, sẽ tạo 2 rule `p012-epmon-schedule-use1` và `p012-epmon-schedule-usw2`. **[Tuần 2]**
- Để EventBridge gọi được Lambda thì thêm quyền bằng `lambda add-permission`, không cần tạo IAM role.
- Lúc test có thể để `rate(1 minute)`, test xong đổi lại 5 phút. **[Tuần 4]**

## 3. CloudWatch (Custom Metrics, Alarm)
- Lambda gửi số liệu lên CloudWatch bằng `PutMetricData`, namespace dự kiến `P012/EndpointMonitor`. **[Tuần 2]**
- 2 metric: `EndpointUp` (1 là sống, 0 là lỗi) và `LatencyMs` (độ trễ). Dimension: `Endpoint`, `CheckerRegion`.
- Mỗi tổ hợp dimension tính là 1 metric và có tính phí, nên chỉ dùng 2 dimension.
- Metric nằm ở Region mà Lambda chạy, nên Dashboard và Lambda cập nhật trạng thái phải đọc cả 2 Region.
- Alarm: `EndpointUp < 1` trong 2 lần kiểm tra liên tiếp thì báo lỗi, missing data để `notBreaching`. **[Tuần 3]**
- Nếu checker bị lỗi thì không có dữ liệu, Alarm trên sẽ không kêu, nên thêm 1 Alarm theo `Errors` của Lambda. **[Tuần 3]**
- Dashboard xem metric 2 Region trên cùng 1 trang (phần của Thảo). **[Tuần 3]**

## 4. SNS
- Dùng topic loại Standard, vì FIFO không gửi được email.
- Đăng ký email xong phải bấm link xác nhận trong mail thì mới nhận được cảnh báo.
- 1 topic vừa gửi email được, vừa gọi Lambda ghi sự cố được.
- SNS theo Region, mỗi Region tạo 1 topic `p012-epmon-alerts-topic`. **[Tuần 3]**

## 5. LabRole và giới hạn Learner Lab
| Giới hạn | Nội dung |
| --- | --- |
| Region | Chỉ us-east-1 và us-west-2 |
| IAM | Dùng LabRole, không tạo user/role/group mới |
| Lambda | Tối đa 10 lượt chạy cùng lúc |
| Tag | Project = P012-EndpointMonitor, Owner = 24110358-24110328 |
| Chi phí | Không vượt ngân sách, làm xong thì tắt/xóa tài nguyên |

- ARN của LabRole: `arn:aws:iam::787188742486:role/LabRole`. **[Đã làm – Tuần 1]**
- LabRole có quyền đọc SSM và gửi metric lên CloudWatch: chạy thử checker ở 2 Region đều trả về `"up": true`. **[Đã làm – Tuần 1]**
- Vì không được tạo IAM, file CloudFormation chỉ ghi ARN của LabRole vào, không tạo role mới. **[Tuần 3]**

## 6. SSM Parameter Store
- Lưu danh sách website cần kiểm tra ở `/p012/epmon/endpoints-config`, dạng JSON, loại String, tier Standard (miễn phí).
- Dùng SSM để khi đổi hoặc thêm website thì chỉ sửa parameter, không phải sửa code.
- Chỉ lưu thông tin không bí mật: tên, URL, timeout, ngưỡng độ trễ.
- Đã tạo parameter ở cả 2 Region và gắn tag bằng script `scripts/w1-setup-labrole-ssm.sh` (ảnh trong `evidence/w1`). **[Đã làm – Tuần 1]**

## 7. Luồng kiểm tra 2 Region (thiết kế)
1. EventBridge ở mỗi Region gọi Lambda checker. **[Tuần 2]**
2. Checker đọc danh sách website từ SSM, gọi từng website, đo mã HTTP và độ trễ. **[Tuần 2]**
3. Checker gửi `EndpointUp`, `LatencyMs` lên CloudWatch. **[Tuần 2]**
4. Website lỗi 2 lần liên tiếp thì Alarm gửi SNS, SNS gửi email và gọi Lambda ghi sự cố vào DynamoDB. **[Tuần 3]**
5. Lambda cập nhật trạng thái đọc metric 2 Region và DynamoDB, ghi `status.json` lên S3. **[Tuần 2–3, phần của Thảo]**

Cách xác định trạng thái (dự kiến, kiểm thử ở Tuần 4):
- 2 Region đều Up: Operational
- 1 Region Down: Partial Outage
- 2 Region đều Down: Major Outage
- Độ trễ vượt ngưỡng: Degraded

## Tổng hợp tình trạng
| Việc | Tình trạng |
| --- | --- |
| Tìm hiểu Lambda, EventBridge, CloudWatch, SNS, LabRole, SSM | Đã làm – Tuần 1 |
| Kiểm tra ARN và quyền của LabRole | Đã làm – Tuần 1 |
| Tạo SSM Parameter ở 2 Region, gắn tag | Đã làm – Tuần 1 |
| Thử Function URL trên Learner Lab | Đã làm – Tuần 1 |
| Lambda checker 2 Region, EventBridge, Custom Metrics | Tuần 2 |
| Alarm, SNS, CloudFormation | Tuần 3 |
| Kiểm thử sự cố, đo thời gian cảnh báo, kiểm tra trạng thái | Tuần 4 |