# BÁO CÁO CUỐI KỲ ĐỒ ÁN ĐIỆN TOÁN ĐÁM MÂY (PHẦN 2 — CHƯƠNG 4, 6, 7, 8, 9)

- **Đề tài:** `p012` – Hệ thống Giám sát Website Đa vùng và Trang Trạng thái Tự động (*Website Uptime Monitoring and Status Page — Group: Serverless*)
- **Môn học:** Điện toán Đám mây (`CLCO332779_05UTExMC`) — Đợt 2, HK1 2026–2027
- **Trường:** Đại học Sư phạm Kỹ thuật TP. Hồ Chí Minh (HCMUTE)
- **Giảng viên hướng dẫn:** TS. Huỳnh Xuân Phụng
- **Nhóm thực hiện:**
  - **SV1:** Phan Thị Thúy Trinh — MSSV `24110358` *(Phụ trách Chương 1, 2, 3, 5)*
  - **SV2:** Lê Thị Thu Thảo — MSSV `24110328` *(Phụ trách Chương 4, 6, 7, 8, 9 & Phụ lục)*
- **Kho mã nguồn (GitHub):** https://github.com/24110358-crypto/p012-aws-endpoint-monitor

> **Ghi chú ghép báo cáo:** Tài liệu này chứa đầy đủ **Chương 4, Chương 6, Chương 7, Chương 8, Chương 9 và Phụ lục B** (phần của Lê Thị Thu Thảo). Khi ghép với phần của Phan Thị Thúy Trinh (**Chương 1, 2, 3, 5**), toàn bộ báo cáo sẽ có cấu trúc thống nhất 9 chương dài khoảng 22–28 trang (đạt yêu cầu 15–30 trang). Các vị trí đánh dấu `[CHÈN SỐ LIỆU / ẢNH TUẦN 4]` sẽ được điền ngay sau khi hoàn tất chụp Cost Explorer và dọn dẹp tài nguyên ở bước cuối Tuần 4.

---

## CHƯƠNG 4. BẢO MẬT, PHÂN QUYỀN VÀ TUÂN THỦ RÀNG BUỘC AWS LEARNER LAB

Mặc dù hệ thống `p012` được xây dựng theo kiến trúc **Serverless** trên môi trường **AWS Academy Learner Lab** (không sử dụng EC2 hay VPC công khai), nhóm vẫn áp dụng các nguyên tắc bảo mật cốt lõi trong trụ cột *Security Pillar* của AWS Well-Architected Framework: **Đặc quyền tối thiểu (Least Privilege)**, **Mã hóa dữ liệu lưu trữ & truyền tải (Encryption at Rest & in Transit)**, **Kiểm soát giới hạn thực thi (Throttling/Concurrency Cap)**, **Không nhúng thông tin cấu hình nhạy cảm vào mã nguồn**, và **Bảo vệ giao diện người dùng (Frontend XSS Mitigation)**.

### 4.1. Kiểm soát danh tính, phân quyền (IAM) và giới hạn AWS Learner Lab

Môi trường AWS Academy Learner Lab không cấp quyền tạo mới hoặc chỉnh sửa IAM User, IAM Role hay IAM Policy (`iam:CreateRole`, `iam:PutRolePolicy` bị chặn bởi Service Control Policy của tổ chức). Nhóm đã thiết kế toàn bộ hệ thống và mẫu CloudFormation (`infra/template.yaml`) tuân thủ nghiêm ngặt ràng buộc này:

1. **Tái sử dụng duy nhất `LabRole` có sẵn:**
   - Cả 4 nhóm hàm Lambda (`p012-epmon-checker-use1`, `p012-epmon-checker-usw2`, `p012-epmon-target-site`, `p012-epmon-incident-recorder`, `p012-epmon-status-publisher`) đều tham chiếu trực tiếp ARN của `LabRole` thông qua hàm nội tại CloudFormation `!Sub arn:${AWS::Partition}:iam::${AWS::AccountId}:role/LabRole`.
   - Không tạo bất kỳ IAM User hay cặp Access Key tĩnh nào; mọi thao tác CLI thực hiện trực tiếp trong **AWS CloudShell** sử dụng phiên xác thực tạm thời của Learner Lab.
2. **Giới hạn phạm vi gọi hàm bằng Resource-based Policy (`AWS::Lambda::Permission`):**
   - Hàm `p012-epmon-incident-recorder` chỉ cho phép dịch vụ `sns.amazonaws.com` kích hoạt từ đúng 2 ARN của Topic cảnh báo của nhóm (`us-east-1` và cross-region `us-west-2`), không mở công khai cho nguồn khác.
   - Các hàm `checker` và `status-publisher` chỉ cho phép `events.amazonaws.com` kích hoạt từ đúng `SourceArn` của EventBridge Rule tương ứng.
3. **Kiểm soát Region và giới hạn thực thi đồng thời (Concurrency Cap):**
   - Toàn bộ tài nguyên chỉ triển khai tại 2 Region được phép là `us-east-1` (Primary) và `us-west-2` (Secondary).
   - Qua kiểm tra tài khoản Learner Lab (`evidence/w3/trinh-w3-01-account-concurrency.png`), hạn mức đồng thời mặc định của tài khoản là `1000` lượt chạy. Để tránh nguy cơ vòng lặp vô hạn làm cạn ngân sách và tuân thủ khuyến nghị Learner Lab (≤ 10 lượt đồng thời), nhóm thiết lập tham số `ReservedConcurrentExecutions = 5` (giới hạn `MinValue: 1, MaxValue: 10`) trong `infra/template.yaml` cho toàn bộ các hàm Lambda.

![Kiểm tra hạn mức Account Concurrency và thiết lập ReservedConcurrentExecutions](../../evidence/w3/trinh-w3-01-account-concurrency.png)
*Hình 4.1: Kiểm tra hạn mức đồng thời trên tài khoản AWS Learner Lab để thiết lập `ReservedConcurrentExecutions = 5` cho từng hàm Lambda.*

### 4.2. Bảo mật tầng lưu trữ (S3 Static Website & DynamoDB)

Tầng lưu trữ là nơi chứa trang công khai (S3 Status Page) và dữ liệu lịch sử sự cố (DynamoDB). Nhóm áp dụng mô hình phòng thủ theo chiều sâu như sau:

| Thành phần | Cơ chế bảo mật áp dụng | Chi tiết cấu hình thực tế | Mục tiêu bảo vệ |
| :--- | :--- | :--- | :--- |
| **Amazon S3 (Status Page)** | Tắt hoàn toàn ACL | `ObjectOwnership: BucketOwnerEnforced`; `BlockPublicAcls: true`; `IgnorePublicAcls: true` | Ngăn chặn cấp quyền công khai ngoài ý muốn qua ACL cũ |
| **Amazon S3 (Bucket Policy)** | Đặc quyền tối thiểu (Least Privilege) | Statement `PublicReadStatusPageOnly` chỉ cấp `s3:GetObject` cho 4 tệp chỉ định: `index.html`, `status.json`, `style.css`, `app.js` | Chặn hoàn toàn quyền liệt kê thư mục (`s3:ListBucket`), ghi đè (`s3:PutObject`) và xóa (`s3:DeleteObject`) từ Internet |
| **Amazon S3 (Mã hóa lưu trữ)** | Mã hóa mặc định phía máy chủ | Bật `SSE-S3` (thuật toán `AES-256`) kết hợp **S3 Bucket Key** (`Enabled`) | Mọi đối tượng ghi mới lên S3 tự động mã hóa lưu trữ, đồng thời giảm chi phí vận hành mã hóa |
| **Amazon DynamoDB** | Mã hóa lưu trữ & Ghi có điều kiện | Mã hóa mặc định bằng AWS owned key (`AES-256`); dùng `ConditionExpression="attribute_not_exists(startedAt)"` trong `incident-recorder` | Bảo vệ dữ liệu lịch sử sự cố và chống ghi đè / trùng lặp bản ghi khi SNS phát lại thông điệp (idempotency) |
| **Amazon S3 (Bucket Artifacts)** | Riêng tư hoàn toàn (Private) | Bucket `p012-epmon-artifacts-<AccountId>-<region>` bật mặc định `Block all public access` | Không lộ mã nguồn gói Lambda CloudFormation ra ngoài |

Cấu hình **Bucket Policy tối thiểu** áp dụng trong `infra/template.yaml` (dòng 346–363) và trên S3 Console (`p012-status-page-24110358-24110328`):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadStatusPageOnly",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": [
        "arn:aws:s3:::p012-status-page-24110358-24110328/index.html",
        "arn:aws:s3:::p012-status-page-24110358-24110328/status.json",
        "arn:aws:s3:::p012-status-page-24110358-24110328/style.css",
        "arn:aws:s3:::p012-status-page-24110358-24110328/app.js"
      ]
    }
  ]
}
```

![Xác nhận mã hóa mặc định SSE-S3 và Bucket Key trên Amazon S3](../../evidence/w3/thao-05-security-encryption.png)
*Hình 4.2: Minh chứng bật mã hóa mặc định `SSE-S3` cùng `Bucket Key` trên S3 Bucket `p012-status-page-24110358-24110328` (Account `9222-6808-9042`, `us-east-1`).*

### 4.3. Bảo mật cấu hình, mã nguồn và giao diện Web (Frontend)

1. **Tách cấu hình khỏi mã nguồn (Zero Hard-coded Config/Secrets):**
   - Danh sách URL mục tiêu và ngưỡng độ trễ được lưu tập trung tại **AWS Systems Manager Parameter Store** (`/p012/epmon/endpoints-config`, kiểu `String`, tier `Standard`) ở cả 2 Region.
   - Mã nguồn GitHub chỉ chứa tệp mẫu `config/endpoints-config.example.json` với chuỗi giữ chỗ `REPLACE_ME_WITH_FUNCTION_URL`; tệp cấu hình thật `config/endpoints-config.json` và thư mục `build/` được loại trừ qua `.gitignore`.
   - Rà soát toàn bộ lịch sử commit trên kho công khai `24110358-crypto/p012-aws-endpoint-monitor` xác nhận không chứa `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, token phiên Lab hay mật khẩu cá nhân.
2. **Bảo vệ giao diện Status Page tĩnh (`frontend/index.html`):**
   - **Không gọi trực tiếp AWS API từ trình duyệt:** Trình duyệt người dùng chỉ tải tệp tĩnh `status.json` đã được Lambda `status-publisher` tổng hợp sẵn, do đó không tồn tại bất kỳ thông tin xác thực AWS nào ở phía client.
   - **Phòng chống tấn công XSS (Cross-Site Scripting):** Mọi giá trị động đọc từ `status.json` (`ep.name`, `ep.url`, `r.region`, `i.endpoint`, `i.type`, `i.checkerRegion`) đều đi qua hàm mã hóa ký tự HTML `esc()` (`&`, `<`, `>`, `"`, `'`) trước khi chèn vào DOM.
   - **Chống hiển thị dữ liệu cũ (Stale Cache Mitigation):** Lambda `status-publisher` ghi đối tượng với header `CacheControl="no-cache, max-age=0"`, đồng thời `frontend/index.html` gọi `fetch("status.json?t=" + Date.now(), { cache: "no-store" })` kèm chu kỳ tự làm mới mỗi 60 giây.
3. **Tuân thủ giám sát có trách nhiệm & Quản trị Tagging:**
   - Hệ thống chỉ giám sát trang mục tiêu thuộc sở hữu nhóm (`p012-epmon-target-site`) và trang công khai mẫu (`https://example.com`) ở tần suất thấp (`rate(5 minutes)` khi chạy thường, `rate(1 minute)` ngắn hạn lúc kiểm thử), không gây tải bất thường lên hệ thống bên ngoài.
   - Mọi tài nguyên tạo bằng tay lẫn qua CloudFormation đều được gắn đồng bộ cặp thẻ `Project = P012-EndpointMonitor` và `Owner = 24110358-24110328`, kiểm chứng qua API `resourcegroupstaggingapi get-resources`.

![Kiểm chứng Tagging chuẩn qua AWS CloudShell](../../evidence/w1/thao-tags-use1.png)
*Hình 4.3: Kiểm chứng gắn thẻ chuẩn `Project` và `Owner` trên các tài nguyên DynamoDB và S3 thông qua lệnh `resourcegroupstaggingapi`.*

---

## CHƯƠNG 6. TỐI ƯU CHI PHÍ, BÁO CÁO NGÂN SÁCH VÀ DỌN DẸP TÀI NGUYÊN

### 6.1. Chiến lược tối ưu chi phí theo kiến trúc Serverless (FinOps)

Khác với kiến trúc máy chủ truyền thống (EC2 chạy 24/7 tối thiểu ~\$8–\$15/tháng/instance kể cả khi nhàn rỗi), kiến trúc Serverless của `p012` chỉ phát sinh chi phí đúng theo lượt thực thi (*pay-per-use*). Nhóm đã áp dụng đồng thời **7 biện pháp tối ưu chi phí** từ giai đoạn thiết kế đến vận hành:

1. **DynamoDB chế độ On-Demand (`PAY_PER_REQUEST`):** Bảng `p012-epmon-incident-history` chỉ ghi khi có sự cố thật và đọc tối đa 12 lần/giờ bởi `status-publisher`. Dùng On-Demand tránh phải trả phí cố định cho Read/Write Capacity Unit (RCU/WCU) nhàn rỗi.
2. **Tối thiểu hóa số chiều Metric (Low Cardinality):** CloudWatch Custom Metrics tính phí theo từng chuỗi thời gian (`$0.30 / metric / tháng`). Nhóm chỉ dùng đúng 2 metric (`EndpointUp`, `LatencyMs`) và 2 dimension (`Endpoint`, `CheckerRegion`) cho mỗi Region → chỉ phát sinh 4 chuỗi metric cho 1 endpoint, thay vì nhồi thêm timestamp hay status code vào dimension.
3. **Đặt hạn lưu giữ CloudWatch Logs là 7 ngày (`1 week`):** Mặc định AWS đặt Log Group ở chế độ *Never expire*, dễ tích tụ dung lượng theo thời gian. Nhóm đã đặt `Retention = 7 days` cả trên Console (Tuần 2, `thao-07-log-retention-7days.png`) lẫn tự động hóa trong `infra/deploy.sh` (dòng 82–88: `aws logs put-retention-policy --retention-in-days 7`).
4. **Cấp phát bộ nhớ Lambda tối ưu (`128 MB`):** Thực tế kiểm thử CloudWatch Report cho thấy hàm `status-publisher` dùng tối đa ~`100–101 MB` RAM và `checker` dùng ~`80–90 MB`. Mức `128 MB` là bậc thấp nhất giúp tối ưu GB-giây mà vẫn đảm bảo thời gian thực thi < 3 giây.
5. **Giới hạn `ReservedConcurrentExecutions = 5`:** Ngăn chặn tình trạng tăng đột biến số lượt gọi Lambda do lỗi cấu hình hoặc tấn công vào Function URL.
6. **Tắt lịch chạy EventBridge sau mỗi buổi thực hành (`infra/schedule.sh off`):** Trong các ngày không thực hiện kiểm thử hoặc quay demo, nhóm tắt toàn bộ EventBridge rules ở 2 Region để số lượt gọi Lambda và CloudWatch Metrics phát sinh giảm về 0.
7. **Hạn chế tần suất giám sát:** Vận hành chuẩn ở `rate(5 minutes)` (12 lượt/giờ) thay vì 1 phút giúp giảm 80% số lượt gọi Lambda và API CloudWatch `PutMetricData` / `GetMetricData`.

![Thiết lập CloudWatch Log Retention 1 tuần và Disable EventBridge Rule](../../evidence/w2/thao-07-log-retention-7days.png)
*Hình 6.1: Cấu hình CloudWatch Log Retention `1 week` và vô hiệu hóa EventBridge Rule cuối buổi trên tài khoản `9222-6808-9042`.*

![Tắt toàn bộ lịch chạy EventBridge ở 2 Region bằng schedule.sh off](../../evidence/w3/trinh-w3-10-schedule-off.png)
*Hình 6.2: Sử dụng script `infra/schedule.sh off` tắt đồng bộ các EventBridge Rules tại `us-east-1` và `us-west-2` cuối buổi thực hành.*

### 6.2. Ước tính chi phí lý thuyết (chạy liên tục 30 ngày ở tần suất 5 phút/lần)

Bảng dưới đây ước tính chi phí vận hành liên tục 24/7 trong 1 tháng cho 1 endpoint giám sát từ 2 Region (`us-east-1`, `us-west-2`), tính theo biểu giá công khai AWS US East (chưa trừ AWS Free Tier để đánh giá kịch bản thận trọng nhất):

| Dịch vụ AWS | Khối lượng sử dụng ước tính / tháng (30 ngày) | Đơn giá tham chiếu (us-east-1) | Chi phí ước tính / tháng (USD) |
| :--- | :--- | :--- | :---: |
| **AWS Lambda** | ~43.300 lượt gọi (`checker` × 2, `status-publisher`, `target-site`, `incident-recorder`), 128 MB, TB ~1s (~5.400 GB-s) | \$0.20 / 1M requests + \$0.0000166667 / GB-s | **\$0.10** *(Free Tier: \$0.00)* |
| **Amazon EventBridge** | ~25.920 sự kiện lịch trình (3 rules × 12 lần/h × 720h) | Miễn phí cho Scheduled Rules | **\$0.00** |
| **Amazon CloudWatch Metrics** | 4 Custom Metrics (2 metrics × 2 Region) + ~8.640 lệnh `GetMetricData` | \$0.30 / metric / tháng + \$0.01 / 1.000 metric requests | **\$1.29** |
| **Amazon CloudWatch Alarms** | 6 Standard Resolution Alarms (3 mỗi Region) | \$0.10 / alarm / tháng | **\$0.60** |
| **Amazon CloudWatch Dashboard** | 1 Dashboard (≤ 50 metrics) | Miễn phí 3 Dashboard đầu tiên | **\$0.00** |
| **Amazon CloudWatch Logs** | < 50 MB log / tháng, lưu giữ 7 ngày | \$0.50 / GB ingestion + \$0.03 / GB storage | **\$0.03** |
| **Amazon SNS** | Standard Topic + < 200 email cảnh báo | Miễn phí 1.000 email đầu tiên / tháng | **\$0.00** |
| **Amazon DynamoDB** | On-Demand: < 100 WCU ghi sự cố + ~8.640 RCU truy vấn, dung lượng < 1 MB | \$1.25 / 1M WCU + \$0.25 / 1M RCU | **\$0.01** |
| **Amazon S3** | ~6 KB dữ liệu + ~8.640 PUT `status.json` + < 2.000 GET | \$0.005 / 1.000 PUT + \$0.023 / GB | **\$0.05** |
| **SSM Parameter Store** | 2 Standard Parameters (`us-east-1`, `us-west-2`) | Miễn phí Standard Tier | **\$0.00** |
| **Tổng cộng ước tính (chạy 24/7 cả tháng)** | | | **~\$2.08 / tháng** |

> **Nhận xét:** Tổng chi phí vận hành liên tục 24/7 chỉ vào khoảng **\$2.08/tháng** (và gần như **< \$0.50** trong suốt 4 tuần thực hành nhờ bật/tắt theo buổi bằng `schedule.sh`), chiếm chưa tới **1%** ngân sách \$100 của AWS Academy Learner Lab. Chi phí lớn nhất đến từ CloudWatch Custom Metrics và Alarms (chiếm ~90% tổng chi phí), cho thấy việc giới hạn dimension và số alarm của nhóm là hoàn toàn đúng hướng.

### 6.3. Báo cáo chi phí thực tế từ AWS Cost Explorer (Tuần 4)

Nhóm trích xuất chi phí thực tế trong giai đoạn 04/12/2026 – `[ĐIỀN NGÀY CHỐT TUẦN 4]` từ AWS Billing / Cost Explorer phân theo **Dịch vụ (Service)** và theo **Tag (`Project=P012-EndpointMonitor`, `Owner=24110358-24110328`)**:

| Tài khoản Learner Lab | Thành viên | Dịch vụ phát sinh chính | Chi phí thực tế (USD) | Ghi chú |
| :--- | :--- | :--- | :---: | :--- |
| `7871-8874-2486` | Phan Thị Thúy Trinh | CloudWatch, Lambda, S3, DynamoDB, SNS | `[CHÈN SỐ LIỆU TUẦN 4]` | Dựng full 2 stack CloudFormation & test chịu lỗi |
| `9222-6808-9042` | Lê Thị Thu Thảo | CloudWatch, Lambda, S3, DynamoDB | `[CHÈN SỐ LIỆU TUẦN 4]` | Dựng lưu trữ, status-publisher & Dashboard 2 Region |
| **Tổng chi phí cả nhóm** | | | **`[CHÈN TỔNG TUẦN 4]`** | Ngân sách còn dư > 98% hạn mức Lab |

> **`[CHÈN ẢNH TUẦN 4 — Hình 6.3]`:** `evidence/cost-cleanup/cost-explorer-by-service.png` — *Ảnh chụp AWS Cost Explorer nhóm theo Service (rõ Account ID, khoảng thời gian và tổng chi phí).*
>
> **`[CHÈN ẢNH TUẦN 4 — Hình 6.4]`:** `evidence/cost-cleanup/cost-explorer-by-tag.png` — *Ảnh chụp AWS Cost Explorer nhóm/lọc theo Tag `Project=P012-EndpointMonitor` và `Owner=24110358-24110328`.*

### 6.4. Quy trình dọn dẹp tài nguyên và kiểm chứng sạch (Zero Residue)

Sau khi hoàn tất toàn bộ kịch bản kiểm thử chịu lỗi và quay xong Video Demo, nhóm tiến hành dọn dẹp triệt để tài nguyên trên cả 2 tài khoản Learner Lab theo đúng trình tự phụ thuộc:

1. **Làm rỗng S3 Bucket trước khi xóa Stack:** Vì CloudFormation không thể xóa S3 Bucket đang còn chứa đối tượng (`index.html`, `status.json`), script `infra/cleanup.sh` thực hiện `aws s3 rm --recursive` trước tiên.
2. **Xóa CloudFormation Stack theo thứ tự ngược (`secondary` trước, `primary` sau):**
   - Xóa `p012-epmon-secondary` tại `us-west-2` và chờ `stack-delete-complete`.
   - Xóa `p012-epmon-primary` tại `us-east-1` và chờ `stack-delete-complete`.
3. **Dọn sạch tài nguyên tạo tay ở Tuần 1–2 và tài nguyên phụ trợ:**
   - Gỡ targets và xóa các EventBridge rules `p012-epmon-*`, các Lambda functions `p012-epmon-*`, các CloudWatch Alarms `p012-alarm-*`, SNS topic `p012-epmon-alerts-topic`, DynamoDB `p012-epmon-incident-history`, Dashboard `P012-MultiRegion-Endpoint-Dashboard`.
   - Xóa S3 Bucket tạo tay tuần 1 trên tài khoản Thảo (`p012-status-page-24110358-24110328`), các bucket artifacts (`p012-epmon-artifacts-*`), SSM Parameter `/p012/epmon/endpoints-config`, và toàn bộ CloudWatch Log Groups `/aws/lambda/p012-epmon*` ở cả 2 Region.
4. **Kiểm chứng không còn sót tài nguyên (Verification):** Chạy `aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=P012-EndpointMonitor` tại cả `us-east-1` và `us-west-2`, xác nhận kết quả trả về rỗng.

> **`[CHÈN ẢNH TUẦN 4 — Hình 6.5]`:** `evidence/cost-cleanup/cleanup-verification.png` — *Ảnh chụp kết quả chạy `bash infra/cleanup.sh` và kiểm tra rỗng tài nguyên mang tag `Project=P012-EndpointMonitor` ở 2 Region.*

---

## CHƯƠNG 7. CÁC SỰ CỐ THỰC TẾ GẶP PHẢI VÀ BÀI HỌC KINH NGHIỆM

Trong 4 tuần triển khai trực tiếp trên AWS Academy Learner Lab, nhóm đã gặp và trực tiếp xử lý **11 sự cố kỹ thuật thực tế** ở cả hạ tầng AWS, mã nguồn Lambda, CloudWatch và quy trình làm việc nhóm trên Git.

### 7.1. Tổng hợp các sự cố thực tế và cách khắc phục

| STT | Giai đoạn | Thành viên | Sự cố gặp phải & Triệu chứng | Nguyên nhân gốc rễ | Cách khắc phục & Kiểm chứng |
| :---: | :---: | :---: | :--- | :--- | :--- |
| 1 | Tuần 1 | Thảo | Bảng DynamoDB `p012-epmon-incident-history` có khóa phụ bị sai tên (`startedA`) | Gõ thiếu chữ `t` khi tạo bảng trên Console (`startedA` thay vì `startedAt`); DynamoDB không cho sửa Key Schema sau khi tạo | Xóa bảng rỗng và tạo lại đúng Partition Key `endpoint (S)`, Sort Key `startedAt (S)` khớp với mã nguồn `incident-recorder` |
| 2 | Tuần 1 | Thảo | Lệnh kiểm tra tag CloudShell trả về khóa tag S3 là `"Owner "` khác với DynamoDB `"Owner"` | Dư 1 khoảng trắng cuối khi nhập Key Tag trên S3 Console | Chỉnh sửa lại key tag thành `"Owner"` (không khoảng trắng) và chạy lại `resourcegroupstaggingapi` xác nhận đồng nhất |
| 3 | Tuần 1 | Thảo | Đẩy nhánh lên GitHub báo lỗi `HTTP 403` và `Author identity unknown` | Tài khoản GitHub `Thuthao24` chưa được chấp nhận lời mời Collaborator và máy cục bộ chưa cấu hình `user.name`/`user.email` | Chấp nhận lời mời Collaborator, cấu hình `git config --global user.name`/`user.email`, commit & push thành công PR #1 |
| 4 | Tuần 2 | Thảo & Trinh | Tạo Lambda / EventBridge Rule trên giao diện AWS Console 2026 bị Learner Lab chặn lỗi `iam:CreateRole` | Giao diện Lambda 2026 ẩn mục chọn role sẵn vào `Additional settings → Custom execution role`; giao diện EventBridge mới mặc định mở `Enhanced builder` / `Scheduler` yêu cầu tạo role mới | Tick `Custom execution role` chọn `LabRole` cho Lambda; thêm lịch chạy bằng `+ Add trigger → EventBridge (CloudWatch Events)` hoặc bỏ tick `Use execution role` |
| 5 | Tuần 2 | Thảo | AWS CloudShell báo `Failed to open session: Timed out` không thể nạp bản ghi kiểm thử qua CLI | Phiên CloudShell tạm thời nghẽn kết nối khi khởi tạo container | Chuyển sang nạp bản ghi sự cố bằng `JSON view` trực tiếp trên DynamoDB Console, sau đó khởi động lại CloudShell để đẩy metric mẫu 2 Region |
| 6 | Tuần 2 | Thảo | S3 Status Page hiển thị xanh nhưng bảng "Sự cố gần đây" hoàn toàn trống dù DynamoDB đã có dữ liệu | Đọc CloudWatch Logs thấy lỗi `ValidationException: Value 'p012-epmon-incident-history ' at 'tableName' failed to satisfy constraint` do biến môi trường `TABLE_NAME` bị dư 1 dấu cách cuối | Xóa khoảng trắng cuối trong `Environment variables` của Lambda, chạy lại Test và tải lại trang không cache (`Ctrl+Shift+R`) → bảng sự cố hiển thị chính xác (*Hình 7.1*) |
| 7 | Tuần 2 | Trinh | Lambda `checker` ở `us-west-2` đẩy nhầm region `us-east-2`; mở biểu đồ CloudWatch khi đổi Region hiện `No data` | Gõ nhầm biến môi trường `CHECKER_REGION`; CloudWatch Console giữ lại định nghĩa metric của Region cũ khi chuyển vùng | Sửa đúng `CHECKER_REGION=us-west-2`, test lại ra `"up": 2`; bấm `Clear graph` và chọn lại metric của `us-west-2` |
| 8 | Tuần 2–3 | Cả nhóm | Mã nguồn `status-updater` cũ dùng namespace `UptimeMonitor` và metric `Up`, tên thư mục `src/status-updater/` lệch với `infra/template.yaml` và `tests/test_lambdas.py` (`src/status-publisher/`, `P012/EndpointMonitor`, `EndpointUp`) | Mã nguồn khởi tạo ban đầu ở Tuần 1 chưa cập nhật theo bảng quy chuẩn đặt tên thống nhất | Chạy `git mv src/status-updater src/status-publisher`, đồng bộ biến `METRIC_NAMESPACE=P012/EndpointMonitor` và `EndpointUp`, kiểm thử deploy live & unit test khớp hoàn toàn |
| 9 | Tuần 3 | Thảo | CloudWatch Dashboard `P012-MultiRegion-Endpoint-Dashboard` hiển thị biểu đồ trống dù đã đẩy metric thành công | Khung thời gian mặc định của Dashboard là `1h` nên không bao phủ các điểm dữ liệu đẩy trước đó | Chuyển cửa sổ thời gian Dashboard sang `12h` và đẩy 2 đợt metric liên tiếp cách nhau 1 phút để vẽ rõ 2 đường so sánh `us-east-1` và `us-west-2` (*Hình 7.2*) |
| 10 | Tuần 3 | Thảo & Trinh | Lỡ tay xóa thư mục `evidence/w3/` trên nhánh `main` (commit `43d30b7`) khi thao tác đồng bộ nhánh | Xóa nhầm thư mục ảnh minh chứng khi dọn file cục bộ và merge trực tiếp | Dùng lịch sử Git (`git checkout 6510cce -- evidence/w3`) khôi phục toàn vẹn 8 tệp trên nhánh `fix/thao-restore-w3-evidence` (commit `8148924`), nhờ Trinh review và merge qua PR #6 (`8181bad`) |
| 11 | Tuần 3 | Trinh | `incident-recorder` nhận nhầm loại sự cố theo tên Alarm; chạy `alarm-test.sh` trên CloudShell báo `No such file`; `git checkout` báo thiếu nhánh mới | Điều kiện tách loại Alarm ban đầu chưa bao phủ đủ hậu tố; CloudShell mở ở `~` thay vì thư mục repo và chưa chạy `git fetch origin`; file `alarm-test.sh` chưa được mô tả trong `README.md` | Chuẩn hóa hàm `get_type()` trong `incident-recorder`, `git fetch` + `cd p012-aws-endpoint-monitor`, bổ sung hướng dẫn chạy chi tiết vào `test-scripts/README.md` và `README.md` ở Tuần 4 |

![Status Page hiển thị đầy đủ dữ liệu 2 Region và lịch sử sự cố sau khi sửa lỗi ValidationException](../../evidence/w2/thao-06-status-page-live.png)
*Hình 7.1: Kết quả Status Page hoạt động chính xác với đủ 2 Region và bảng sự cố sau khi phát hiện và xử lý lỗi dư dấu cách trong biến `TABLE_NAME`.*

![CloudWatch Dashboard 2 Region hiển thị đủ 2 đường so sánh độ trễ](../../evidence/w3/thao-04-cw-dashboard-multiregion.png)
*Hình 7.2: CloudWatch Dashboard `P012-MultiRegion-Endpoint-Dashboard` hiển thị đầy đủ 2 đường `us-east-1` và `us-west-2` cùng ngưỡng đỏ `1000 ms` sau khi điều chỉnh khung thời gian sang `12h`.*

### 7.2. Bài học kinh nghiệm rút ra

1. **Thống nhất hợp đồng đặt tên (Naming & Schema Contract) ngay từ Tuần 1 và ưu tiên IaC:** Các lỗi lệch tên khóa DynamoDB (`startedA`), lệch namespace (`UptimeMonitor` vs `P012/EndpointMonitor`) hay dư khoảng trắng ở biến môi trường đều xuất phát từ thao tác nhập tay trên Console. Khi chuyển sang quản lý thống nhất bằng `infra/template.yaml` và `infra/deploy.sh`, toàn bộ tên tài nguyên, tag và biến môi trường được chuẩn hóa tuyệt đối và có thể tái tạo ở 2 Region chỉ bằng một lệnh.
2. **CloudWatch Logs là công cụ gỡ lỗi nhanh nhất cho Serverless:** Khi giao diện web chỉ hiện bảng rỗng mà không báo lỗi ra ngoài, việc kiểm tra ngay log JSON từ Lambda trên CloudWatch giúp phát hiện chính xác lỗi `ValidationException` chỉ trong vài giây.
3. **Kỷ luật Git & Pull Request cứu nguy khi có sai sót:** Quy trình làm việc theo nhánh tính năng (`feat/...`, `docs/...`) kết hợp review chéo giữa 2 thành viên giúp dễ dàng truy vết và khôi phục hoàn toàn thư mục `evidence/w3/` bị xóa nhầm mà không mất dữ liệu.
4. **Thích ứng với thay đổi giao diện Cloud & giới hạn môi trường Lab:** Giao diện AWS Console thay đổi liên tục (Lambda 2026, EventBridge Enhanced Builder), do đó hiểu bản chất dịch vụ (ARN của `LabRole`, cơ chế Scheduled Rule, CloudFormation resource types) quan trọng hơn việc thuộc lòng từng nút bấm trên giao diện.
5. **Tư duy FinOps ngay từ buổi thực hành đầu tiên:** Thiết lập `Log Retention = 7 days`, `ReservedConcurrentExecutions = 5`, gắn đủ Tag và chạy `schedule.sh off` cuối buổi giúp kiểm soát hoàn toàn chi phí và giữ an toàn ngân sách Lab.

---

## CHƯƠNG 8. PHÂN CÔNG ĐÓNG GÓP, WORKLOG VÀ KHAI BÁO SỬ DỤNG AI

### 8.1. Tỷ lệ đóng góp và phân công giữa các thành viên

Dự án được thực hiện bởi 2 thành viên với phân chia ranh giới kỹ thuật rõ ràng theo 2 nửa kiến trúc (**Probing/Alerting/IaC** và **Storage/Status Page/Dashboard/FinOps**), duy trì cơ chế review PR chéo nhau hàng tuần và cùng tham gia kiểm thử tích hợp, quay video demo và viết báo cáo.

| Thành viên | MSSV | Tài khoản GitHub / AWS Lab | Vai trò & Hạng mục phụ trách chính | Tổng giờ (4 tuần) | Tỷ lệ đóng góp |
| :--- | :---: | :--- | :--- | :---: | :---: |
| **Phan Thị Thúy Trinh** | `24110358` | `24110358-crypto` / Account `7871-8874-2486` | Khởi tạo repo, sơ đồ kiến trúc, SSM 2 Region, Lambda `target-site` & `checker` 2 Region, EventBridge, CloudWatch Metrics & 6 Alarms, SNS, Lambda `incident-recorder`, CloudFormation `infra/template.yaml`, `deploy.sh`/`cleanup.sh`/`schedule.sh`, test chịu lỗi TC1–TC6, Chương 1–3 & 5 | **36.0 giờ** *(9.0h × 4 tuần)* | **50%** |
| **Lê Thị Thu Thảo** *(Trưởng nhóm cổng HCMUTE)* | `24110328` | `Thuthao24` / Account `9222-6808-9042` | Nghiên cứu & dựng DynamoDB On-Demand, S3 Static Website (`SSE-S3`, Bucket Policy), Lambda `status-publisher`, EventBridge updater, đồng bộ namespace `P012/EndpointMonitor`, CloudWatch Dashboard 2 Region (`infra/dashboard.json`), rà soát bảo mật Storage/Web, tối ưu chi phí & báo cáo Cost Explorer, tổng hợp Báo cáo tuần 1–4, Chương 4 & 6–9 | **36.0 giờ** *(9.0h × 4 tuần)* | **50%** |

### 8.2. Tổng hợp Worklog 4 tuần (đạt chuẩn ≥ 8.0 giờ/tuần/sinh viên)

| Tuần | Mốc thời gian | Phan Thị Thúy Trinh (`24110358`) | Lê Thị Thu Thảo (`24110328`) | Trạng thái duyệt GVHD | Liên kết Worklog trên GitHub |
| :---: | :---: | :---: | :---: | :---: | :--- |
| **Tuần 1** | 04/12 – 11/12/2026 | 9.0 giờ | 9.0 giờ | Đã duyệt | `docs/worklog-w1-trinh.md` · `docs/worklog-w1-thao.md` |
| **Tuần 2** | 12/12 – 18/12/2026 | 9.0 giờ | 9.0 giờ | Đã duyệt | `docs/worklog-w2-trinh.md` · `docs/worklog-w2-thao.md` |
| **Tuần 3** | 15/12 – 25/12/2026 | 9.0 giờ | 9.0 giờ | Đã duyệt | `docs/worklog-w3-trinh.md` · `docs/worklog-w3-thao.md` |
| **Tuần 4** | 18/12 – 01/01/2027 | 9.0 giờ *(dự kiến)* | 9.0 giờ *(dự kiến)* | Đang hoàn thiện | `docs/worklog-w4-trinh.md` · `docs/worklog-w4-thao.md` |
| **Tổng cộng** | **4 tuần** | **36.0 giờ** | **36.0 giờ** | **≥ 32.0 giờ/SV** | Toàn bộ lịch sử commit & PR #1–#9+ trên GitHub |

### 8.3. Phụ lục B — Khai báo sử dụng LLM/AI và Cam kết liêm chính học thuật

Nhóm tuân thủ quy định khai báo minh bạch mọi công cụ AI đã sử dụng trong quá trình thực hiện đồ án (lưu đồng bộ tại `docs/ai-usage-log.md`). Toàn bộ tài nguyên đám mây đều được nhóm tự triển khai, kiểm thử và xác minh thực tế trên 2 tài khoản AWS Academy Learner Lab; cả 2 thành viên hiểu rõ từng dòng cấu hình, mã nguồn và sẵn sàng giải trình trực tiếp tại buổi vấn đáp.

| Ngày | Sinh viên | Phần công việc | Công cụ AI | AI hỗ trợ gì | Sinh viên tự kiểm tra và hoàn thiện |
| :---: | :--- | :--- | :---: | :--- | :--- |
| 08/12/2026 | Lê Thị Thu Thảo | Dịch hướng dẫn đồ án & Kế hoạch 4 tuần | Gemini | Dịch tài liệu hướng dẫn đồ án từ tiếng Anh sang tiếng Việt, gợi ý phân chia công việc 4 tuần cho 2 thành viên | Tự rà soát với yêu cầu đề tài `p012`, thống nhất ranh giới công việc và quy chuẩn đặt tên với Thúy Trinh |
| 10/12/2026 | Phan Thị Thúy Trinh | Kế hoạch làm bài, hướng dẫn Git/GitHub | Claude (Anthropic) | Hướng dẫn tạo repo, commit, push, xử lý lỗi xác thực và xung đột khi push | Tự chạy từng lệnh trên máy, đối chiếu kết quả trên trang GitHub |
| 10/12/2026 | Phan Thị Thúy Trinh | Code Lambda, CloudFormation, script deploy/cleanup | Claude (Anthropic) | Gợi ý code mẫu cho checker, website thử nghiệm, Lambda ghi sự cố, cập nhật trạng thái, template CloudFormation và script | Chạy thử trên Learner Lab, kiểm tra Lambda ở 2 Region trả về `"up": true`; sửa lại thông báo trong script cho gọn |
| 11/12/2026 | Phan Thị Thúy Trinh | Sơ đồ kiến trúc | Claude (Anthropic) | Gợi ý bố cục sơ đồ draw.io theo luồng 9 bước | Tự mở bằng draw.io, chỉnh lại cho gọn, đối chiếu với hệ thống thật rồi xuất PNG |
| 11/12/2026 | Phan Thị Thúy Trinh | Tài liệu Tuần 1 (`README`, `tech-notes`, `flow-notes`, `tagging`, `service-justification`) | Claude (Anthropic) | Góp ý cách viết, đối chiếu tên tài nguyên với file kế hoạch | Tự kiểm tra lại với kế hoạch phân công, chỉ ghi "đã làm" cho phần đã chạy thật, điền kết quả kiểm tra `LabRole` từ CloudShell |
| 11/12/2026 | Lê Thị Thu Thảo | DynamoDB, S3 Static Website & Báo cáo Tuần 1 | Gemini | Gợi ý cấu hình DynamoDB On-Demand, S3 Bucket Policy chỉ đọc `index.html`/`status.json`, lệnh CloudShell kiểm tra Tag và mẫu báo cáo tuần 1 | Tự tạo bảng DynamoDB và S3 trên Learner Lab (`922268089042`, `us-east-1`), tự sửa lỗi Sort key (`startedA` → `startedAt`) và dấu cách thừa ở Tag `Owner`, chụp 4 ảnh minh chứng và mở PR #1 |
| 13/12/2026 | Lê Thị Thu Thảo | Triển khai Lambda `status-updater` & EventBridge | Gemini | Hướng dẫn chọn `LabRole` ở mục `Custom execution role` trên giao diện Lambda mới và cách thêm trigger EventBridge (`rate(5 minutes)`) | Tự deploy code lên Lambda, cấu hình 4 biến môi trường, chạy Test thành công và cấu hình lịch cập nhật tự động `status.json` |
| 13/12/2026 | Lê Thị Thu Thảo | Gỡ lỗi DynamoDB, Status Page & Tối ưu chi phí Tuần 2 | Gemini | Gợi ý cách tạo item trực tiếp trên DynamoDB khi CloudShell timeout, giải thích lỗi `ValidationException` do dư dấu cách biến `TABLE_NAME` | Tự sửa biến môi trường, kiểm chứng Status Page hiện xanh đủ 2 Region và lịch sử sự cố, đặt Log Retention `1 week`, Disable EventBridge cuối buổi, chụp 7 ảnh và mở PR #2 |
| 14/12/2026 | Phan Thị Thúy Trinh | Checker 2 Region, EventBridge | Claude (Anthropic) | Chỉ cách tạo Lambda, rule trên Console mới, giải thích lỗi không tạo được role | Tự tạo trên Learner Lab, bỏ tick execution role, test lại ra `"up": 2` ở cả 2 Region |
| 14/12/2026 | Phan Thị Thúy Trinh | CloudWatch metrics, ảnh minh chứng | Claude (Anthropic) | Chỉ chỗ xem metric, vì sao biểu đồ No data khi đổi Region | Tự chọn lại metric `us-west-2`, chụp 6 ảnh, so namespace với code |
| 14/12/2026 | Phan Thị Thúy Trinh | Rà soát code, template, worklog | Claude (Anthropic) | Góp ý gọn comment, đối chiếu tên tài nguyên với file tagging | Tự đọc lại, sửa `CHECKER_REGION` gõ nhầm, mở PR #3 cho Thảo review |
| 15/12/2026 | Lê Thị Thu Thảo | Đồng bộ `status-publisher` sang `P012/EndpointMonitor` | Gemini | Đối chiếu `infra/template.yaml` & `tests/test_lambdas.py`, gợi ý cập nhật `METRIC_NAMESPACE` và metric `EndpointUp` | Tự đổi tên thư mục `src/status-publisher/`, deploy code mới lên Lambda `us-east-1`, đẩy metric kiểm thử 2 Region và kiểm tra `status.json` cập nhật mới trên S3 |
| 15/12/2026 | Lê Thị Thu Thảo | CloudWatch Dashboard 2 Region & Bảo mật `SSE-S3` | Gemini | Gợi ý cấu hình JSON CloudWatch Dashboard 3 widget (`infra/dashboard.json`) so sánh độ trễ 2 Region | Tự dựng Dashboard `P012-MultiRegion-Endpoint-Dashboard`, chỉnh khung thời gian `12h` hiển thị đủ 2 đường `us-east-1`/`us-west-2`, kiểm tra mã hóa `SSE-S3` và chụp 6 ảnh minh chứng |
| 16/12/2026 | Phan Thị Thúy Trinh | `incident-recorder`, CloudFormation, script Tuần 3 | Claude (Anthropic) | Chỉ ra recorder nhận nhầm loại sự cố theo tên Alarm, gợi ý ghi DynamoDB có điều kiện, viết gọn code recorder, script `deploy`/`cleanup`/`alarm-test` và hướng dẫn triển khai Tuần 3 | Tự deploy 2 stack trên Learner Lab, xác nhận email, chạy `alarm-test.sh` thấy `OPEN` → `CLOSED` và nhận 2 email; đặt reserved concurrency 5; xử lý lỗi CloudShell chưa thấy nhánh mới và chạy script sai thư mục |
| 16/12/2026 | Lê Thị Thu Thảo | Review PR #8 & Báo cáo tiến độ Tuần 3 | Gemini | Gợi ý khung tổng hợp báo cáo tiến độ tuần 3 kèm link commit và ảnh minh chứng của cả 2 thành viên | Tự đọc và kiểm tra PR #8 của Trinh (SNS, 6 Alarms, CloudFormation), bấm Approve & Merge, cập nhật Worklog đủ 9.0h và mở PR #9 hoàn thiện báo cáo tuần 3 |
| 18/12/2026 | Lê Thị Thu Thảo | Cập nhật hướng dẫn chạy script & soạn nửa sau Báo cáo cuối kỳ | Gemini | Gợi ý cấu trúc mục lục hướng dẫn chạy `alarm-test.sh`/`deploy.sh`/`cleanup.sh` và khung trình bày Chương 4, 6, 7, 8, 9 | Tự đối chiếu từng thông số với mã nguồn `template.yaml`, worklog 3 tuần và ảnh minh chứng thật trước khi hoàn thiện bản nộp |
| `[Tuần 4]` | Cả nhóm | `[Cập nhật sau khi hoàn tất test chịu lỗi & video demo Tuần 4]` | Claude / Gemini | `[Ghi ngắn gọn nếu có dùng hỗ trợ kiểm tra lỗi Tuần 4]` | `[Tự thực thi test trên AWS, chụp Cost Explorer, dọn dẹp & quay Demo]` |

---

## CHƯƠNG 9. TÀI LIỆU THAM KHẢO

1. Amazon Web Services, *"AWS Lambda Developer Guide — Configuring reserved concurrency & execution roles,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/lambda/latest/dg/
2. Amazon Web Services, *"Amazon EventBridge User Guide — Creating rules that run on a schedule,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/eventbridge/latest/userguide/
3. Amazon Web Services, *"Amazon CloudWatch User Guide — Publishing custom metrics, Using Alarms, and Cross-Region Dashboards,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/
4. Amazon Web Services, *"Amazon Simple Notification Service (SNS) Developer Guide — Fanout to Lambda & Email Subscriptions,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/sns/latest/dg/
5. Amazon Web Services, *"Amazon DynamoDB Developer Guide — On-Demand Capacity Mode & Conditional Writes,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/
6. Amazon Web Services, *"Amazon S3 User Guide — Hosting a static website, Bucket Policies, and Server-Side Encryption (SSE-S3),"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AmazonS3/latest/userguide/
7. Amazon Web Services, *"AWS Systems Manager User Guide — Parameter Store,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html
8. Amazon Web Services, *"AWS CloudFormation User Guide — Template Anatomy & Serverless Packaging,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/
9. Amazon Web Services, *"AWS Well-Architected Framework — Serverless Applications Lens (Security & Cost Optimization Pillars),"* AWS Whitepapers, 2025–2026. [Online]. Available: https://docs.aws.amazon.com/wellarchitected/latest/serverless-applications-lens/
10. Boto3 & Moto Documentation, *"AWS SDK for Python (Boto3) & Moto AWS Mocking Library,"* 2026. [Online]. Available: https://boto3.amazonaws.com/v1/documentation/api/latest/
11. TS. Huỳnh Xuân Phụng, *"Hướng dẫn Đồ án môn học Điện toán Đám mây (`CLCO332779_05UTExMC`) — Quy định AWS Academy Learner Lab & Đề tài p012,"* Khoa CNTT, Trường Đại học Sư phạm Kỹ thuật TP.HCM, HK1 2026–2027.
