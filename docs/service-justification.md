# Lý do chọn các dịch vụ AWS
Người viết: Phan Thị Thúy Trinh – 24110358 · Tuần 1
Đồ án dùng 6 dịch vụ chính theo yêu cầu đề (Lambda, EventBridge, CloudWatch, SNS, DynamoDB, S3) thêm SSM Parameter Store để lưu cấu hình và CloudFormation để triển khai.

## 1. Bảng tóm tắt
| Dịch vụ | Dùng để làm gì | Vì sao chọn | Lưu ý Learner Lab |
| --- | --- | --- | --- |
| Lambda | Checker ở 2 Region, ghi sự cố, cập nhật Status Page | Không phải quản lý server, chạy theo lượt nên rẻ, không phải bật/tắt máy như EC2 | Dùng LabRole, tối đa 10 lượt chạy cùng lúc |
| EventBridge | Hẹn giờ gọi Lambda mỗi 5 phút | Có sẵn lịch chạy, không cần dựng server cron | Mỗi Region 1 rule, gần như miễn phí |
| CloudWatch | Lưu metric `EndpointUp`, `LatencyMs`, tạo Alarm, Dashboard, xem log | Có sẵn Alarm và kết nối thẳng với SNS, đặt được điều kiện "lỗi 2 lần liên tiếp" | Chỉ dùng 2 dimension để ít metric, đỡ tốn phí |
| SNS | Gửi email cảnh báo và gọi Lambda ghi sự cố | 1 topic vừa gửi email vừa gọi Lambda được | Phải dùng loại Standard, FIFO không gửi email |
| DynamoDB | Lưu lịch sử sự cố | Không cần quản lý database, trả tiền theo lượt đọc/ghi | Chế độ On-Demand, dữ liệu rất ít |
| S3 | Chứa Status Page (`index.html`, `status.json`) | Rẻ, không cần web server vì trang chỉ có HTML + JS | Chỉ cho xem công khai 2 file cần thiết |
| SSM Parameter Store | Lưu danh sách website cần kiểm tra | Đổi website không phải sửa code, tier Standard miễn phí | Chỉ lưu thông tin không bí mật |

## 2. Một số câu hỏi khi thiết kế
1. **Vì sao kiểm tra từ 2 Region?** Nếu chỉ 1 Region báo lỗi thì có thể do đường mạng từ Region đó, không phải website sập. Kiểm tra từ 2 nơi giúp phân biệt "lỗi một phần" (Partial Outage) với "sập hẳn" (Major Outage).
2. **Vì sao dùng SSM mà không ghi URL thẳng vào code?** Để tách cấu hình ra khỏi code. Lambda ở 2 Region đọc cùng một nội dung, muốn đổi website thì không phải deploy lại.
3. **Vì sao không dùng EC2?** Đề tài là Serverless. Không dùng EC2 thì không phải nhớ tắt máy sau mỗi buổi và không mất phí khi máy chạy không.
4. **Vì sao Lambda nào cũng dùng LabRole?** Learner Lab không cho tạo IAM Role mới. File CloudFormation chỉ ghi ARN của LabRole, không tạo role.
5. **Vì sao dùng metric mà không chỉ đọc log?** Metric có sẵn Alarm, đồ thị và Dashboard. Log chỉ dùng khi cần tìm lỗi.