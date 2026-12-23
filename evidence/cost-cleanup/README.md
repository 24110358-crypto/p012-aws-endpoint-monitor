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

*(Sẽ bổ sung sau khi Trinh trích xuất Cost Explorer & dọn dẹp Account `787188742486`)*
