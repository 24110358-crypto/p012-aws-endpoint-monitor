# Quy chuẩn Tagging / Naming (đề xuất để họp với Thu Thảo)

> Đây là **bản đề xuất**. Sau buổi họp, sửa lại cho đúng những gì hai bạn đã thống nhất.

## Tag bắt buộc

| Key | Value | Ghi chú |
| :-- | :-- | :-- |
| `Project` | `p012-aws-endpoint-monitor` | Giống nhau cho cả nhóm |
| `Owner` | `<tên viết liền không dấu>` | Mỗi người ghi tên mình, ví dụ `phanthithuytrinh` |

## Quy tắc đặt tên

| Loại | Tên |
| :-- | :-- |
| SSM Parameter | `/p012/epmon/endpoints-config` |
| Lambda | `p012-epmon-checker` (mỗi Region một hàm cùng tên) |
| DynamoDB | `p012-epmon-incident-history` |
| SNS topic | `p012-epmon-alerts` |
| Alarm | `p012-epmon-down-<endpoint>-<region>` |
| S3 bucket | `p012-status-page-<hậu tố>` (chữ thường, số, dấu gạch ngang; **không** chứa `<` `>`) |

## Kiểm tra tag bằng CloudShell

```bash
aws resourcegroupstaggingapi get-resources --region us-east-1 --no-cli-pager
aws resourcegroupstaggingapi get-resources --region us-west-2 --no-cli-pager
```
