# Minh chứng Chi phí (AWS Cost Explorer) & Dọn dẹp tài nguyên (Tuần 4)

## Lê Thị Thu Thảo (`24110328`)

Account: `922268089042` · Giai đoạn đo: `01/12/2026 – 21/12/2026` · Ngày dọn dẹp: `21/12/2026`

| File | Nội dung kiểm chứng |
| :--- | :--- |
| `thao-cost-01-by-service.png` | AWS Cost Explorer (`01/12 – 21/12/2026`, `Daily`, `Group by: Service`): tổng chi phí thực tế **`$0.56`** (TB `$0.03`/ngày), gồm **CloudWatch `$0.56`** và **S3, DynamoDB, Lambda, SNS, CloudFormation, KMS đều `$0.00`** |
| `thao-cost-02-by-region.png` | AWS Cost Explorer (`01/12 – 21/12/2026`, `Daily`, `Group by: Region`): thể hiện rõ chi phí phát sinh từ `15/12` (`$0.04`) và `16–20/12` (`$0.10`/ngày) thuộc CloudWatch `Global` (`$0.56`), còn `us-east-1` & `us-west-2` đều `$0.00`. *(Ghi chú: AWS Academy Learner Lab không cấp quyền kích hoạt User-Defined Cost Allocation Tags cho tài khoản sinh viên nên việc kiểm chứng Tag `Project`/`Owner` thực hiện trực tiếp qua `resourcegroupstaggingapi`)* |
| `thao-cleanup-01-cloudshell-zero-residue.png` | CloudShell (`us-east-1`, `UTC: 2026-12-21T16:22:57Z`): chạy `bash infra/cleanup.sh --yes` xóa sạch 2 stack, artifacts, SSM, Log groups; xóa tiếp bucket tạo tay Tuần 1 `p012-status-page-24110358-24110328`; chạy `resourcegroupstaggingapi get-resources` lọc `Project=P012-EndpointMonitor` tại cả `us-east-1` và `us-west-2` đều trả về **rỗng hoàn toàn** |

---

## Phan Thị Thúy Trinh (`24110358`)

Account: `787188742486` · Giai đoạn đo: `01/12/2026 – 22/12/2026` · Dọn dẹp lần cuối: 30/12/2026 10:15:11 UTC

| File | Nội dung kiểm chứng |
| :--- | :--- |
| `trinh-cost-01-by-service.png` | Cost Explorer, `Daily`, `Group by: Service`, `Charge type` loại trừ `Credit`: tổng **`$1.43`**, toàn bộ là CloudWatch, các dịch vụ khác đều `$0.00`. Đây là chi phí trước khi trừ credit của Learner Lab, nếu tính cả credit thì tổng gần bằng `$0.00` |
| `trinh-cost-02-by-region.png` | Cost Explorer, `Daily`, `Group by: Region`, loại trừ `Credit`: `Global` `$1.18` (khoảng `$0.10`/ngày từ 11/12), `us-west-2` `$0.13`, `us-east-1` `$0.13`, tổng `$1.43` (số từng dòng đã làm tròn) |
| `trinh-cost-03-by-usage-type.png` | Cost Explorer, `Daily`, `Group by: Usage type`, loại trừ `Credit`: `DashboardsUsageHour-Basic` `$1.18` (khoảng 83%), `AlarmMonitorUsage` 2 Region `$0.24`, `MetricMonitorUsage` 2 Region `$0.02`, các dòng khác `$0.00` |
| `trinh-cleanup-01-zero-residue.png` | CloudShell: chạy `bash infra/cleanup.sh --yes`, tìm theo tag `Project=P012-EndpointMonitor` ở `us-east-1` và `us-west-2` đều rỗng |

**Nhận xét:** Dashboard và Alarm tính phí theo thời gian tồn tại, khoảng `$0.12`/ngày, không phụ thuộc lịch chạy. Vì vậy `schedule.sh off` không dừng được phần này, phải xóa bằng `cleanup.sh`.
