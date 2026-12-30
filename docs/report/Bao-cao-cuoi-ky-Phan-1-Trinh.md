# BÁO CÁO CUỐI KỲ ĐỒ ÁN ĐIỆN TOÁN ĐÁM MÂY (PHẦN 1 — CHƯƠNG 1, 2, 3, 5)

- **Đề tài:** `p012` – Hệ thống Giám sát Website Đa vùng và Trang Trạng thái Tự động (*Website Uptime Monitoring and Status Page — Group: Serverless*)
- **Môn học:** Điện toán Đám mây (`CLCO332779_05UTExMC`) — Đợt 2, HK1 2026–2027
- **Trường:** Trường Đại học Công nghệ Kỹ thuật TP. Hồ Chí Minh
- **Giảng viên hướng dẫn:** TS. Huỳnh Xuân Phụng
- **Nhóm thực hiện:**
  - **SV1:** Phan Thị Thúy Trinh — MSSV `24110358` *(Phụ trách Chương 1, 2, 3, 5)*
  - **SV2:** Lê Thị Thu Thảo — MSSV `24110328` *(Phụ trách Chương 4, 6, 7, 8, 9 & Phụ lục)*
- **Kho mã nguồn (GitHub):** https://github.com/24110358-crypto/p012-aws-endpoint-monitor

> **Ghi chú:** File này là bản Markdown của Chương 1, 2, 3 và 5 trong báo cáo chung [`Bao_Cao_Cuoi_Ky_P012.docx`](Bao_Cao_Cuoi_Ky_P012.docx). Các chương còn lại xem ở [Phần 2](Bao-cao-cuoi-ky-Phan-2-Thao.md). Số trong ngoặc vuông như [1] là số thứ tự tài liệu tham khảo ở Chương 9. Phần có AI hỗ trợ được khai báo trong [`docs/ai-usage-log.md`](../ai-usage-log.md).

---

## CHƯƠNG 1. GIỚI THIỆU ĐỀ TÀI

### 1.1. Bối cảnh và vấn đề

Khi một website ngừng hoạt động, người quản trị thường biết muộn, có khi do người dùng báo lại. Lúc đó cần trả lời nhanh ba câu hỏi: website còn hoạt động không và phản hồi nhanh hay chậm; lỗi nằm ở chính website hay chỉ ở đường mạng từ một khu vực; sự cố bắt đầu lúc nào, kéo dài bao lâu.

Nếu chỉ kiểm tra từ một nơi thì khó trả lời câu thứ hai, vì lỗi mạng tại nơi kiểm tra trông giống như website bị sập. Vì vậy nhóm kiểm tra website từ hai Region của AWS là `us-east-1` và `us-west-2` rồi so sánh kết quả.

### 1.2. Mục tiêu

**Bảng 1.1:** Mục tiêu của đồ án

| STT | Mục tiêu | Cách kiểm chứng |
| :--- | :--- | :--- |
| 1 | Kiểm tra website định kỳ từ 2 Region, đo mã HTTP và độ trễ | Metric `EndpointUp`, `LatencyMs` trên CloudWatch |
| 2 | Tự gửi email khi website lỗi và khi hết lỗi | Email từ SNS, mục 5.3 |
| 3 | Lưu lịch sử sự cố, tự tính thời lượng | Bảng DynamoDB, mục 5.4 |
| 4 | Hiển thị trạng thái công khai, phân biệt lỗi một phần và sập hẳn | Status Page trên S3, mục 5.3 |
| 5 | Dựng và xóa toàn bộ hệ thống bằng code | `deploy.sh`, `cleanup.sh`, mục 5.2 |
| 6 | Tuân thủ giới hạn và ngân sách của Learner Lab | Chương 4 và Chương 6 |

### 1.3. Phạm vi

Đồ án làm các phần sau: kiểm tra HTTP/HTTPS bằng phương thức GET, cảnh báo qua email, lưu lịch sử sự cố, trang trạng thái tĩnh, Dashboard và triển khai bằng CloudFormation ở 2 Region. Đồ án không kiểm tra nội dung trang hay luồng đăng nhập, không gửi SMS hoặc tin nhắn chat, không tự sửa website khi lỗi, và Status Page không có đăng nhập, phân quyền.

Để kiểm thử mà không ảnh hưởng tới website của người khác, nhóm tự tạo website mục tiêu `p012-epmon-target-site`. Website này đổi được trạng thái (bình thường, sập, chậm) qua biến môi trường `MODE`.

### 1.4. Giới hạn của môi trường Learner Lab

**Bảng 1.2:** Giới hạn của Learner Lab và cách nhóm xử lý

| Giới hạn | Ảnh hưởng tới thiết kế |
| :--- | :--- |
| Chỉ dùng `us-east-1` và `us-west-2` | Chọn đúng 2 Region này để kiểm tra chéo |
| Không tạo được IAM Role mới | Mọi Lambda dùng chung `LabRole` có sẵn |
| Giới hạn số Lambda chạy cùng lúc | Đặt `ReservedConcurrentExecutions = 5` cho mỗi hàm |
| Ngân sách có hạn, phiên lab có thời hạn | Dùng Serverless, có script tắt lịch và dọn dẹp |

---

## CHƯƠNG 2. CƠ SỞ LÝ THUYẾT VÀ LỰA CHỌN DỊCH VỤ

### 2.1. Một số khái niệm

- Uptime: website được tính là hoạt động (`EndpointUp = 1`) khi trả về mã HTTP nhỏ hơn 400 trong thời gian chờ. Các trường hợp còn lại là `EndpointUp = 0`, gồm mã 4xx, 5xx, hết thời gian chờ hoặc không kết nối được.
- Độ trễ (latency): thời gian từ lúc gửi yêu cầu đến khi nhận phản hồi, tính bằng mili giây. Nếu không kết nối được thì không có giá trị này.
- Serverless: nhà cung cấp quản lý máy chủ, người dùng chỉ viết code và trả tiền theo lượt sử dụng.
- Kiến trúc hướng sự kiện: các thành phần không gọi nhau trực tiếp mà phản ứng theo sự kiện. Trong đồ án, sự kiện là lịch chạy của EventBridge và thông báo đổi trạng thái của CloudWatch Alarm.
- Infrastructure as Code (IaC): mô tả hạ tầng bằng file, nhờ đó dựng lại được giống nhau nhiều lần.

### 2.2. Dịch vụ sử dụng và lý do chọn

**Bảng 2.1:** Các dịch vụ AWS sử dụng

| Dịch vụ | Vai trò trong hệ thống | Lý do chọn |
| :--- | :--- | :--- |
| AWS Lambda [1] | Checker, website mục tiêu, ghi sự cố, cập nhật Status Page | Không phải quản lý máy chủ, chỉ chạy khi có sự kiện |
| Amazon EventBridge [2] | Gọi checker và `status-publisher` theo lịch | Có sẵn lịch `rate(...)`, không cần dựng máy chạy cron |
| Amazon CloudWatch [3] | Lưu metric, Alarm, Dashboard, log | Alarm đặt được điều kiện lỗi 2 chu kỳ liên tiếp và nối thẳng với SNS |
| Amazon SNS [4] | Gửi email và gọi Lambda ghi sự cố | Một thông báo gửi được tới nhiều nơi nhận cùng lúc |
| Amazon DynamoDB [5] | Lưu lịch sử sự cố | Chế độ On-Demand hợp với lượng ghi rất ít |
| Amazon S3 [6] | Chứa Status Page | Trang chỉ có HTML, JavaScript và JSON nên không cần máy chủ web |
| SSM Parameter Store [7] | Lưu danh sách website cần kiểm tra | Đổi website không phải sửa code |
| AWS CloudFormation [8] | Dựng và xóa hệ thống ở 2 Region | Một template dùng chung cho cả 2 Region |

### 2.3. So sánh với các phương án khác

**Bảng 2.2:** Các phương án đã cân nhắc

| Phương án | Ưu điểm | Lý do không chọn |
| :--- | :--- | :--- |
| EC2 chạy cron | Quen thuộc, dễ gỡ lỗi | Tốn phí cả khi rảnh, phải tự vá lỗi và tắt máy sau mỗi buổi. Máy hỏng thì việc giám sát dừng theo |
| Chỉ kiểm tra từ 1 Region | Đơn giản, ít tài nguyên | Không phân biệt được website sập với lỗi mạng ở một khu vực |
| Checker ghi thẳng sự cố vào DynamoDB | Ít thành phần hơn | Một lần mạng chập chờn cũng tạo ra sự cố giả, và checker ở `us-west-2` phải ghi chéo Region |
| Chỉ đọc log, không dùng metric | Không tốn phí metric | Khó đặt cảnh báo và vẽ biểu đồ |

Ban đầu nhóm định để checker tự ghi sự cố. Khi thiết kế chi tiết, nhóm chuyển việc này cho Lambda `incident-recorder` nhận thông báo từ SNS, nhờ vậy sự cố chỉ được mở sau khi Alarm đã xác nhận lỗi.

---

## CHƯƠNG 3. KIẾN TRÚC VÀ HIỆN THỰC HỆ THỐNG

### 3.1. Kiến trúc tổng thể

![Kiến trúc hệ thống](../../architecture/architecture-diagram.png)

*Hình 3.1: Kiến trúc hệ thống*

Region chính là `us-east-1`, còn `us-west-2` chỉ chạy checker, Alarm và SNS. Khối `status-updater` trong sơ đồ là tên cũ của Lambda `p012-epmon-status-publisher`. Luồng hoạt động gồm 9 bước:

1. EventBridge ở mỗi Region gọi Lambda checker theo lịch, mặc định 5 phút một lần.
2. Checker đọc danh sách website từ SSM Parameter Store cùng Region.
3. Checker gửi HTTP GET tới website, đo mã HTTP và độ trễ.
4. Checker gửi 2 metric `EndpointUp` và `LatencyMs` lên CloudWatch cùng Region.
5. CloudWatch Alarm đổi trạng thái và gửi thông báo tới SNS, cả khi lỗi (`ALARM`) lẫn khi hết lỗi (`OK`).
6. SNS gửi email cho 2 thành viên, đồng thời gọi Lambda `incident-recorder` ở `us-east-1` để ghi DynamoDB. SNS ở `us-west-2` gọi chéo Region.
7. EventBridge ở `us-east-1` gọi Lambda `status-publisher` theo lịch.
8. `status-publisher` đọc metric của 2 Region và bảng DynamoDB, rồi ghi `status.json` lên S3.
9. Người xem mở Status Page, trang tự tải `status.json` để hiển thị.

### 3.2. Phân bố tài nguyên

**Bảng 3.1:** Tài nguyên ở mỗi Region

| Thành phần | `us-east-1` (primary) | `us-west-2` (secondary) |
| :--- | :--- | :--- |
| Stack | `p012-epmon-primary` | `p012-epmon-secondary` |
| Checker | `p012-epmon-checker-use1` | `p012-epmon-checker-usw2` |
| Lịch chạy checker | `p012-epmon-schedule-use1` | `p012-epmon-schedule-usw2` |
| Alarm | 3 Alarm đuôi `-use1` | 3 Alarm đuôi `-usw2` |
| SNS topic | `p012-epmon-alerts-topic` | `p012-epmon-alerts-topic` |
| SSM Parameter | `/p012/epmon/endpoints-config` | `/p012/epmon/endpoints-config` |
| Website mục tiêu | `p012-epmon-target-site` | Không có |
| Ghi sự cố | `p012-epmon-incident-recorder`, bảng `p012-epmon-incident-history` | Không có |
| Status Page | `p012-epmon-status-publisher`, `p012-epmon-publisher-schedule`, bucket `p012-status-page-<AccountId>` | Không có |
| Dashboard | `P012-MultiRegion-Endpoint-Dashboard` | Không có |

### 3.3. Lambda checker

Hai checker dùng chung mã nguồn `src/checker/lambda_function.py`, viết bằng Python 3.12, chỉ dùng thư viện có sẵn (`urllib`, `boto3`). Phần kiểm tra một website như sau:

```python
def check_endpoint(url, timeout):
    start = time.perf_counter()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "p012-checker/1.1",
                                                   "X-Checker-Region": CHECKER_REGION})
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            code = resp.status
    except urllib.error.HTTPError as e:
        code = e.code  # 4xx/5xx van tinh latency
    except Exception as e:
        return False, None, None, f"{type(e).__name__}: {e}"
    latency_ms = (time.perf_counter() - start) * 1000
    return code < 400, code, latency_ms, None
```

Website trả mã 5xx thì vẫn đo được độ trễ. Nếu không kết nối được, checker không gửi `LatencyMs` để biểu đồ độ trễ không bị sai. Thời gian chờ lấy từ cấu hình, mặc định 5 giây và tối đa 10 giây, luôn nhỏ hơn timeout 30 giây của Lambda.

Khi chính checker gặp lỗi, ví dụ không đọc được SSM hoặc không gửi được metric, hàm sẽ kết thúc với lỗi để Alarm `checker-errors` phát hiện. Header `X-Checker-Region` cho website mục tiêu biết yêu cầu đến từ Region nào, nhờ đó nhóm giả lập được trường hợp chỉ một Region thấy lỗi.

![Lambda p012-epmon-checker-usw2 trên AWS Console (Tuần 2)](../../evidence/w2/trinh-03-lambda-checker-usw2.png)

*Hình 3.2: Lambda `p012-epmon-checker-usw2` trên AWS Console (Tuần 2)*

### 3.4. Metric và Alarm

Metric nằm trong namespace `P012/EndpointMonitor`, có 2 dimension là `Endpoint` và `CheckerRegion`. Mỗi tổ hợp dimension bị tính phí như một metric riêng, nên nhóm không thêm dimension nào khác.

**Bảng 3.2:** Các Alarm ở mỗi Region

| Alarm | Điều kiện kêu | Ý nghĩa |
| :--- | :--- | :--- |
| `p012-alarm-endpoint-down-*` | `EndpointUp` trung bình `< 1` trong 2/2 chu kỳ | Website không phản hồi đúng |
| `p012-alarm-high-latency-*` | `LatencyMs` trung bình `> 1000` trong 2/2 chu kỳ | Website chậm |
| `p012-alarm-checker-errors-*` | Tổng `Errors` của Lambda `>= 1` trong 1 chu kỳ 5 phút | Checker bị hỏng |

Nhóm yêu cầu lỗi 2 chu kỳ liên tiếp vì một lần kiểm tra thất bại có thể chỉ do mạng chập chờn. Đổi lại, hệ thống báo chậm hơn một chu kỳ. Chu kỳ của hai Alarm đầu là 60 giây khi lịch chạy mỗi phút và 300 giây khi lịch chạy mỗi 5 phút.

Hai Alarm đầu đặt `TreatMissingData = notBreaching`, tức là không có dữ liệu thì không kêu. Nếu checker hỏng thì không có metric nào được gửi, hai Alarm này sẽ im lặng dù không còn ai giám sát. Đó là lý do cần Alarm thứ ba. Kịch bản TC6 ở Chương 5 kiểm tra trường hợp này.

![CloudWatch Alarm ở 2 Region (Tuần 3)](../../evidence/w3/trinh-w3-05-cw-alarms-2regions.png)

*Hình 3.3: CloudWatch Alarm ở 2 Region (Tuần 3)*

### 3.5. Ghi lịch sử sự cố

Bảng `p012-epmon-incident-history` có khóa chính là `endpoint`, khóa sắp xếp là `startedAt`. Khi Alarm chuyển sang `ALARM`, Lambda `incident-recorder` tạo bản ghi `status = OPEN`, lưu tên Alarm, Region, loại sự cố và lý do. Khi Alarm về `OK`, hàm tìm bản ghi `OPEN` của đúng Alarm đó, chuyển thành `CLOSED`, ghi `endedAt` và tính `durationSec`. Loại sự cố suy ra từ tên Alarm, gồm `DOWN`, `SLOW` và `CHECKER_ERROR`.

SNS có thể gửi lặp một thông báo. Để không tạo thêm bản ghi, lệnh ghi có kèm điều kiện `attribute_not_exists(startedAt)`, nhờ đó thông báo lặp sẽ bị bỏ qua.

### 3.6. Status Page và cách xác định trạng thái

`status-publisher` lấy giá trị mới nhất của từng Region trong 15 phút gần đây rồi kết luận theo bảng sau.

**Bảng 3.3:** Cách suy ra trạng thái của Status Page

| Kết quả từ 2 Region | Trạng thái | Hiển thị |
| :--- | :--- | :--- |
| Cả 2 hoạt động, độ trễ trong ngưỡng | `operational` | Xanh, "Tất cả hệ thống hoạt động bình thường" |
| Cả 2 hoạt động, có Region vượt 1000 ms | `degraded` | Cam, "Hiệu năng giảm (độ trễ cao)" |
| Một Region lỗi hoặc mất dữ liệu | `partial_outage` | Cam, "Gián đoạn một phần" |
| Cả 2 Region lỗi | `major_outage` | Đỏ, "Gián đoạn nghiêm trọng" |
| Không Region nào có dữ liệu | `unknown` | "Chưa có dữ liệu" |

### 3.7. Triển khai bằng CloudFormation

Nhóm dùng một file `infra/template.yaml` cho cả 2 Region. Tham số `StackRole` quyết định tài nguyên nào được tạo: `primary` tạo toàn bộ, `secondary` chỉ tạo checker, lịch, SNS và Alarm. Script `infra/deploy.sh` chạy theo thứ tự:

1. Dựng stack primary ở `us-east-1`, lấy URL của website mục tiêu.
2. Ghi URL đó vào SSM Parameter ở cả 2 Region.
3. Dựng stack secondary ở `us-west-2`.
4. Tải giao diện Status Page lên S3.
5. Gọi thử checker ở 2 Region và đặt thời hạn lưu log 7 ngày.

Stack primary phải dựng trước, vì SNS ở `us-west-2` cần Lambda `incident-recorder` đã có sẵn ở `us-east-1`.

---

## CHƯƠNG 5. KIỂM THỬ VÀ ĐÁNH GIÁ KẾT QUẢ

### 5.1. Phương pháp kiểm thử

Nhóm kiểm thử ở hai mức. Mức thứ nhất là unit test (`tests/test_lambdas.py`), gồm 7 ca cho 4 Lambda, dùng thư viện `moto` [10] để giả lập AWS. Các ca này kiểm tra chế độ của website mục tiêu, phân biệt `up` và `down`, mở và đóng sự cố, chống ghi trùng, suy ra trạng thái và ghi `status.json`. Cả 7 ca đều đạt.

Mức thứ hai là chạy thật trên AWS với 6 kịch bản TC1 đến TC6. Số liệu trong chương này lấy từ lần chạy của Trinh ngày 23/12/2026 trên tài khoản `787188742486`. Trước đó, ngày 21/12/2026, Thảo đã chạy TC1 đến TC5 trên tài khoản `922268089042`.

Khi kiểm thử, hệ thống được triển khai với `SCHEDULE_MINUTES=1`. Sự cố được tạo bằng `test-scripts/simulate.sh` và theo dõi bằng `test-scripts/status.sh`. Giờ trong chương này là giờ UTC, cộng 7 giờ để ra giờ Việt Nam.

### 5.2. Kiểm thử khả năng dựng lại hệ thống

Trước khi chạy TC1 đến TC6, nhóm xóa toàn bộ hệ thống bằng `cleanup.sh` rồi dựng lại bằng `deploy.sh`. Sau khi xóa, kiểm tra theo tag `Project` ở cả 2 Region không còn tài nguyên nào. Sau khi dựng lại, checker ở cả 2 Region trả về `"up": 1`. Việc duy nhất phải làm bằng tay là bấm xác nhận email của SNS, vì AWS yêu cầu chủ hộp thư đồng ý.

![cleanup.sh xóa 2 stack, không còn tài nguyên mang tag của đồ án](../../evidence/w4/trinh-w4-01-cleanup.png)

*Hình 5.1: `cleanup.sh` xóa 2 stack, không còn tài nguyên mang tag của đồ án*

![deploy.sh dựng lại hệ thống, checker ở 2 Region trả về "up": 1](../../evidence/w4/trinh-w4-02-rebuild-deploy.png)

*Hình 5.2: `deploy.sh` dựng lại hệ thống, checker ở 2 Region trả về `"up": 1`*

### 5.3. Kết quả các kịch bản

**Bảng 5.1:** Kết quả 6 kịch bản kiểm thử

| TC | Kịch bản | Mong đợi | Thực tế | Kết quả |
| :--- | :--- | :--- | :--- | :--- |
| TC1 | Bình thường | 6 Alarm `OK`, trang xanh | Đúng như mong đợi, HTTP 200 | Đạt |
| TC2 | Website sập (`down`) | 2 Alarm `endpoint-down`, email, trang đỏ | HTTP 503, 2 Alarm `ALARM`, 2 sự cố `OPEN`, nhận email, trang đỏ | Đạt |
| TC3 | Chỉ `us-west-2` thấy lỗi (`down-us-west-2`) | 1 Alarm, trang cam | Chỉ `endpoint-down-usw2` kêu, `us-east-1` vẫn `Up`, trang "Gián đoạn một phần" | Đạt |
| TC4 | Website chậm (`slow 1500`) | 2 Alarm `high-latency`, trang cam | Độ trễ 1543 ms và 1718 ms, 2 sự cố `SLOW`, 2 Alarm `endpoint-down` vẫn `OK` | Đạt |
| TC5 | Khôi phục (`ok`) | Alarm về `OK`, sự cố `CLOSED` | 2 sự cố của TC2 chuyển `CLOSED`, có `durationSec`, trang xanh | Đạt |
| TC6 | Checker hỏng (SSM chứa `{}`) | Alarm `checker-errors-usw2` kêu | Checker báo `KeyError`, Alarm kêu sau 86 giây | Đạt |

![TC1, Status Page khi hệ thống bình thường](../../evidence/w4/trinh-w4-03-tc1-normal.png)

*Hình 5.3: TC1, Status Page khi hệ thống bình thường*

![TC2, 2 Alarm endpoint-down chuyển ALARM, 2 sự cố OPEN](../../evidence/w4/trinh-w4-04-tc2-alarm.png)

*Hình 5.4: TC2, 2 Alarm `endpoint-down` chuyển `ALARM`, 2 sự cố `OPEN`*

![TC2, email SNS báo Alarm chuyển từ OK sang ALARM](../../evidence/w4/trinh-w4-05-tc2-email.png)

*Hình 5.5: TC2, email SNS báo Alarm chuyển từ `OK` sang `ALARM`*

![TC2, Status Page báo "Gián đoạn nghiêm trọng"](../../evidence/w4/trinh-w4-07-tc2-page-red.png)

*Hình 5.6: TC2, Status Page báo "Gián đoạn nghiêm trọng"*

![TC3, chỉ us-west-2 báo Down](../../evidence/w4/trinh-w4-09-tc3-partial.png)

*Hình 5.7: TC3, chỉ `us-west-2` báo `Down`*

![TC4, độ trễ ở cả 2 Region vượt ngưỡng 1000 ms](../../evidence/w4/trinh-w4-10-tc4-slow.png)

*Hình 5.8: TC4, độ trễ ở cả 2 Region vượt ngưỡng 1000 ms*

![TC6, checker báo KeyError và Alarm checker-errors-usw2 chuyển ALARM](../../evidence/w4/trinh-w4-11-tc6-checker-error.png)

*Hình 5.9: TC6, checker báo `KeyError` và Alarm `checker-errors-usw2` chuyển `ALARM`*

### 5.4. Thời gian phát hiện và vòng đời sự cố

Thời gian phát hiện tính từ lúc website mục tiêu đổi trạng thái đến lúc Alarm kêu.

**Bảng 5.2:** Thời gian phát hiện và thời lượng sự cố

| Kịch bản | Đổi trạng thái | Alarm kêu | Phát hiện sau | Alarm về `OK` | `durationSec` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| TC2, `us-east-1` | 07:21:46 | 07:23:47 | 121 giây | 07:34:47 | 660 |
| TC2, `us-west-2` | 07:21:46 | 07:24:36 | 170 giây | 07:34:36 | 600 |
| TC3, `us-west-2` | 07:38:14 | 07:41:36 | 202 giây | 07:47:36 | 360 |
| TC4, `us-east-1` | 07:49:55 | 07:51:59 | 124 giây | 07:55:59 | 240 |
| TC4, `us-west-2` | 07:49:55 | 07:52:24 | 149 giây | 07:56:24 | 240 |
| TC6, checker `us-west-2` | 07:59:28 | 08:00:54 | 86 giây | 08:10:54 | 600 |

Với lịch 1 phút, sự cố của website được phát hiện sau 121 đến 202 giây, trung bình khoảng 153 giây. Phần lớn thời gian này là do Alarm phải đợi đủ 2 chu kỳ lỗi liên tiếp. Hai Region không kêu cùng lúc vì mỗi Alarm được đánh giá vào thời điểm khác nhau trong phút. Với lịch 5 phút khi chạy thường, nhóm ước tính mất 10 đến 15 phút nhưng chưa đo trường hợp này.

Cần lưu ý `durationSec` là khoảng thời gian Alarm ở trạng thái `ALARM`, không phải thời gian website thật sự lỗi, vì cả lúc bắt đầu và lúc kết thúc đều trễ do Alarm cần thời gian xác nhận.

![Sự cố ở trạng thái OPEN trong lúc website sập](../../evidence/w4/trinh-w4-06-tc2-ddb-open.png)

*Hình 5.10: Sự cố ở trạng thái `OPEN` trong lúc website sập*

![Các sự cố đó chuyển sang CLOSED sau khi khôi phục, có durationSec](../../evidence/w4/trinh-w4-08-tc5-ddb-closed.png)

*Hình 5.11: Các sự cố đó chuyển sang `CLOSED` sau khi khôi phục, có `durationSec`*

### 5.5. Vấn đề phát hiện khi kiểm thử

Ngay sau khi dựng lại hệ thống, bảng DynamoDB có một sự cố `CHECKER_ERROR` ở `us-east-1`, bắt đầu lúc 07:04:59 và tự đóng sau 300 giây. Xem lại `deploy.sh`, stack primary được tạo kèm lịch chạy mỗi phút, còn SSM Parameter chỉ được ghi ở bước sau. Nhiều khả năng checker đã chạy trước khi có cấu hình.

Lỗi này tự hết và không ảnh hưởng tới dữ liệu giám sát. Nếu làm tiếp, nhóm có thể ghi SSM Parameter trước, hoặc tạo lịch ở trạng thái tắt rồi bật sau khi cấu hình xong.

### 5.6. Đánh giá mức độ hoàn thành

**Bảng 5.3:** Đối chiếu kết quả với mục tiêu ban đầu

| Mục tiêu (mục 1.2) | Kết quả | Minh chứng |
| :--- | :--- | :--- |
| 1. Kiểm tra từ 2 Region | Đạt | TC1, TC3 |
| 2. Email khi lỗi và khi hết lỗi | Đạt | Hình 5.5, email `OK` ở `evidence/w4/thao-w4-09-sns-email-ok.png` |
| 3. Lịch sử sự cố và thời lượng | Đạt | Hình 5.10, Hình 5.11 |
| 4. Phân biệt lỗi một phần và sập hẳn | Đạt | TC2, TC3 |
| 5. Dựng và xóa bằng code | Đạt | Mục 5.2 |
| 6. Tuân thủ Learner Lab | Đạt | Chương 4, Chương 6 |

### 5.7. Hạn chế và hướng phát triển

**Bảng 5.4:** Hạn chế hiện tại và hướng phát triển

| Hạn chế hiện tại | Hướng phát triển |
| :--- | :--- |
| DynamoDB, Status Page và `incident-recorder` chỉ ở `us-east-1`. Region này gặp sự cố thì mất cả trang trạng thái | Dùng DynamoDB Global Tables và nhân bản S3 sang Region thứ hai |
| Chỉ xét mã HTTP, chưa kiểm tra nội dung trang | Thêm kiểm tra chuỗi ký tự mong đợi trong phản hồi |
| Alarm gắn với một endpoint. Thêm website vào SSM thì có metric nhưng chưa có Alarm riêng | Sinh Alarm theo danh sách endpoint khi triển khai |
| Sự cố `CHECKER_ERROR` chỉ nằm trong DynamoDB và email, không hiện trên Status Page | Thêm mục trạng thái của chính hệ thống giám sát |
| Status Page dùng HTTP qua S3 website endpoint | Đặt CloudFront phía trước để có HTTPS |
| Chỉ cảnh báo qua email | Thêm kênh chat như Slack hoặc Telegram |

#### Lộ trình mở rộng thành đề tài lớn (*Synthetic user-experience monitoring platform*)

*(Đoạn này do Lê Thị Thu Thảo bổ sung trong PR #13.)*

Kết quả hoàn thành trong 4 tuần là Phase 1 của hệ thống. Khi mở rộng thành đồ án chuyên ngành, khóa luận tốt nghiệp hoặc nghiên cứu khoa học sinh viên với chủ đề *Synthetic user-experience monitoring platform*, nhóm định hướng tái sử dụng toàn bộ mã nguồn và mẫu CloudFormation (infra/template.yaml) của Phase 1, đồng thời giữ nguyên các ràng buộc của AWS Academy Learner Lab (chỉ triển khai ở us-east-1 và us-west-2, dùng LabRole, tuân thủ giới hạn tài nguyên và ngân sách):

- **Phase 2 – Kiểm thử kịch bản người dùng nhiều bước (headless browser):** mở rộng từ kiểm tra HTTP GET đơn lẻ sang chạy trình duyệt không giao diện (như Playwright hoặc Puppeteer trên AWS Lambda container image hoặc EC2 cỡ nhỏ trong giới hạn Lab) để mô phỏng luồng thao tác nhiều bước (mở trang, đăng nhập, tìm kiếm, xác minh phần tử giao diện). Kết quả từng bước và tổng thời gian thực thi tiếp tục đẩy về CloudWatch, SNS và DynamoDB của Phase 1.

- **Phase 3 – Tính toán SLA/SLO và báo cáo định kỳ hằng tháng:** bổ sung hàm Lambda tổng hợp định kỳ từ bảng sự cố DynamoDB (durationSec) và chuỗi metric CloudWatch để tính tỷ lệ khả dụng thực tế (Availability %), theo dõi ngân sách lỗi (Error Budget) so với mục tiêu SLO (ví dụ 99,9%) và tự động xuất báo cáo SLA hằng tháng lưu trữ trên S3.

- **Hướng nghiên cứu – Phát hiện sớm sự cố thông qua phân tích độ trễ:** đặt câu hỏi nghiên cứu liệu biến động bất thường của độ trễ (LatencyMs) đo đồng thời từ nhiều Region trước thời điểm website trả lỗi HTTP có thể cảnh báo sớm sự cố ngừng hoạt động với tỷ lệ báo động giả thấp hay không. Về thực nghiệm trên AWS, nhóm thu thập chuỗi độ trễ từ us-east-1 và us-west-2 theo các kịch bản suy giảm hiệu năng tăng dần trên target-site, sau đó so sánh phương pháp ngưỡng tĩnh hiện tại (> 1000 ms trong 2/2 chu kỳ) với các phương pháp ngưỡng động thống kê (EWMA, Z-score hoặc CloudWatch Anomaly Detection) dựa trên thời gian phát hiện sớm (lead time), độ chính xác (precision/recall) và chi phí vận hành thực tế.
