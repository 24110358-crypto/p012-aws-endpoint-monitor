# Nhật ký sử dụng AI 

| Ngày | Sinh viên | Phần công việc | Công cụ AI | AI hỗ trợ gì | Em kiểm tra và chỉnh sửa thế nào |
| --- | --- | --- | --- | --- | --- |
| 10/12/2026 | Phan Thị Thúy Trinh | Kế hoạch làm bài, hướng dẫn Git/GitHub | Claude (Anthropic) | Hướng dẫn tạo repo, commit, push, xử lý lỗi xác thực và xung đột khi push | Tự chạy từng lệnh trên máy, đối chiếu kết quả trên trang GitHub |
| 10/12/2026 | Phan Thị Thúy Trinh | Code Lambda, CloudFormation, script deploy/cleanup | Claude (Anthropic) | Gợi ý code mẫu cho checker, website thử nghiệm, Lambda ghi sự cố, cập nhật trạng thái, template CloudFormation và script | Chạy thử trên Learner Lab, kiểm tra Lambda ở 2 Region trả về `"up": true`; sửa lại thông báo trong script cho gọn. Code sẽ tiếp tục chỉnh theo kế hoạch ở Tuần 2–3 |
| 11/12/2026 | Phan Thị Thúy Trinh | Sơ đồ kiến trúc | Claude (Anthropic) | Gợi ý bố cục sơ đồ draw.io theo luồng 9 bước | Tự mở bằng draw.io, chỉnh lại cho gọn, đối chiếu với hệ thống thật rồi xuất PNG |
| 11/12/2026 | Phan Thị Thúy Trinh | Tài liệu Tuần 1 (README, tech-notes, flow-notes, tagging, service-justification) | Claude (Anthropic) | Góp ý cách viết, đối chiếu tên tài nguyên với file kế hoạch | Tự kiểm tra lại với kế hoạch phân công, chỉ ghi "đã làm" cho phần đã chạy thật, điền kết quả kiểm tra LabRole từ CloudShell |
| 14/12/2026 | Phan Thị Thúy Trinh | Checker 2 Region, EventBridge | Claude (Anthropic) | Chỉ cách tạo Lambda, rule trên Console mới, giải thích lỗi không tạo được role | Tự tạo trên Learner Lab, bỏ tick execution role, test lại ra "up": 2 ở cả 2 Region |
| 14/12/2026 | Phan Thị Thúy Trinh | CloudWatch metrics, ảnh minh chứng | Claude (Anthropic) | Chỉ chỗ xem metric, vì sao biểu đồ No data khi đổi Region | Tự chọn lại metric us-west-2, chụp 6 ảnh, so namespace với code |
| 14/12/2026 | Phan Thị Thúy Trinh | Rà soát code, template, worklog | Claude (Anthropic) | Góp ý gọn comment, đối chiếu tên tài nguyên với file tagging | Tự đọc lại, sửa CHECKER_REGION gõ nhầm, mở PR #3 cho Thảo review |
