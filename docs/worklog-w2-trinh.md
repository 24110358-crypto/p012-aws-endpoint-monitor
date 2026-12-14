# Worklog Tuần 2 - Phan Thị Thúy Trinh (24110358)

- Tuần 2: 13/12/2026 - 19/12/2026
- Đề tài: p012 - Website Uptime Monitoring and Status Page
- Nhánh: `feat/trinh-probing-alerting`
- Account Learner Lab: `787188742486` (us-east-1, us-west-2)
- Phần việc: target-site, Lambda checker 2 Region, EventBridge, CloudWatch metrics

| Ngày | Công việc | Giờ | Dịch vụ AWS | Minh chứng | Vấn đề & cách xử lý |
| :---: | :--- | :---: | :--- | :--- | :--- |
| 14/12/2026 | Sửa code checker: đổi namespace sang `P012/EndpointMonitor`, metric `EndpointUp` + `LatencyMs` cho đúng bảng đặt tên | 3.0 | Lambda, SSM, CloudWatch | [6b0fa2f](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/commit/6b0fa2f) | Code tuần 1 đang dùng `UptimeMonitor`/`Up`, lệch với tài liệu nên sửa lại |
| 14/12/2026 | Kiểm tra lại target-site (Function URL trả OK), sửa tag. Cập nhật SSM ở 2 Region. Tạo `p012-epmon-checker-use1` và `-usw2` (LabRole, timeout 30s), test cả 2 đều `up = 2` | 2.5 | Lambda, SSM, LabRole | trinh-01, trinh-02, trinh-03 | SSM ở us-west-2 còn bản cũ (thiếu example.com) nên sửa lại. Test usw2 lần đầu ra region `us-east-2` do gõ nhầm biến `CHECKER_REGION`, sửa lại rồi test lại |
| 14/12/2026 | Tạo rule `p012-epmon-schedule-use1` / `-usw2` chạy 5 phút/lần, tắt rule cũ của tuần 1. Đợi khoảng 20 phút rồi xem CloudWatch metrics ở 2 Region. Cuối buổi disable rule | 2.0 | EventBridge, CloudWatch | trinh-04, trinh-05, trinh-06 · [21f123b](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/commit/21f123b) | Tạo rule bị lỗi `iam:CreateRole` (Learner Lab không cho tạo role) -> bỏ tick "Use execution role". Đổi Region trong CloudWatch bị "No data" vì còn giữ metric Region cũ -> Clear graph chọn lại |
| 14/12/2026 | Viết worklog, mở PR vào `main`, review code của Thảo | 1.5 | GitHub | [PR #SO](https://github.com/24110358-crypto/p012-aws-endpoint-monitor/pull/SO) | |
| **Tổng** | | **9.0** | | | |

Ghi chú: checker ở us-west-2 chạy lâu hơn us-east-1 (khoảng 1066 ms so với 928 ms) do target-site nằm ở us-east-1.
