# Minh chứng Tuần 4 — Kiểm thử chịu lỗi End-to-End & Tái lập IaC 2 Region

## Lê Thị Thu Thảo (`24110328`)

Account: `922268089042` · Region: `us-east-1`, `us-west-2` · Ngày chụp: `21/12/2026`

| File | Kịch bản | Nội dung kiểm chứng |
| :--- | :---: | :--- |
| `thao-w4-01-iac-rebuild-deploy.png` | Tái lập IaC | Chạy `infra/cleanup.sh --yes` → `infra/deploy.sh` (`SCHEDULE_MINUTES=1`) dựng mới hoàn toàn 2 stack `p012-epmon-primary` (`us-east-1`) & `p012-epmon-secondary` (`us-west-2`), SSM đủ Tag `Project`/`Owner`, checker 2 Region trả về `up: 1` (`us-east-1`: 85 ms, `us-west-2`: 234 ms) |
| `thao-w4-02-tc1-status-operational.png` | TC1 (Bình thường) | S3 Status Page (`p012-status-page-922268089042`) hiển thị banner xanh *"Tất cả hệ thống hoạt động bình thường"*, `us-east-1` (`Up`, 91 ms) & `us-west-2` (`Up`, 232 ms), chưa có sự cố |
| `thao-w4-03-tc2-major-outage-page.png` | TC2 (`MODE=down`) | Sau `simulate.sh down`, Status Page tự động chuyển banner **đỏ** *"Gián đoạn nghiêm trọng"*, cả 2 Region `us-east-1` và `us-west-2` đều báo `Down` |
| `thao-w4-04-tc2-cloudshell-alarm-ddb.png` | TC2 (CloudShell) | Output `test-scripts/status.sh` lúc `15:50:32Z` xác nhận `target-site MODE: down`, `curl HTTP 503`, `overall = major_outage`; Alarm lúc chu kỳ 1/2 vẫn `OK` (đúng thiết kế `2/2 chu kỳ` chống cảnh báo giả trước khi bắn `ALARM` ở phút tiếp theo) |
| `thao-w4-05-tc3-partial-outage-page.png` | TC3 (`down-us-west-2`) | Status Page chuyển banner **cam** *"Gián đoạn một phần"* (`us-east-1`: `Up` 301 ms, `us-west-2`: `Down` 212 ms); bảng *Sự cố gần đây* ghi nhận đủ 2 dòng `DOWN` trạng thái đỏ **"Đang xảy ra" (`OPEN`)** bắt đầu lúc `22:51:23` (`us-east-1`) và `22:51:41` (`us-west-2`) |
| `thao-w4-06-tc4-degraded-slow.png` | TC4 (`slow 1500`) | Status Page chuyển banner **cam** *"Hiệu năng giảm (độ trễ cao)"* với `us-west-2` trạng thái **Chậm** (`1981 ms` > ngưỡng `1000 ms`), đồng thời hiển thị chuyển tiếp thời gian thực (`us-east-1` đã chuyển xanh *"Đã khắc phục"* 2 phút) |
| `thao-w4-07-tc5-recovered-page.png` | TC5 (`MODE=ok`) | Status Page khôi phục về banner **xanh** *"Tất cả hệ thống hoạt động bình thường"* (`us-east-1`: 81 ms, `us-west-2`: 250 ms); cả 2 dòng sự cố đều chuyển xanh **"Đã khắc phục"** (2 phút & 3 phút) |
| `thao-w4-08-dynamodb-closed-lifecycle.png` | Vòng đời DynamoDB | Bảng DynamoDB `p012-epmon-incident-history` trên AWS Console xác nhận đủ 2 bản ghi `CLOSED` khớp từng giây với Status Page: `us-east-1` (`startedAt: 15:51:23Z`, `durationSec: 120`) và `us-west-2` (`startedAt: 15:51:41Z`, `durationSec: 180`) |
| `thao-w4-09-sns-email-ok.png` | Email SNS | Email thông báo từ `p012 Endpoint Monitor` (`no-reply@sns.amazonaws.com`) xác nhận `p012-alarm-endpoint-down-use1` chuyển `ALARM -> OK` lúc `15:53:23 UTC` (khớp chính xác `15:51:23 + 120s`), Account `922268089042`, namespace `P012/EndpointMonitor` |

### Đối chiếu mốc thời gian thực tế (`21/12/2026`)

| Sự cố (Region) | `startedAt` (UTC / GMT+7) | `endedAt` (UTC / GMT+7) | `durationSec` | Hiển thị trên Status Page |
| :--- | :---: | :---: | :---: | :---: |
| `target-site` · `DOWN` · `us-east-1` | `15:51:23Z` (`22:51:23`) | `15:53:23Z` (`22:53:23`) | `120 giây` | Đã khắc phục · `2 phút` |
| `target-site` · `DOWN` · `us-west-2` | `15:51:41Z` (`22:51:41`) | `15:54:41Z` (`22:54:41`) | `180 giây` | Đã khắc phục · `3 phút` |

---

## Phan Thị Thúy Trinh (`24110358`)

*(Sẽ bổ sung sau khi Trinh cập nhật ảnh kiểm thử Account `787188742486`)*
