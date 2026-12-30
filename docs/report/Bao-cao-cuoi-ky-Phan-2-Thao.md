# BÁO CÁO CUỐI KỲ ĐỒ ÁN ĐIỆN TOÁN ĐÁM MÂY (PHẦN 2 — CHƯƠNG 4, 6, 7, 8, 9)

- **Đề tài:** `p012` – Hệ thống Giám sát Website Đa vùng và Trang Trạng thái Tự động (*Website Uptime Monitoring and Status Page — Group: Serverless*)
- **Môn học:** Điện toán Đám mây (`CLCO332779_05UTExMC`) — Đợt 2, HK1 2026–2027
- **Trường:** Trường Đại học Công nghệ Kỹ thuật TP. Hồ Chí Minh
- **Giảng viên hướng dẫn:** TS. Huỳnh Xuân Phụng
- **Nhóm thực hiện:**
  - **SV1:** Phan Thị Thúy Trinh — MSSV `24110358` *(Phụ trách Chương 1, 2, 3, 5)*
  - **SV2:** Lê Thị Thu Thảo — MSSV `24110328` *(Phụ trách Chương 4, 6, 7, 8, 9 & Phụ lục)*
- **Kho mã nguồn (GitHub):** https://github.com/24110358-crypto/p012-aws-endpoint-monitor

> **Ghi chú đồng bộ:** Tài liệu Markdown này là bản lưu phần nội dung **Chương 4, Chương 6, Chương 7, Chương 8, Chương 9 và Phụ lục B** (phần của Lê Thị Thu Thảo), đã được đồng bộ 100% với bản Word ghép chính thức của cả nhóm (`docs/report/Bao_Cao_Cuoi_Ky_P012.docx`, 9 chương đầy đủ) sau khi đối chiếu mã nguồn `infra/template.yaml` và số liệu AWS Cost Explorer của cả 2 tài khoản (`$0.56` của Thảo và `$1.43` của Trinh).

---

## CHƯƠNG 4. BẢO MẬT, PHÂN QUYỀN VÀ TUÂN THỦ RÀNG BUỘC AWS LEARNER LAB

Mặc dù hệ thống `p012` được xây dựng theo kiến trúc **Serverless** trên môi trường **AWS Academy Learner Lab** (không sử dụng EC2 hay VPC công khai), nhóm vẫn áp dụng các nguyên tắc bảo mật cốt lõi trong trụ cột *Security Pillar* của AWS Well-Architected Framework: **Đặc quyền tối thiểu (Least Privilege)**, **Mã hóa dữ liệu lưu trữ & truyền tải (Encryption at Rest & in Transit)**, **Kiểm soát giới hạn thực thi (Throttling/Concurrency Cap)**, **Không nhúng thông tin cấu hình nhạy cảm vào mã nguồn**, và **Bảo vệ giao diện người dùng (Frontend XSS Mitigation)**.

### 4.1. Kiểm soát danh tính, phân quyền (IAM) và giới hạn AWS Learner Lab

Môi trường AWS Academy Learner Lab không cấp quyền tạo mới hoặc chỉnh sửa IAM User, IAM Role hay IAM Policy (thao tác `iam:CreateRole` bị chặn). Nhóm đã thiết kế toàn bộ hệ thống và mẫu CloudFormation (`infra/template.yaml`) tuân thủ nghiêm ngặt ràng buộc này:

1. **Tái sử dụng duy nhất `LabRole` có sẵn:**
   - Cả **5 hàm Lambda** (`p012-epmon-checker-use1`, `p012-epmon-checker-usw2`, `p012-epmon-target-site`, `p012-epmon-incident-recorder`, `p012-epmon-status-publisher`) đều tham chiếu trực tiếp ARN của `LabRole` thông qua hàm nội tại CloudFormation `!Sub arn:${AWS::Partition}:iam::${AWS::AccountId}:role/LabRole`.
   - Không tạo bất kỳ IAM User hay cặp Access Key tĩnh nào; mọi thao tác CLI thực hiện trực tiếp trong **AWS CloudShell** sử dụng phiên xác thực tạm thời của Learner Lab.
2. **Giới hạn phạm vi gọi hàm bằng Resource-based Policy (`AWS::Lambda::Permission`):**
   - Vì `LabRole` có phạm vi quyền khá rộng và không thể thu hẹp trong Learner Lab, kiểm soát thực thi tập trung vào quyền gọi hàm.
   - Hàm `p012-epmon-incident-recorder` chỉ cho phép dịch vụ `sns.amazonaws.com` kích hoạt từ đúng 2 ARN của Topic cảnh báo của nhóm (`us-east-1` và cross-region `us-west-2`), không mở công khai cho nguồn khác.
   - Các hàm `checker` và `status-publisher` chỉ cho phép `events.amazonaws.com` kích hoạt từ đúng `SourceArn` của EventBridge Rule tương ứng.
   - Riêng website mục tiêu `p012-epmon-target-site` được mở công khai qua **Lambda Function URL** (`AuthType: NONE`) để phục vụ kiểm thử truy cập HTTP từ các checker.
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
| **Amazon S3 (Mã hóa lưu trữ)** | Mã hóa mặc định phía máy chủ | Bật mặc định `SSE-S3` (thuật toán `AES-256`) | Mọi đối tượng ghi mới lên S3 tự động được mã hóa khi lưu trữ |
| **Amazon DynamoDB** | Mã hóa lưu trữ & Ghi có điều kiện | Mã hóa mặc định bằng AWS owned key (`AES-256`); dùng `ConditionExpression="attribute_not_exists(startedAt)"` trong `incident-recorder` | Bảo vệ dữ liệu lịch sử sự cố và chống ghi đè / trùng lặp bản ghi khi SNS phát lại thông điệp (idempotency) |
| **Amazon S3 (Bucket Artifacts)** | Riêng tư hoàn toàn (Private) | Bucket `p012-epmon-artifacts-<AccountId>-<region>` bật mặc định `Block all public access` | Không lộ mã nguồn gói Lambda CloudFormation ra ngoài |

Cấu hình **Bucket Policy tối thiểu** áp dụng trong `infra/template.yaml` (dòng 346–363) cho bucket Status Page theo Account ID (`p012-status-page-${AWS::AccountId}`):

```yaml
Statement:
  - Sid: PublicReadStatusPageOnly
    Effect: Allow
    Principal: "*"
    Action: s3:GetObject
    Resource:
      - !Sub ${StatusBucket.Arn}/index.html
      - !Sub ${StatusBucket.Arn}/status.json
      - !Sub ${StatusBucket.Arn}/style.css
      - !Sub ${StatusBucket.Arn}/app.js
```

![Xác nhận mã hóa mặc định SSE-S3 trên Amazon S3](../../evidence/w3/thao-05-security-encryption.png)
*Hình 4.2: Minh chứng bật mã hóa mặc định `SSE-S3` trên S3 Bucket tạo tay ở Tuần 1 `p012-status-page-24110358-24110328` (Account `9222-6808-9042`, `us-east-1`).*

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
   - Hệ thống chỉ giám sát trang mục tiêu thuộc sở hữu nhóm (`p012-epmon-target-site`) và trang công khai mẫu `https://example.com` (chỉ dùng ở Tuần 2) với tần suất thấp (`rate(5 minutes)` khi chạy thường, `rate(1 minute)` ngắn hạn lúc kiểm thử), không gây tải bất thường lên hệ thống bên ngoài.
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
6. **Tắt lịch chạy EventBridge sau mỗi buổi thực hành (`infra/schedule.sh off`):** Trong các ngày không thực hiện kiểm thử hoặc quay demo, nhóm tắt toàn bộ EventBridge rules ở 2 Region để số lượt gọi Lambda và CloudWatch Metrics phát sinh giảm về 0. Tuy nhiên, Dashboard và Alarm tính phí theo thời gian tồn tại nên vẫn phát sinh khoảng \$0.12/ngày khi lịch đã tắt. Muốn dừng hẳn chi phí thì phải xóa bằng `cleanup.sh`.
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
| **Amazon CloudWatch Dashboard** | 1 Dashboard | Theo số thực tế trên Cost Explorer: khoảng \$0.10/ngày | **\$3.00** |
| **Amazon CloudWatch Logs** | < 50 MB log / tháng, lưu giữ 7 ngày | \$0.50 / GB ingestion + \$0.03 / GB storage | **\$0.03** |
| **Amazon SNS** | Standard Topic + < 200 email cảnh báo | Miễn phí 1.000 email đầu tiên / tháng | **\$0.00** |
| **Amazon DynamoDB** | On-Demand: < 100 WCU ghi sự cố + ~8.640 RCU truy vấn, dung lượng < 1 MB | \$1.25 / 1M WCU + \$0.25 / 1M RCU | **\$0.01** |
| **Amazon S3** | ~6 KB dữ liệu + ~8.640 PUT `status.json` + < 2.000 GET | \$0.005 / 1.000 PUT + \$0.023 / GB | **\$0.05** |
| **SSM Parameter Store** | 2 Standard Parameters (`us-east-1`, `us-west-2`) | Miễn phí Standard Tier | **\$0.00** |
| **Tổng cộng ước tính (chạy 24/7 cả tháng)** | | | **~\$5.08 / tháng** |

> **Nhận xét:** Chi phí vận hành liên tục 24/7 ước tính khoảng **\$5.08/tháng**, trong đó CloudWatch chiếm khoảng 97%, riêng Dashboard khoảng 59%. Chi phí thực tế tính đến lúc trích xuất là \$0.56 (Account Thảo) và \$1.43 (Account Trinh), chưa trừ credit. Nếu cần giảm chi phí, việc nên làm trước tiên là xóa Dashboard khi không sử dụng.

### 6.3. Báo cáo chi phí thực tế từ AWS Cost Explorer (Tuần 4)

Nhóm trích xuất báo cáo chi phí thực tế (độ phân giải `Daily`) từ **AWS Cost Explorer** phân tích theo **Dịch vụ (Service)**, **Region** và **Usage type**. Lưu ý về giới hạn môi trường: tài khoản học viên AWS Academy Learner Lab không có quyền bật *User-Defined Cost Allocation Tags* trên Management Account nên mục `Group by: Tag` trên Cost Explorer không hiện sẵn khóa `Project`/`Owner`; do đó nhóm đối chiếu chi phí trực tiếp theo **Service + Region + Usage type** và xác minh Tag chuẩn thông qua API `resourcegroupstaggingapi`.

| Tài khoản Learner Lab | Thành viên | Chi tiết chi phí (`01/12 – 22/12/2026`) | Chi phí thực tế (USD) | Ghi chú |
| :--- | :--- | :--- | :---: | :--- |
| `9222-6808-9042` | Lê Thị Thu Thảo | **CloudWatch: \$0.56** (`01/12 – 21/12/2026`, thuộc `Global`, bắt đầu từ 15/12 khi dựng Dashboard: \$0.04 ngày 15/12, \$0.10/ngày giai đoạn 16–20/12, \$0.03 ngày 21/12); **S3, DynamoDB, Lambda, SNS, CloudFormation, KMS: đều \$0.00** | **\$0.56** *(TB \$0.03/ngày)* | Đã kiểm chứng thực tế trên Cost Explorer & dọn sạch |
| `7871-8874-2486` | Phan Thị Thúy Trinh | **CloudWatch: \$1.43** (`01/12 – 22/12/2026`), gồm Dashboard \$1.18 (`DashboardsUsageHour-Basic`), Alarm \$0.24 (`AlarmMonitorUsage`), Metric \$0.02 (`MetricMonitorUsage`) (số từng dòng đã làm tròn); các dịch vụ khác đều \$0.00 | **\$1.43** | Trước khi trừ credit của lab |
| **Đánh giá so với ngân sách Lab** | **2 tài khoản Lab** | **CloudWatch chiếm gần 100% chi phí thực tế, chủ yếu là Dashboard** | **< 2% ngân sách \$100** | Đạt tốt tiêu chí kiểm soát ngân sách |

Bảng giá AWS ghi miễn phí 3 Dashboard đầu tiên, tuy nhiên khi xem theo **Usage type** trên tài khoản của Trinh, dòng `DashboardsUsageHour-Basic` vẫn bị tính **\$1.18** (chiếm khoảng 83% tổng chi phí, tương đương ~\$0.10/ngày). Trên tài khoản của Thảo, chi phí \$0.10/ngày thuộc `Global` cũng bắt đầu đúng từ ngày 15/12 khi dựng Dashboard. Nhóm chưa xác định chắc chắn lý do tài khoản lab không được áp dụng mức miễn phí này từ giao diện tài khoản con.

![AWS Cost Explorer theo Service tháng 12/2026 - Tài khoản Thảo](../../evidence/cost-cleanup/thao-cost-01-by-service.png)
*Hình 6.3: Báo cáo AWS Cost Explorer (`01/12 – 21/12/2026`, `Daily`, `Group by: Service`) trên Account `9222-6808-9042`: tổng chi phí \$0.56 (CloudWatch \$0.56; S3, DynamoDB, Lambda, SNS đều \$0.00).*

![AWS Cost Explorer theo Region tháng 12/2026 - Tài khoản Thảo](../../evidence/cost-cleanup/thao-cost-02-by-region.png)
*Hình 6.4: Báo cáo AWS Cost Explorer (`Group by: Region`) trên Account `9222-6808-9042`: chi phí phát sinh từ ngày 15/12 (\$0.04) và 16–20/12 (\$0.10/ngày) thuộc CloudWatch `Global`, trong khi `us-east-1` và `us-west-2` đều \$0.00.*

![AWS Cost Explorer theo Service tháng 12/2026 - Tài khoản Trinh](../../evidence/cost-cleanup/trinh-cost-01-by-service.png)
*Hình 6.5: Báo cáo AWS Cost Explorer (`01/12 – 22/12/2026`, `Daily`, `Group by: Service`, loại trừ Credit) trên Account `7871-8874-2486`: tổng chi phí \$1.43, toàn bộ là CloudWatch.*

![AWS Cost Explorer theo Usage type tháng 12/2026 - Tài khoản Trinh](../../evidence/cost-cleanup/trinh-cost-03-by-usage-type.png)
*Hình 6.6: Báo cáo AWS Cost Explorer (`Group by: Usage type`) trên Account `7871-8874-2486`: `DashboardsUsageHour-Basic` chiếm \$1.18 (~83%), `AlarmMonitorUsage` 2 Region \$0.24 và `MetricMonitorUsage` \$0.02.*

### 6.4. Quy trình dọn dẹp tài nguyên và kiểm chứng sạch (Zero Residue)

Sau khi hoàn tất kiểm thử tái lập IaC, chịu lỗi TC1–TC5 và trích xuất Cost Explorer, nhóm thực hiện dọn dẹp triệt để tài nguyên trên tài khoản `9222-6808-9042` lúc `2026-12-21T16:22:57Z` (`23:22:57 GMT+7`) theo đúng trình tự phụ thuộc:

1. **Làm rỗng S3 Bucket trước khi xóa Stack:** Vì CloudFormation không thể xóa S3 Bucket đang còn chứa đối tượng (`index.html`, `status.json`), script `infra/cleanup.sh --yes` thực hiện `aws s3 rm --recursive` trước tiên.
2. **Xóa CloudFormation Stack theo thứ tự ngược (`secondary` trước, `primary` sau):**
   - Xóa `p012-epmon-secondary` tại `us-west-2` và chờ `stack-delete-complete`.
   - Xóa `p012-epmon-primary` tại `us-east-1` và chờ `stack-delete-complete`.
3. **Dọn sạch tài nguyên tạo tay ở Tuần 1–2 và tài nguyên phụ trợ:**
   - Xóa toàn bộ EventBridge rules, Lambda functions, CloudWatch Alarms, SNS topic, DynamoDB `p012-epmon-incident-history`, Dashboard, bucket artifacts (`p012-epmon-artifacts-922268089042-*`), SSM Parameter `/p012/epmon/endpoints-config`, và CloudWatch Log Groups ở cả 2 Region.
   - Xóa triệt để bucket S3 tạo tay từ Tuần 1 bằng `aws s3 rb s3://p012-status-page-24110358-24110328 --force --region us-east-1`.
4. **Kiểm chứng không còn sót tài nguyên (Verification):** Chạy `aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=P012-EndpointMonitor` tại cả `us-east-1` và `us-west-2`, xác nhận cả 2 Region trả về **trống hoàn toàn**.

Riêng tài khoản `7871-8874-2486` của Phan Thị Thúy Trinh được giữ lại để quay Video Demo ngày 28/12/2026 và đã dọn sạch lúc 30/12/2026 10:15:11 UTC.

![Dọn dẹp tài khoản Trinh](../../evidence/cost-cleanup/trinh-cleanup-01-zero-residue.png)
*Hình 6.8: Dọn dẹp Account `7871-8874-2486`, tìm theo tag ở 2 Region đều rỗng.*

![Bằng chứng chạy cleanup.sh và kiểm chứng không còn sót tài nguyên 2 Region](../../evidence/cost-cleanup/thao-cleanup-01-cloudshell-zero-residue.png)
*Hình 6.7: Minh chứng chạy `infra/cleanup.sh --yes`, xóa sạch bucket Tuần 1 và kiểm tra `resourcegroupstaggingapi` tại `us-east-1` & `us-west-2` đều trả về rỗng lúc `2026-12-21T16:22:57Z`.*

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
5. **Kiểm tra AWS Cost Explorer sớm và nhóm theo `Usage type`:** Thay vì chỉ ước tính theo bảng giá lý thuyết, việc kiểm tra Cost Explorer sớm theo `Usage type` giúp phát hiện khoản phí cố định `DashboardsUsageHour-Basic` (~`\$0.10/ngày`) và hiểu rõ `schedule.sh off` không tắt được phí tồn tại của Dashboard/Alarm mà cần `cleanup.sh` khi kết thúc.

---

## CHƯƠNG 8. PHÂN CÔNG ĐÓNG GÓP, WORKLOG VÀ KHAI BÁO SỬ DỤNG AI

### 8.1. Tỷ lệ đóng góp và phân công giữa các thành viên

Dự án được thực hiện bởi 2 thành viên với phân chia ranh giới kỹ thuật rõ ràng theo 2 nửa kiến trúc (**Probing/Alerting/IaC** và **Storage/Status Page/Dashboard/FinOps**), duy trì cơ chế review PR chéo nhau hàng tuần và cùng tham gia kiểm thử tích hợp, quay video demo và viết báo cáo.

| Thành viên | MSSV | Tài khoản GitHub / AWS Lab | Vai trò & Hạng mục phụ trách chính | Tổng giờ (4 tuần) | Tỷ lệ đóng góp |
| :--- | :---: | :--- | :--- | :---: | :---: |
| **Phan Thị Thúy Trinh** | `24110358` | `24110358-crypto` / Account `7871-8874-2486` | Khởi tạo repo, sơ đồ kiến trúc, SSM 2 Region, Lambda `target-site` & `checker` 2 Region, EventBridge, CloudWatch Metrics & 6 Alarms, SNS, Lambda `incident-recorder`, CloudFormation `infra/template.yaml`, `deploy.sh`/`cleanup.sh`/`schedule.sh`, test chịu lỗi TC1–TC6, Chương 1–3 & 5 | 36.0 giờ | **50%** |
| **Lê Thị Thu Thảo** *(Trưởng nhóm cổng HCMUTE)* | `24110328` | `Thuthao24` / Account `9222-6808-9042` | Nghiên cứu & dựng DynamoDB On-Demand, S3 Static Website (`SSE-S3`, Bucket Policy), Lambda `status-publisher`, EventBridge updater, đồng bộ namespace `P012/EndpointMonitor`, CloudWatch Dashboard 2 Region (`infra/dashboard.json`), rà soát bảo mật Storage/Web, kiểm thử TC1–TC5, báo cáo Cost Explorer, tổng hợp Báo cáo tuần 1–4, Chương 4 & 6–9 | **36.0 giờ** *(9.0h × 4 tuần)* | **50%** |

### 8.2. Tổng hợp Worklog 4 tuần (yêu cầu ≥ 8.0 giờ/tuần/sinh viên)

| Tuần | Mốc thời gian | Phan Thị Thúy Trinh (`24110358`) | Lê Thị Thu Thảo (`24110328`) | Liên kết Worklog trên GitHub |
| :---: | :---: | :---: | :---: | :--- |
| **Tuần 1** | 04/12 – 11/12/2026 | 9.0 giờ | 9.0 giờ | `docs/worklog-w1-trinh.md` · `docs/worklog-w1-thao.md` |
| **Tuần 2** | 12/12 – 18/12/2026 | 9.0 giờ | 9.0 giờ | `docs/worklog-w2-trinh.md` · `docs/worklog-w2-thao.md` |
| **Tuần 3** | 15/12 – 25/12/2026 | 9.0 giờ | 9.0 giờ | `docs/worklog-w3-trinh.md` · `docs/worklog-w3-thao.md` |
| **Tuần 4** | 18/12 – 01/01/2027 | 9.0 giờ | 9.0 giờ | `docs/worklog-w4-trinh.md` · `docs/worklog-w4-thao.md` |
| **Tổng cộng** | **4 tuần** | **36.0 giờ** | **36.0 giờ** | Toàn bộ lịch sử commit & PR #1–#13 trên GitHub |

### 8.3. Phụ lục B — Khai báo sử dụng LLM/AI và Cam kết liêm chính học thuật

Nhóm tuân thủ quy định khai báo minh bạch mọi công cụ AI đã sử dụng trong quá trình thực hiện đồ án (lưu đồng bộ tại `docs/ai-usage-log.md`). Các lệnh triển khai, kiểm thử và ảnh minh chứng do hai thành viên tự thực hiện trên tài khoản AWS Academy Learner Lab của mình. Nhóm chịu trách nhiệm về nội dung báo cáo.

| Ngày | Sinh viên | Phần công việc | Công cụ AI | AI hỗ trợ gì | Sinh viên tự kiểm tra và hoàn thiện |
| :---: | :--- | :--- | :---: | :--- | :--- |
| 10/12/2026 | Phan Thị Thúy Trinh | Kế hoạch làm bài, hướng dẫn Git/GitHub | Claude (Anthropic) | Hướng dẫn tạo repo, commit, push, xử lý lỗi xác thực và xung đột khi push | Tự chạy từng lệnh trên máy, đối chiếu kết quả trên trang GitHub |
| 10/12/2026 | Phan Thị Thúy Trinh | Code Lambda, CloudFormation, script deploy/cleanup | Claude (Anthropic) | Gợi ý code mẫu cho checker, website thử nghiệm, Lambda ghi sự cố, cập nhật trạng thái, template CloudFormation và script | Chạy thử trên Learner Lab, kiểm tra Lambda ở 2 Region trả về `"up": true`; sửa lại thông báo trong script cho gọn |
| 11/12/2026 | Phan Thị Thúy Trinh | Sơ đồ kiến trúc | Claude (Anthropic) | Gợi ý bố cục sơ đồ draw.io theo luồng 9 bước | Tự mở bằng draw.io, chỉnh lại cho gọn, đối chiếu với hệ thống thật rồi xuất PNG |
| 11/12/2026 | Phan Thị Thúy Trinh | Tài liệu Tuần 1 (`README`, `tech-notes`, `flow-notes`, `tagging`, `service-justification`) | Claude (Anthropic) | Góp ý cách viết, đối chiếu tên tài nguyên với file kế hoạch | Tự kiểm tra lại với kế hoạch phân công, chỉ ghi "đã làm" cho phần đã chạy thật, điền kết quả kiểm tra `LabRole` từ CloudShell |
| 11/12/2026 | Lê Thị Thu Thảo | Cấu hình DynamoDB & S3 Static Website | Gemini | Tra cứu thiết lập DynamoDB On-Demand và S3 Bucket Policy chỉ đọc file tĩnh | Tự tạo bảng DynamoDB và S3 trên Learner Lab (`922268089042`), sửa lỗi Sort key `startedAt` và Tag `Owner`, chụp minh chứng |
| 13/12/2026 | Lê Thị Thu Thảo | Gỡ lỗi Lambda `status-updater` & EventBridge | Gemini | Giải thích lỗi `ValidationException` khi truy vấn DynamoDB và vị trí chọn `LabRole` trên giao diện Lambda mới | Tự sửa dấu cách thừa ở biến `TABLE_NAME`, cấu hình EventBridge, kiểm tra Status Page live và đặt Log Retention `1 week` |
| 14/12/2026 | Phan Thị Thúy Trinh | Checker 2 Region, EventBridge | Claude (Anthropic) | Chỉ cách tạo Lambda, rule trên Console mới, giải thích lỗi không tạo được role | Tự tạo trên Learner Lab, bỏ tick execution role, test lại ra `"up": 2` ở cả 2 Region |
| 14/12/2026 | Phan Thị Thúy Trinh | CloudWatch metrics, ảnh minh chứng | Claude (Anthropic) | Chỉ chỗ xem metric, vì sao biểu đồ No data khi đổi Region | Tự chọn lại metric `us-west-2`, chụp 6 ảnh, so namespace với code |
| 14/12/2026 | Phan Thị Thúy Trinh | Rà soát code, template, worklog | Claude (Anthropic) | Góp ý gọn comment, đối chiếu tên tài nguyên với file tagging | Tự đọc lại, sửa `CHECKER_REGION` gõ nhầm, mở PR #3 cho Thảo review |
| 15/12/2026 | Lê Thị Thu Thảo | CloudWatch Dashboard 2 Region | Gemini | Tra cứu cú pháp JSON widget CloudWatch so sánh `LatencyMs` 2 Region | Tự đồng bộ `src/status-publisher/` sang `P012/EndpointMonitor`, dựng Dashboard `P012-MultiRegion-Endpoint-Dashboard` khung `12h` và kiểm tra mã hóa `SSE-S3` |
| 16/12/2026 | Phan Thị Thúy Trinh | `incident-recorder`, CloudFormation, script Tuần 3 | Claude (Anthropic) | Chỉ ra recorder nhận nhầm loại sự cố theo tên Alarm, gợi ý ghi DynamoDB có điều kiện, viết gọn code recorder, script `deploy`/`cleanup`/`alarm-test` và hướng dẫn triển khai Tuần 3 | Tự deploy 2 stack trên Learner Lab, xác nhận email, chạy `alarm-test.sh` thấy `OPEN` → `CLOSED` và nhận 2 email; đặt reserved concurrency 5; xử lý lỗi CloudShell chưa thấy nhánh mới và chạy script sai thư mục |
| 21/12/2026 | Lê Thị Thu Thảo | Kiểm tra chi phí Cost Explorer Tuần 4 | Gemini | Giải thích giới hạn Cost Allocation Tag của Learner Lab trên AWS Cost Explorer | Tự tái lập 2 Region bằng `deploy.sh`, chạy kiểm thử TC1–TC5, xuất Cost Explorer (\$0.56) theo Service/Region và dọn sạch tài nguyên |
| 23/12/2026 | Phan Thị Thúy Trinh | Kiểm thử, demo, tài liệu Tuần 4 | Claude (Anthropic) | Hướng dẫn dựng lại và chạy TC1 đến TC6, phân tích số liệu Cost Explorer, chỉnh kịch bản demo, soạn nháp worklog, README minh chứng, báo cáo tuần và Chương 1, 2, 3, 5 | Tự chạy `cleanup.sh`, `deploy.sh`, TC1 đến TC6, chụp 14 ảnh, lọc Cost Explorer, commit và push (PR #12) |
| 24/12/2026 | Phan Thị Thúy Trinh | Ghép báo cáo cuối kỳ | Claude (Anthropic) | Ghép 2 phần, biên tập lại lời văn các chương, sửa Chương 6 theo số liệu Cost Explorer, trình bày file Word | Xem file Word đã ghép, yêu cầu đổi kiểu trình bày các bảng |
| 26/12/2026 | Phan Thị Thúy Trinh | Kịch bản demo, tài liệu Tuần 4 | Claude (Anthropic) | Sửa kịch bản demo cho account `787188742486`, đối chiếu PR #13 với số liệu Cost Explorer, tách Chương 1, 2, 3, 5 từ file Word sang Markdown, cập nhật worklog và báo cáo tuần; đến 30/12 điền số liệu cuối và đổi kiểu bảng trong file Word | Chốt lời thoại ở một số cảnh, dùng kịch bản để quay video demo ngày 28/12 |

---

## CHƯƠNG 9. TÀI LIỆU THAM KHẢO

1. Amazon Web Services, *"AWS Lambda Developer Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/lambda/latest/dg/
2. Amazon Web Services, *"Amazon EventBridge User Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/eventbridge/latest/userguide/
3. Amazon Web Services, *"Amazon CloudWatch User Guide"* và *"Amazon CloudWatch Pricing,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/ và https://aws.amazon.com/cloudwatch/pricing/
4. Amazon Web Services, *"Amazon Simple Notification Service (SNS) Developer Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/sns/latest/dg/
5. Amazon Web Services, *"Amazon DynamoDB Developer Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/
6. Amazon Web Services, *"Amazon S3 User Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AmazonS3/latest/userguide/
7. Amazon Web Services, *"AWS Systems Manager Parameter Store,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html
8. Amazon Web Services, *"AWS CloudFormation User Guide,"* AWS Documentation, 2026. [Online]. Available: https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/
9. Amazon Web Services, *"Serverless Applications Lens — AWS Well-Architected Framework,"* AWS Whitepapers. [Online]. Available: https://docs.aws.amazon.com/wellarchitected/latest/serverless-applications-lens/
10. Boto3 & Moto Documentation, *"AWS SDK for Python (Boto3) & Moto AWS Mocking Library,"* 2026. [Online]. Available: https://boto3.amazonaws.com/v1/documentation/api/latest/
11. TS. Huỳnh Xuân Phụng, *"Hướng dẫn Đồ án môn học Điện toán Đám mây (`CLCO332779_05UTExMC`),"* Khoa Công nghệ Thông tin, Trường Đại học Công nghệ Kỹ thuật TP. Hồ Chí Minh, HK1 2026–2027.
