# Kết nối trợ lý AI trên mobile

Cập nhật ngày 07/12/2026. Flutter gọi Spring Boot bằng tài khoản người dùng; Spring Boot gọi AI-service và lấy chi tiết thủ tục từ database. Mobile không gọi Ollama trực tiếp và không chứa khóa nội bộ `AI_SERVICE_API_KEY`.

## 1. Chức năng đã nối

- Gửi câu hỏi, hiển thị nội dung trả lời thực tế và lưu lịch sử theo tài khoản.
- Hiển thị mã, tên thủ tục và nút **Xem chi tiết** từ `assistant.procedures`. Màn hình chi tiết lấy dữ liệu database bằng ID số do backend cung cấp; không đoán ID từ câu trả lời của model.
- Khi backend trả `need_choice`, hiển thị các nút lựa chọn. Chạm một lựa chọn gửi lại câu hỏi tương ứng cùng `procedureId` trong chính hội thoại đó. Các câu tiếp theo giữ thủ tục đã chọn.
- Hiển thị thủ tục liên quan, liên kết biểu mẫu HTTP/HTTPS và lời nhắc mở dữ liệu đầy đủ khi đáp án là bản tóm tắt.
- Tải lại lịch sử vẫn giữ nguồn, lựa chọn và đánh giá hữu ích. Tin nhắn cũ chưa có metadata tiếp tục dùng giao diện cũ. Nếu backend đã gỡ liên kết của nguồn ngừng áp dụng, mobile không tự tìm mã cũ để dựng lại liên kết đó.
- Chờ AI tối đa 930 giây mặc định, riêng API chat. Những API thông thường vẫn có thời gian chờ nhận 30 giây. Trong lúc chờ có thông báo và số giây đã chờ, khóa gửi trùng và đổi hội thoại trong màn hình chat.
- Đổi thủ tục ngữ cảnh bằng tay sẽ mở hội thoại mới ở câu hỏi tiếp theo, tránh trộn các cuộc trò chuyện. Đổi tài khoản không nhận thêm phản hồi của tài khoản trước vào màn hình mới.

Đây vẫn là HTTP chờ đáp án hoàn chỉnh, chưa có streaming hoặc tiến trình sinh chạy nền để mobile theo dõi. Tăng timeout không làm model trả lời nhanh hơn. Nếu timeout hoặc mất mạng, mở lại lịch sử trước khi gửi lại; backend có thể đã hoàn tất câu hỏi. Ứng dụng không tự động gửi lại câu hỏi lỗi.

## 2. Chạy trên điện thoại Android thật

1. Khởi chạy MySQL, Ollama, AI-service và Spring Boot theo [hướng dẫn cài AI](../guides/huong-dan-cai-model-va-ai-service.md). Khởi động lại Spring Boot sau khi cập nhật mã nguồn lần này để nhận trường `procedureId` trên API gửi tin nhắn.
2. Trong web admin, bảo đảm các thủ tục muốn hỏi đang áp dụng và đã đồng bộ RAG. Không cần mở web admin liên tục để mobile chat.
3. Máy tính và điện thoại cùng mạng Wi-Fi; bật gỡ lỗi USB và cho phép máy tính kết nối. Chạy các lệnh sau:

```bash
cd /home/thawn/worksapce/DVC/mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter devices
hostname -I
```

Lấy ID Android trong kết quả `flutter devices` và IP LAN của máy tính từ `hostname -I`. Ví dụ IP tại thời điểm kiểm tra là `192.168.1.27`; IP này có thể thay đổi khi đổi mạng. Thay `ID_DIEN_THOAI` bằng ID thật:

```bash
flutter run -d ID_DIEN_THOAI \
  --dart-define=API_URL=http://192.168.1.27:8080 \
  --dart-define=USE_MOCK_AUTH=false \
  --dart-define=USE_MOCK_PROCEDURE=false
```

`10.0.2.2` chỉ dành cho Android Emulator. `127.0.0.1` trên điện thoại là chính điện thoại, không phải máy tính. Chỉ cấu hình địa chỉ Spring Boot trên mobile; AI-service và Ollama có thể tiếp tục nghe ở localhost của máy tính. Nếu không truy cập được backend, kiểm tra cổng 8080 có được lắng nghe trên mạng LAN và tường lửa của máy tính.

Không cần cấu hình `AI_SERVICE_URL` trên mobile cho luồng chat này. Không bật `USE_MOCK_AUTH=true` khi thử chat thật vì backend cần Bearer token hợp lệ. Đăng nhập bằng tài khoản người dùng mobile; tài khoản quản trị web dùng cơ chế đăng nhập riêng.

Android manifest chính đã có quyền Internet và cho phép HTTP để demo mạng LAN, áp dụng cả khi đóng gói APK. Khi triển khai qua tên miền công khai, dùng HTTPS. Không đưa khóa AI vào `--dart-define`.

Nếu cần đổi timeout chat khi chạy hoặc build:

```bash
flutter run -d ID_DIEN_THOAI \
  --dart-define=API_URL=http://192.168.1.27:8080 \
  --dart-define=CHAT_TIMEOUT_SECONDS=930
```

Giữ timeout mobile dài hơn timeout backend/AI. Nếu dùng proxy trên VPS, proxy cũng cần cho phép thời gian chờ tương ứng. Sau khi thay `--dart-define`, chạy lại ứng dụng; hot reload không đổi cấu hình đã biên dịch.

## 3. Kiểm tra chức năng trên máy thật

1. Đăng nhập mobile và mở tab trợ lý AI.
2. Hỏi **Cần giấy tờ gì cho 1.000894 hoặc 1.116788?** nếu hai mã này có trong database đang áp dụng và đã đồng bộ. Kiểm tra ứng dụng hiện lựa chọn thay vì thông báo chung chung.
3. Chọn một thủ tục, kiểm tra nội dung trả lời và thẻ mã/tên. Bấm **Xem chi tiết**, kiểm tra dữ liệu đúng thủ tục rồi quay về chat.
4. Hỏi tiếp **Còn giấy tờ tùy thân thì sao?**. Kiểm tra nguồn vẫn là thủ tục vừa chọn.
5. Đánh giá câu trả lời, mở lại lịch sử và kiểm tra nội dung, nguồn, đánh giá còn đủ.
6. Từ màn hình chi tiết thủ tục khác, mở trợ lý. Kiểm tra ngữ cảnh hiển thị đúng thủ tục mới.
7. Với câu phải sinh bằng Ollama, kiểm tra thông báo đang chờ. Thời gian phụ thuộc phần cứng; không bấm gửi lại liên tục.

## 4. Hợp đồng API bổ sung

Tạo hội thoại: `POST /api/v1/conversations`, nội dung `{}` hoặc `{"procedureId":51}`. Gửi câu hỏi:

```http
POST /api/v1/conversations/{id}/messages
Authorization: Bearer <token-dang-nhap-mobile>
Content-Type: application/json

{"content":"Cần những giấy tờ gì?","procedureId":51}
```

`51` chỉ là ví dụ ID database. Lựa chọn thực tế phải lấy từ `assistant.options`; không dùng mã thủ tục làm ID. `procedureId` là tùy chọn, client cũ chỉ gửi `content` vẫn chạy được. Khi có lựa chọn, backend kiểm tra thủ tục đang áp dụng; sau khi AI trả thành công mới lưu câu hỏi, đáp án và ngữ cảnh mới trong một giao dịch. Nếu AI lỗi, giữ ngữ cảnh cũ.

`data.reply.assistant` có `state`, `flow`, `answerScope`, `detailsHint`, `procedures`, `options`, `related`, `forms`. Metadata được lưu ở cột JSON hiện có trong `tin_nhan`; phần nối mobile không cần thêm migration database. Nội dung hướng dẫn kỹ thuật đầy đủ về nguồn nằm trong [hợp đồng trợ lý](assistant-answer-details.md).

## 5. Kiểm chứng lần tích hợp 06/12/2026

Đây là số liệu tại thời điểm tích hợp. Sau đợt sửa ngày 07/12, toàn bộ mobile đạt 144 ca, còn 1 ca HTTP thật chủ động bỏ qua; 18 lỗi nêu dưới đây đã được xử lý. Xem [kết quả mới và giới hạn](../reports/README.md) và [dữ liệu kiểm thử sau sửa](../reports/data/mobile-regression-fixes-20261207.json).

- 25 kiểm thử chat Flutter đạt, gồm 13 kiểm thử mới về API, metadata, nút chọn, điều hướng chi tiết, timeout/lỗi, lịch sử, đánh giá và đổi tài khoản.
- 68 kiểm thử backend đạt, gồm hai ca mới về chọn thủ tục trong hội thoại và giữ dữ liệu/ngữ cảnh khi AI lỗi.
- Phân tích mã phần chat và các file kiểm thử đã sửa: không có vấn đề. Đóng gói APK Android debug thành công tại `/home/thawn/worksapce/DVC/mobile/build/app/outputs/flutter-apk/app-debug.apk`, dùng địa chỉ API LAN nêu trên. Bản debug này chưa được cài thử trên điện thoại; khi đổi IP cần build/chạy lại với `API_URL` tương ứng.
- Một kiểm thử HTTP thật đã dùng repository và interceptor xác thực của Flutter → Spring Boot/H2 tạm → AI-service/RAG đang chạy. Đã kiểm tra chọn thủ tục, hỏi tiếp, đọc chi tiết, lịch sử và đánh giá. Không ghi vào MySQL thật; không tạo thêm một phiên BGE/Ollama. Ca này dùng các nhánh trích nguồn, không đo lại tốc độ/chất lượng sinh của model.
- Chạy toàn bộ bộ kiểm thử mobile còn 18 ca lỗi ở home/navigation, hồ sơ cá nhân và nhắc lịch. Đã chạy lại nguyên mã `HEAD` trong thư mục tạm: cùng 18 ca lỗi, không có ca lỗi mới trong danh sách hồi quy lần này. Chi tiết nằm trong [kết quả kiểm chứng](../reports/data/mobile-ai-20261206.json).
- Chưa kiểm thử thao tác trên điện thoại thật vì không có thiết bị ADB được kết nối tại thời điểm thực hiện.

Chạy lại nhóm kiểm thử chat:

```bash
cd /home/thawn/worksapce/DVC/mobile
flutter test --concurrency=1 \
  test/chat_api_integration_test.dart \
  test/chat_metadata_widget_test.dart \
  test/chat_test.dart test/chat_tests.dart
```

`test/live_chat_backend_test.dart` mặc định bỏ qua. Nó chỉ dùng backend H2 tạm ở `127.0.0.1:18080` với các fixture đã chuẩn bị; không trỏ vào backend/MySQL thật để chạy vì ca kiểm thử đăng ký và xóa một tài khoản thử.

## 6. Phân biệt thủ tục cùng tên từ 07/12/2026

Các thẻ lựa chọn, thẻ nguồn và thủ tục liên quan có thêm **Cơ quan thực hiện**. Banner ngữ cảnh sau khi chọn hoặc mở lại hội thoại cũng có tên cơ quan khi dữ liệu đã có. Trường bổ sung `agencyName` là tùy chọn để vẫn đọc được dữ liệu cũ. Tên cơ quan do Spring Boot lấy từ database, không suy ra từ văn bản model.

Với câu **Làm căn cước công dân cần giấy tờ gì?**, kiểm tra ba lựa chọn theo dữ liệu hiện tại:

| Mã | Cơ quan thực hiện |
| --- | --- |
| `1.116410` | Công an cấp xã |
| `1.116407` | Công an cấp tỉnh |
| `1.116405` | Cục Cảnh sát quản lý hành chính về trật tự xã hội |

AI-service giữ cách tìm và trả mã thủ tục như trước. Khi nhận được danh sách mã, server tự tra database để bổ sung cơ quan thực hiện; mobile/admin chỉ hiển thị kết quả này. Phần định tuyến mới theo cụm cơ quan đã được hoàn tác theo yêu cầu. Người dùng phân biệt các lựa chọn bằng dòng cơ quan thực hiện, rồi bấm chọn; những câu hỏi tiếp giữ ngữ cảnh thủ tục đã chọn như luồng chat hiện có.

Sau khi cập nhật mã nguồn, khởi động lại AI-service và backend, tải lại web admin và chạy lại mobile. Thay đổi này dùng dữ liệu cơ quan đã có, không cần migration SQL hay train lại model. Nếu chủ động sửa dữ liệu cơ quan trong admin, tiếp tục đồng bộ RAG như các lần sửa thủ tục khác.

Trước khi hoàn tác phần định tuyến AI, 69 kiểm thử backend và 26 kiểm thử chat Flutter đã đạt; phân tích mã chat không có vấn đề, admin và APK Android debug build thành công. Các thay đổi hiển thị cơ quan này được giữ lại. Kết quả 18 ca thử định tuyến cơ quan trong AI-service trước đây không còn áp dụng sau khi hoàn tác. Kết quả kiểm chứng hiện tại nằm trong [báo cáo cơ quan](../reports/data/assistant-agency-20261207.json). Chưa kiểm tra trên điện thoại thật.
