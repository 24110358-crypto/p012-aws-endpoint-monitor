# Minh chứng Tuần 3

## Lê Thị Thu Thảo (`24110328`)

Account: `922268089042` · Region: `us-east-1` · Cập nhật: 15/12/2026

| File | Nội dung |
| :-- | :-- |
| `thao-00-code-namespace-synced.png` | Code Lambda `status-publisher` đã đồng bộ sang namespace `P012/EndpointMonitor` và metric `EndpointUp` + Deploy thành công |
| `thao-01-put-metrics-cloudshell.png` | CloudShell đẩy dữ liệu metric `EndpointUp` và `LatencyMs` theo namespace mới `P012/EndpointMonitor` cho 2 Region (`us-east-1`, `us-west-2`) |
| `thao-02-status-updater-synced.png` | Kết quả Test Lambda sau khi đồng bộ namespace `P012/EndpointMonitor` |
| `thao-03-status-page-synced.png` | Kiểm tra S3 Bucket (`status.json` cập nhật lúc `10:25:17 15/12/2026`) sau khi đồng bộ |
| `thao-04-cw-dashboard-multiregion.png` | CloudWatch Dashboard `P012-MultiRegion-Endpoint-Dashboard` so sánh `LatencyMs` (kèm ngưỡng `1000 ms`) và `EndpointUp` giữa `us-east-1` và `us-west-2` |
| `thao-05-security-encryption.png` | Rà soát bảo mật S3 Bucket `p012-status-page-24110358-24110328`: bật Default encryption (`SSE-S3`) và `Bucket Key` |
