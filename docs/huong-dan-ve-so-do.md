# Hướng dẫn tự vẽ sơ đồ kiến trúc bằng draw.io

Dùng khi muốn vẽ lại bằng tay cho khớp với hệ thống bạn thật sự dựng.

## 1. Chuẩn bị (2 phút)
1. Vào https://app.diagrams.net (draw.io), chọn **Device** để lưu file vào máy, hoặc mở file `architecture/architecture-diagram.drawio` có sẵn.
2. Bên trái bấm **+ More Shapes** → tick **AWS 19** (hoặc **AWS Architecture 2021**) → **Apply**. Thanh bên trái sẽ có các icon AWS.
3. Bật lưới: **View → Grid**, đặt kích thước ô 10 để căn thẳng hàng.

## 2. Vẽ từ ngoài vào trong (thứ tự quan trọng)
1. **Khung ngoài cùng:** kéo ô *AWS Cloud* (nhóm *AWS Groups*). Ghi "AWS Cloud (AWS Academy Learner Lab)".
2. **Khung Region:** kéo ô *Region* vào trong, ghi `us-east-1 (N. Virginia)`. Làm khung thứ hai ghi `us-west-2 (Oregon)`.
3. **Ô dịch vụ:** với mỗi dịch vụ (EventBridge, Lambda, CloudWatch, SNS, DynamoDB, S3, Systems Manager) vẽ một hình chữ nhật viền cùng màu dịch vụ, tiêu đề ở góc trái trên. Bên trong đặt icon và nhãn.
4. **Icon:** gõ tên dịch vụ vào ô tìm kiếm bên trái (ví dụ *Lambda*), kéo vào ô dịch vụ. Giữ **Shift** khi kéo góc để không méo.
5. **Nhãn:** bấm đúp vào icon hoặc chọn rồi gõ. Tên in đậm, mô tả nhỏ bên dưới.
6. **Ngoài AWS:** thêm *Website của nhóm*, *Team Email*, *Người xem Status Page*.

## 3. Nối mũi tên
1. Rê chuột vào icon, kéo từ chấm xanh sang icon đích để nối.
2. Trong bảng **Style** bên phải: đặt *Waypoints → Orthogonal* để đường gấp khúc vuông góc.
3. Mũi tên đứt (dashed) cho các quan hệ "đọc cấu hình" hoặc "HTTP GET".

## 4. Đánh số bước
1. Vẽ hình tròn nhỏ (22×22), tô màu `#232F3E`, chữ trắng, ghi số 1, 2, 3...
2. Đặt đè lên mũi tên tương ứng.
3. Thêm khung *Luồng hoạt động* ở dưới, chú thích từng số.

## 5. Màu theo dịch vụ (cho giống chuẩn AWS)
| Nhóm | Mã màu |
| :-- | :-- |
| EventBridge, CloudWatch, SNS, SSM | `#E7157B` (hồng) |
| Lambda, EC2 | `#ED7100` (cam) |
| DynamoDB | `#3B48CC` (xanh dương) |
| S3 | `#7AA116` (xanh lá) |
| Region | `#00A4A6` (viền đứt) |

## 6. Xuất ảnh
**File → Export as → PNG** → chọn *Zoom 200%*, tick *Transparent background* nếu muốn → lưu thành `evidence/w1/arch-v1.png` và `architecture/architecture-diagram.png`. Lưu thêm file `.drawio` (File → Save).

## 7. Tự kiểm tra trước khi nộp
- [ ] Mỗi icon trên sơ đồ đều là tài nguyên bạn **thật sự có** trên AWS.
- [ ] Có đủ 2 Region, mỗi Region có checker, SSM, EventBridge, CloudWatch, SNS.
- [ ] Tên tài nguyên trên sơ đồ khớp với tên trên AWS Console.
- [ ] Có ghi tên nhóm và Learner Lab.
- [ ] Đánh số bước khớp với phần giải thích trong `docs/flow-notes.md`.
