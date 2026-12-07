# Tìm địa chỉ nơi tiếp nhận trong Hồ sơ của tôi

Cập nhật ngày 07/12/2026. Phần này thuộc Hồ sơ của tôi → Nơi dự định nộp / Nơi thực tế đã nộp → Tìm nơi tiếp nhận. Luồng hỏi đáp RAG/Ollama giữ nguyên.

## Phạm vi đã triển khai

- Chọn khu vực tìm kiếm theo địa phương, không yêu cầu địa chỉ nhà hay GPS và không xếp hạng khoảng cách.
- Ưu tiên địa phương đã chọn riêng cho hồ sơ. Nếu hồ sơ chưa chọn thì lấy địa phương hợp lệ trong thông tin tài khoản. Chọn khu vực cho hồ sơ không đổi tài khoản.
- Nhớ lựa chọn trên thiết bị theo tài khoản và ID hồ sơ; không đọc lại lựa chọn toàn cục cũ của tài khoản khác. Bỏ chọn cũng được nhớ. Các thiết bị khác chưa đồng bộ lựa chọn này.
- Mobile gọi API server để lấy cơ quan có địa chỉ đã lưu, đã liên kết với đúng thủ tục và thuộc địa phương được chọn hoặc địa phương con. Cơ quan đã kiểm chứng xếp trước.
- Đổi địa phương liên tiếp không để kết quả của yêu cầu cũ ghi đè kết quả mới.
- Chọn nơi nộp vẫn lưu ID cơ quan hiện có vào hồ sơ trên server; mở lại chi tiết đọc được cơ quan đó. Địa chỉ được hiển thị nguyên dữ liệu đã lưu; hệ thống không tự tạo số nhà hay đường còn thiếu.

**Chưa tích hợp API tìm địa chỉ bên ngoài và chưa gọi Groq.** Khi database chưa có địa chỉ phù hợp, giao diện báo chưa có dữ liệu và dịch vụ bên ngoài chưa kích hoạt. Không đưa địa chỉ mẫu vào database thật để lấp chỗ trống. Địa chỉ có trong hệ thống vẫn cần xác nhận cơ quan đang tiếp nhận đúng trường hợp.

## API

```http
GET /api/v1/procedures/{procedureId}/receiving-agencies?localityId=...
```

`procedureId` và `localityId` là ID database. Phản hồi `data` gồm:

| Trường | Ý nghĩa |
| --- | --- |
| `procedureId`, `localityId`, `localityName` | Thủ tục và địa phương đã kiểm tra tồn tại |
| `source` | Hiện là `database` |
| `status` | `found` hoặc `no_data` |
| `message` | Giải thích nguồn và giới hạn kết quả |
| `agencies` | Danh sách cơ quan theo cấu trúc cũ, gồm ID, tên, địa chỉ, nguồn và trạng thái kiểm chứng |

Thủ tục không đang áp dụng hoặc địa phương không tồn tại trả 404; thiếu `localityId` trả 400. Endpoint cũ `/agencies` vẫn được giữ. API mới chỉ trả dữ liệu địa chỉ công khai đã lưu; không nhận token dịch vụ bên ngoài từ mobile.

## Cấu hình

Đã thêm vào `/home/thawn/worksapce/DVC/server/.env` và bản mẫu `.env.example`:

```dotenv
AGENCY_LOOKUP_PROVIDER=database
AGENCY_LOOKUP_API_KEY=
```

`database` là provider duy nhất đang triển khai. Biến khóa được để trống, dành cho một nhà cung cấp đủ điều kiện sử dụng trong tương lai; provider hiện tại không đọc và không dùng khóa đó. Điền một khóa vào biến này **không tự tạo kết nối API**. Chọn provider chưa triển khai trả lỗi 503 có hướng dẫn cấu hình, không gọi mạng ngầm.

File `.env` được Git bỏ qua và giới hạn quyền đọc/ghi cho chủ sở hữu trên máy hiện tại. Bản mẫu chỉ có biến trống. Không đặt khóa trong Flutter, Git, nhật ký hay ảnh chụp màn hình. Khóa đã xuất hiện trong cuộc trò chuyện cần được thu hồi tại nhà cung cấp. Không dùng khóa đã lộ làm khóa vận hành.

Khởi động lại backend để nhận API và cấu hình mới, rồi chạy lại mobile. Không cần migration SQL hoặc nạp lại model cho đợt này.

## Hướng mở rộng

`ReceivingAgencyProvider` tách cách tra cứu khỏi controller và giao diện. Một nguồn bên ngoài trong tương lai cần được kiểm tra điều kiện sử dụng, cung cấp địa chỉ có nguồn, xử lý hạn mức, giới hạn tần suất, thời gian chờ và lưu đệm theo quy định của nguồn đó. Nếu kết quả chưa có ID cơ quan trong database, cần bước lưu/ánh xạ và kiểm tra trước khi cho chọn làm nơi nộp; không dùng ID do model tự tạo.

Chưa bổ sung adapter, đường dẫn API hay quy trình lấy khóa Groq. [Điều khoản GroqCloud](https://console.groq.com/docs/legal/services-agreement) yêu cầu người dùng từ 18 tuổi. Hạn mức áp dụng ở cấp tổ chức theo [tài liệu Groq](https://console.groq.com/docs/rate-limits), nên thay key trong cùng tổ chức không làm mới quota.

## Kiểm tra

- Backend dùng H2 tạm: lọc đúng thủ tục/khu vực, gồm địa phương con; loại cơ quan thiếu địa chỉ; không đưa dữ liệu ngoài khu vực vào kết quả; xử lý địa phương lỗi/vòng lặp và tham số thiếu.
- Flutter: ưu tiên lựa chọn riêng của hồ sơ, tách tài khoản/khách/hồ sơ, nhớ thao tác bỏ chọn, xử lý địa phương cũ không còn hợp lệ, giữ đúng ID và địa chỉ từ API, bỏ qua phản hồi trễ và kiểm thử các hành động sẵn có.
- Các địa chỉ trong test là dữ liệu kiểm thử, không được nhập vào database thật. Chưa thử trên điện thoại thật và chưa kiểm tra chất lượng của bất kỳ dịch vụ tìm địa chỉ bên ngoài nào.
