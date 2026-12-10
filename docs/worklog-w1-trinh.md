# Weekly Worklog — Tuần 1

- **Week:** 1
- **Student:** Phan Thị Thúy Trinh – `24110358`
- **Project:** p012 – Website Uptime Monitoring and Status Page (Serverless)
- **Repo:** `p012-aws-endpoint-monitor`
- **AWS Learner Lab Account:** `<12 chữ số Account ID>` (Region: `us-east-1`, `us-west-2`)
- **Vai trò chính:** Nghiên cứu dịch vụ, thiết kế luồng kiểm tra 2 Region, dựng nền tảng (Git, LabRole, SSM Parameter Store)

| Thành viên | Công việc thực hiện | Giờ | Dịch vụ / Tài nguyên AWS chuẩn | Minh chứng & Git (Evidence) |
| :--- | :--- | :---: | :--- | :--- |
| **Phan Thị Thúy Trinh** | Nghiên cứu Lambda, EventBridge, CloudWatch Custom Metrics, SNS và giới hạn LabRole trên AWS Learner Lab | 2.0 | IAM (LabRole), Lambda, EventBridge, CloudWatch, SNS | Ghi chú thiết kế kỹ thuật `tech-notes-w1.md` |
| **Phan Thị Thúy Trinh** | Thiết kế luồng kiểm tra đa vùng (us-east-1, us-west-2) và đồng thiết kế sơ đồ kiến trúc v1 (chuẩn AWS icons) | 2.5 | Kiến trúc tổng thể 6 dịch vụ | `architecture/architecture-diagram.drawio`; `evidence/w1/arch-v1.png` |
| **Phan Thị Thúy Trinh** | Khởi tạo Git repo `p012-aws-endpoint-monitor`, tạo `.gitignore`, kiểm tra ARN LabRole và tạo SSM `/p012/epmon/endpoints-config` gắn tag Project, Owner ở 2 Region | 3.0 | IAM (LabRole), SSM Parameter Store (us-east-1, us-west-2) | `evidence/w1/labrole-ssm-use1.png`; `evidence/w1/ssm-usw2.png`; commit `main` |
| **Phan Thị Thúy Trinh** | Họp đồng bộ quy chuẩn Tagging/Naming với Thu Thảo và hoàn thiện Worklog Tuần 1 | 1.5 | Toàn bộ nền tảng Tuần 1 | `Worklog_W1_Trinh` (Tổng: 9.0h) |
