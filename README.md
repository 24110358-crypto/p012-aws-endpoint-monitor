# p012 – AWS Endpoint Monitor (Website Uptime Monitoring and Status Page)

> **Môn học:** Cloud Computing (Đợt 2 – HK1 2026–2027) · **Lĩnh vực:** Serverless  
> **Giảng viên hướng dẫn:** Huỳnh Xuân Phụng  
> **Thành viên:**
> - Phan Thị Thúy Trinh – `<MSSV>`
> - Lê Thị Thu Thảo – `<MSSV>`

## Mô tả

Hệ thống Serverless kiểm tra định kỳ endpoint của nhóm từ **hai Region** (`us-east-1`, `us-west-2`), đo độ trễ và mã HTTP, cảnh báo qua email khi có sự cố, lưu lịch sử sự cố và công bố **Status Page** tĩnh trên S3.

| Dịch vụ | Vai trò |
| :-- | :-- |
| Lambda | `checker` (2 Region), ghi sự cố, cập nhật trang trạng thái |
| EventBridge | Lịch chạy mỗi 5 phút |
| CloudWatch | Custom Metrics `Up`, `LatencyMs`; Alarm; Dashboard |
| SNS | Gửi email cảnh báo |
| DynamoDB | `p012-epmon-incident-history` – lịch sử sự cố |
| S3 | Status Page tĩnh (`status.json` + `index.html`) |
| SSM Parameter Store | `/p012/epmon/endpoints-config` – danh sách endpoint cần giám sát (mỗi Region một bản) |

## Quy định Learner Lab đang tuân thủ

- Chỉ dùng `us-east-1` và `us-west-2`.
- Dùng sẵn `LabRole`, **không** tạo IAM User/Role/Group.
- Gắn tag `Project`, `Owner` cho mọi tài nguyên hỗ trợ tag (xem `docs/tagging-naming.md`).
- Không đưa credentials, `.pem/.ppk`, mật khẩu lên Git.

## Cấu trúc thư mục

```text
p012-aws-endpoint-monitor/
├── README.md
├── .gitignore                  # chặn credentials, .pem/.ppk, .env
├── architecture/               # architecture-diagram.drawio + architecture-diagram.png
├── config/                     # endpoints-config.example.json
├── scripts/                    # w1-setup-labrole-ssm.sh (LabRole + SSM 2 Region)
├── src/
│   ├── checker/                # Lambda checker (đọc cấu hình từ SSM, đẩy Up/LatencyMs)
│   ├── target-site/            # "Website của nhóm" (Lambda Function URL, MODE giả lập sự cố)
│   ├── incident-recorder/      # SNS -> DynamoDB (mở/đóng sự cố)
│   └── status-updater/         # CloudWatch 2 Region + DynamoDB -> status.json trên S3
├── frontend/                   # Status Page (index.html)
├── infra/                      # template.yaml (CloudFormation), deploy.sh, cleanup.sh
├── test-scripts/               # simulate.sh, status.sh, README.md (TC1–TC6)
├── tests/                      # unit test cục bộ (moto, không cần AWS)
├── docs/
│   ├── tech-notes-w1.md        # nghiên cứu dịch vụ và giới hạn Learner Lab
│   ├── flow-notes.md           # luồng 9 bước, Alarm, SNS, kiểm tra LabRole
│   ├── service-justification.md# lý do chọn 7 dịch vụ
│   ├── tagging-naming.md       # quy chuẩn Tag/Naming
│   ├── ai-usage-log.md         # nhật ký dùng AI (Phụ lục B)
│   ├── worklog-w1-trinh.md     # Worklog tuần 1
│   └── report/                 # báo cáo cuối kỳ
└── evidence/
    ├── w1/ ... w4/             # ảnh minh chứng từng tuần (Account ID, Region, giờ)
    └── cost-cleanup/           # Cost Explorer + dọn dẹp
```

## Triển khai nhanh (AWS CloudShell)

```bash
git clone https://github.com/<ten-ban>/p012-aws-endpoint-monitor.git && cd p012-aws-endpoint-monitor
export OWNER_TAG=<ten-khong-dau> ALERT_EMAIL=<email-1> ALERT_EMAIL_2=<email-2> SCHEDULE_MINUTES=5
bash infra/deploy.sh          # tạo 2 stack: p012-epmon-primary (us-east-1), p012-epmon-secondary (us-west-2)
bash test-scripts/status.sh   # xem trạng thái
bash infra/cleanup.sh         # dọn dẹp toàn bộ
```

Unit test cục bộ: `pip install boto3 "moto[dynamodb,s3,ssm,cloudwatch]" && python -m unittest discover -s tests -v`
