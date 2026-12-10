# Giải thích lý do chọn các dịch vụ AWS

- **Sinh viên thực hiện:** Phan Thị Thúy Trinh – `<MSSV>`
- **Tuần:** 1

---

## 1. Bảng tóm tắt 7 dịch vụ (theo `architecture/architecture-diagram.png`)

| Dịch vụ AWS | Dùng để làm gì trong đồ án | Lý do chọn (so với cách khác) | Tuân thủ giới hạn Learner Lab |
| :-- | :-- | :-- | :-- |
| **AWS Lambda** (`checker` ở 2 Region, ghi sự cố, cập nhật status) | Gọi endpoint, đo độ trễ/mã HTTP; ghi sự cố; sinh `status.json` | Không phải quản lý máy chủ, tính tiền theo lượt chạy; không cần bật/tắt máy sau mỗi buổi như EC2 | Dùng `LabRole`; tối đa 10 lượt chạy đồng thời; Python 3.12 |
| **Amazon EventBridge** (rule `rate(5 minutes)`) | Đặt lịch gọi `checker` và `status-updater` | Đặt lịch trực tiếp, không cần máy chủ cron | Rule ở mỗi Region, chi phí gần như bằng 0 |
| **Amazon CloudWatch** (Custom Metrics, Alarm, Dashboard, Logs) | Lưu `Up`, `LatencyMs`; phát hiện sự cố; Dashboard; xem log Lambda | Tích hợp sẵn với Lambda và SNS; Alarm cho phép điều kiện "Down 2 lần liên tiếp" | Giữ số metric ít (2 dimension) để hạn chế chi phí |
| **Amazon SNS** (topic `p012-epmon-alerts`) | Gửi email cảnh báo và kích hoạt Lambda ghi sự cố | Một topic gửi được cả email và Lambda | Loại **Standard** (FIFO không gửi được email) |
| **Amazon DynamoDB** (`p012-epmon-incident-history`) | Lưu lịch sử sự cố | Không quản lý server, trả theo lượt đọc/ghi, truy vấn nhanh theo endpoint | Chế độ On-Demand, dung lượng rất nhỏ |
| **Amazon S3** (static website) | Chứa Status Page `index.html` + `status.json` | Rẻ, không cần web server; trang chỉ cần HTML + JS | Chỉ công khai file trạng thái cần thiết |
| **SSM Parameter Store** (`/p012/epmon/endpoints-config`) | Lưu danh sách endpoint cần giám sát (mỗi Region một bản) | Đổi/thêm endpoint không cần sửa code; Standard tier không tốn phí | Chỉ lưu cấu hình không bí mật |

---

## 2. Giải thích thêm một số lựa chọn thiết kế chính

1. **Vì sao kiểm tra từ 2 Region?** Nếu chỉ một Region báo Down thì nhiều khả năng lỗi do đường mạng, nên phân biệt được *Partial Outage* và *Major Outage*.
2. **Vì sao dùng SSM Parameter Store thay vì ghi cứng URL trong code hoặc biến môi trường?** Tách cấu hình khỏi mã nguồn; Lambda ở mỗi Region đọc cùng một nội dung; thay đổi không cần deploy lại.
3. **Vì sao không dùng EC2/VPC?** Đề tài Serverless không bắt buộc. Bỏ chúng giúp không phải dừng máy sau mỗi buổi và tránh chi phí nền.
4. **Vì sao mọi Lambda dùng `LabRole`?** Learner Lab không cho tạo IAM Role mới. IaC chỉ trỏ ARN `LabRole`, không dùng `AWS::IAM::Role`.
5. **Vì sao dùng Custom Metrics thay vì chỉ đọc log?** Metric có sẵn Alarm, Dashboard và đồ thị theo thời gian; log chỉ để gỡ lỗi.
