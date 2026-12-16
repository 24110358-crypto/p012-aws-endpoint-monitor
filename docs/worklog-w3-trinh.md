# Weekly Worklog — Tuần 3

- **Week:** 3 (15/12/2026 – 25/12/2026)
- **Student:** Phan Thị Thúy Trinh – `24110358`
- **Project:** p012 – Website Uptime Monitoring and Status Page (Serverless)
- **Repo:** `p012-aws-endpoint-monitor` · nhánh `feat/trinh-w3-alerting`
- **AWS Learner Lab Account:** `787188742486` (Region: `us-east-1`, `us-west-2`)
- **Vai trò chính:** SNS cảnh báo, CloudWatch Alarms 2 Region, Lambda `incident-recorder`, CloudFormation 2 stack, script deploy/cleanup

> Hướng dẫn điền: thay `<SHA>` bằng 7 ký tự đầu của commit thật, sửa ngày/giờ đúng thực tế, ghi lỗi thật đã gặp vào cột cuối. Xóa dòng hướng dẫn này trước khi nộp.

| Ngày | Công việc đã thực hiện | Giờ | Dịch vụ / Tài nguyên AWS | Minh chứng (link / tệp) | Vấn đề gặp phải & Cách giải quyết |
| :---: | :--- | :---: | :--- | :--- | :--- |
| 16/12/2026 | Tạo SNS `p012-epmon-alerts-topic` (đăng ký email 2 thành viên) và CloudWatch Alarms `p012-alarm-endpoint-down-use1`, `p012-alarm-endpoint-down-usw2`, `p012-alarm-high-latency-use1` (thêm `high-latency-usw2`, `checker-errors-use1/-usw2`); Lambda `p012-epmon-incident-recorder` ghi sự cố từ SNS vào DynamoDB | 2.5 | CloudWatch Alarms, SNS (us-east-1, us-west-2), Lambda, DynamoDB | [trinh-w3-05-cw-alarms-2regions.png](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/blob/main/evidence/w3/trinh-w3-05-cw-alarms-2regions.png) · [trinh-w3-04-sns-email-alert.png](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/blob/main/evidence/w3/trinh-w3-04-sns-email-alert.png) · [commit <SHA>](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/commit/<SHA>) | File test cũ không khớp code recorder mới (thiếu `AlarmArn`) → lấy lại bản test mới, chạy lại unit test OK |
| 17/12/2026 | Siết bảo mật Backend & tuân thủ Lab: đặt `ReservedConcurrentExecutions = 5` (≤ 10) cho các Lambda, URL website lấy từ SSM `/p012/epmon/endpoints-config` (không hard-code), mọi Lambda dùng `LabRole` | 2.0 | Lambda, SSM Parameter Store, IAM (LabRole) | `trinh-w3-01-account-concurrency.png` · [commit <SHA>](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/commit/<SHA>) (`src/checker`, `infra/deploy.sh`) | Account cho 1000 concurrent nên đặt reserved concurrency 5 cho mỗi hàm để đúng yêu cầu ≤ 10 |
| 18/12/2026 | Viết CloudFormation `infra/template.yaml` dựng 2 stack `p012-epmon-primary` (us-east-1) và `p012-epmon-secondary` (us-west-2), dùng ARN `LabRole` có sẵn; script dọn dẹp `infra/cleanup.sh` | 3.0 | CloudFormation (2 stack) | [trinh-w3-03-cfn-probe-2regions.png](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/blob/main/evidence/w3/trinh-w3-03-cfn-probe-2regions.png) · `trinh-w3-02-deploy-output.png` · [commit <SHA>](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/commit/<SHA>) | CloudShell còn repo cũ, `git checkout` báo không có nhánh → chạy `git fetch origin` rồi checkout lại; template trên GitHub là bản trung gian (sai tên tham số) → upload lại `template.yaml` đúng |
| 19/12/2026 | Kiểm thử tích hợp End-to-End cùng Thu Thảo (`alarm-test.sh`: Alarm → email → DynamoDB OPEN/CLOSED), đọc hiểu phần Dashboard/S3 của Thu Thảo, mở PR và hoàn thiện Worklog Tuần 3 | 1.5 | Toàn bộ hệ thống tích hợp | `trinh-w3-07-alarm-test-cloudshell.png` · [PR #<số>](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/pull/<số>) | Chạy `alarm-test.sh` báo `No such file` vì CloudShell mở ở thư mục `~` → `cd p012-aws-endpoint-monitor` rồi chạy lại; sự cố chuyển OPEN → CLOSED sau 32 giây |
| **Tổng cộng** | | **9.0** | *(Yêu cầu ≥ 8.0 giờ)* | | |
