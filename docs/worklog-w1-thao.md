# Weekly Worklog — Tuần 1

- **Week:** 1
- **Student:** Lê Thị Thu Thảo – `24110328`
- **Project:** p012 – Website Uptime Monitoring and Status Page (Serverless)
- **Repo:** `p012-aws-endpoint-monitor`
- **AWS Learner Lab Account:** `922268089042` (Region: `us-east-1`)
- **Vai trò chính:** Nghiên cứu DynamoDB & S3 Static Website, dựng tài nguyên lưu trữ nền tảng, kiểm tra Tag & tổng hợp báo cáo tiến độ Tuần 1

| Ngày | Công việc đã thực hiện | Giờ | Dịch vụ / Tài nguyên AWS | Minh chứng (link / tệp) | Vấn đề gặp phải & Cách giải quyết |
| :---: | :--- | :---: | :--- | :--- | :--- |
| 08/12/2026 | Nghiên cứu DynamoDB (On-Demand, Partition/Sort Key), S3 Static Website Hosting, Bucket Policy và cơ chế tính phí Serverless | 2.0 | DynamoDB, S3 | `docs/service-justification.md` | Chọn DynamoDB chế độ On-Demand thay vì Provisioned để tiết kiệm ngân sách Lab khi hệ thống chạy tần suất thấp |
| 09/12/2026 | Rà soát sơ đồ kiến trúc v1 cùng Thúy Trinh, thống nhất schema DynamoDB (`endpoint`, `startedAt`) và cấu trúc `status.json` | 2.5 | DynamoDB, S3, Kiến trúc 6 dịch vụ | `architecture/architecture-diagram.drawio`; `docs/tagging-naming.md` | Thống nhất đúng tên khóa `endpoint` và `startedAt` để khớp với code Lambda `incident-recorder` của Trinh |
| 11/12/2026 | Tạo bảng DynamoDB `p012-epmon-incident-history` (On-Demand) và S3 Static Website `p012-status-page-24110358-24110328` (Bucket Policy chỉ mở `index.html` & `status.json`, SSE-S3, gắn tag `Project`, `Owner`); upload test `frontend/index.html` và kiểm tra Tag qua CloudShell | 3.0 | DynamoDB, S3, CloudShell (`us-east-1`) | `evidence/w1/dynamodb-table-use1.png`; `evidence/w1/s3-bucket-use1.png`; `evidence/w1/s3-status-page-preview.png`; `evidence/w1/thao-tags-use1.png` | 1) Lần tạo DynamoDB đầu gõ thiếu chữ `t` ở Sort key (`startedA`) → đã xóa bảng và tạo lại đúng `startedAt`. 2) Tag `Owner ` trên S3 bị dư dấu cách cuối → đã sửa lại thành `Owner` và xác nhận lại bằng lệnh `resourcegroupstaggingapi` trên CloudShell |
| 11/12/2026 | Soát chéo minh chứng với Thúy Trinh, đẩy commit lên GitHub, hoàn thiện Worklog và Báo cáo tiến độ Tuần 1 | 1.5 | GitHub, AWS Console | `docs/worklog-w1-thao.md`; `docs/24110358_24110328_Bao-cao-tien-do-tuan-1.md` | Kiểm tra đầy đủ 4 ảnh không crop, hiển thị rõ Account ID `9222-6808-9042`, Region `us-east-1` và đồng hồ hệ thống |
| **Tổng cộng** | | **9.0** | *(Yêu cầu ≥ 8.0 giờ)* | | |
