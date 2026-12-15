# Weekly Worklog — Tuần 3

- **Week:** 3 (from 15/12/2026 to 25/12/2026)
- **Student:** Lê Thị Thu Thảo – `24110328`
- **Project:** p012 – Website Uptime Monitoring and Status Page (Serverless)
- **Repo:** `p012-aws-endpoint-monitor`
- **AWS Learner Lab Account:** `922268089042` (Region: `us-east-1`, `us-west-2`)
- **Vai trò chính:** Đồng bộ `status-publisher` sang namespace `P012/EndpointMonitor`, dựng CloudWatch Dashboard so sánh 2 Region, rà soát bảo mật Storage/Web & kiểm tra IaC.

| Ngày | Công việc đã thực hiện | Giờ | Dịch vụ / Tài nguyên AWS | Minh chứng (link / tệp) | Vấn đề gặp phải & Cách giải quyết |
| :---: | :--- | :---: | :--- | :--- | :--- |
| 15/12/2026 | Rà soát `infra/template.yaml` và `tests/test_lambdas.py` sau PR #3 của Trinh; đổi tên thư mục `src/status-updater` → `src/status-publisher` và sửa `lambda_function.py` đồng bộ namespace `P012/EndpointMonitor` (`METRIC_NAMESPACE`) và metric `EndpointUp` | 2.0 | Lambda, GitHub (`feat/thao-w3-sync-dashboard`) | `src/status-publisher/lambda_function.py`; commit `18e8391`; `evidence/w3/thao-00-code-namespace-synced.png` | Phát hiện `infra/template.yaml` và `tests/test_lambdas.py` trỏ tới `src/status-publisher/` trong khi repo cũ đang đặt `src/status-updater/` và dùng `UptimeMonitor`/`Up` → đã đổi tên thư mục bằng `git mv` và đồng bộ biến môi trường `METRIC_NAMESPACE` |
| 15/12/2026 | Deploy code mới lên AWS Lambda `us-east-1`, dùng CloudShell đẩy dữ liệu kiểm thử `EndpointUp` & `LatencyMs` cho cả `us-east-1` (`145`, `152 ms`) và `us-west-2` (`230`, `245 ms`), chạy Test xác nhận `status.json` cập nhật mới lên S3 | 1.5 | Lambda, CloudWatch Metrics, S3, CloudShell (`us-east-1`, `us-west-2`) | `evidence/w3/thao-01-put-metrics-cloudshell.png`; `thao-02-status-updater-synced.png`; `thao-03-status-page-synced.png` | Đẩy 2 đợt metric cách nhau 1 phút cho cả 2 Region để chuẩn bị dữ liệu vẽ đồ thị đường cho CloudWatch Dashboard |
| *(Dự kiến)* | Dựng CloudWatch Dashboard `P012-MultiRegion-Endpoint-Dashboard` so sánh `LatencyMs` và `EndpointUp` giữa `us-east-1` và `us-west-2`, xuất cấu hình JSON vào `infra/` | *(2.5)* | CloudWatch Dashboard | `evidence/w3/thao-04-cw-dashboard-multiregion.png` | *(Đang thực hiện)* |
| *(Dự kiến)* | Rà soát bảo mật Storage/Web (SSE-S3, Bucket Policy least-privilege, DynamoDB Encryption, kiểm tra Git sạch secret), review PR Tuần 3 của Trinh và tổng hợp Báo cáo tiến độ Tuần 3 | *(3.0)* | S3, DynamoDB, CloudFormation, GitHub | `evidence/w3/thao-05-security-encryption.png`; `docs/24110358_24110328_Bao-cao-tien-do-tuan-3.md` | *(Đang thực hiện)* |
| **Đã hoàn thành** | | **3.5 / 9.0** | *(Cập nhật đủ ≥ 8.0 giờ trước hạn 25/12)* | | |
