# Kiểm tra luồng AI-service, backend và admin — 30/11/2026

> Báo cáo lịch sử tại ngày 30/11/2026. Giữ nguyên số liệu theo phiên bản lúc đo; không dùng làm kết luận cho mã nguồn hiện tại. Xem [kết quả kiểm thử mới hơn](../../reports/README.md).

Đợt kiểm tra này xác minh luồng trả lời đúng phần được hỏi, kèm mã/ID thủ tục và mở chi tiết từ database. Chưa thay đổi hoặc kiểm tra tích hợp mobile. Các số đo trong báo cáo AI v3 ban đầu được giữ riêng vì xảy ra trước khi bổ sung nhánh tóm tắt hồ sơ.

## Môi trường và dữ liệu

- Model thật trong Ollama: `tthc-v3:q8`, runtime `tthc-v3.2`, CPU; BGE-M3 và reranker thật, cấu hình 8 luồng trong đợt thử này.
- FastAPI cổng 8011, Spring Boot cổng 18080 với H2 trong RAM, admin Vite cổng 5179. Cache và snapshot RAG dùng thư mục tạm riêng. Không kết nối/sửa MySQL vận hành.
- Dữ liệu nền AI có 198 thủ tục. Ca chạy xuyên suốt nhập một thủ tục thật `1.000894` từ `clean.json` vào database tạm; backend chỉ cho dùng nguồn đã công bố, đúng phiên bản tương ứng. Đây chưa phải kiểm thử tải hay kiểm thử đủ 198 thủ tục xuyên suốt.
- Mức `249000 VND` chỉ dùng trong bản sao kiểm thử cập nhật, không phải lệ phí thực tế. File `clean.json` gốc giữ nguyên SHA256 `46405fb015c713e583cebffab9a34b264f54c23ff2886b1687ba27c51a48ef44`.

## Kết quả

| Nhóm | Kết quả |
| --- | --- |
| AI-service | 56 kiểm thử đạt |
| Backend | 64 kiểm thử đạt, không lỗi/bỏ qua |
| Admin | Build production đạt; 2 file kiểm thử helper đạt |
| Toàn luồng HTTP thật | 16 điểm kiểm tra đạt |
| Trình duyệt Chrome | Đăng nhập, URL trở lại, gửi câu hỏi, thẻ nguồn, mở chi tiết chỉ đọc, tải lại giữ phiên, giao diện 390px không tràn ngang và nút đồng bộ tất cả đều đạt |

Các kiểm thử backend bao gồm phiên bản nguồn đã cũ khi hỏi có/không chọn sẵn thủ tục, mã tham chiếu ngoài danh mục, nguồn của câu hỏi tiếp, metadata lịch sử, tên biểu mẫu và loại URL không hợp lệ. Đồng bộ tất cả được thử với hơn một trang dữ liệu, gồm thủ tục đang áp dụng và bản nháp. Lỗi dịch vụ AI và thử lại có kiểm thử với client giả lập; đợt chạy HTTP thật sử dụng dịch vụ AI đang hoạt động.

## Các điểm kiểm tra xuyên suốt

1. Đăng nhập admin bằng cookie/CSRF.
2. Nhập JSON đầy đủ vào database và xác nhận hàng đợi tự đồng bộ.
3. Hỏi thành phần hồ sơ, nhận `overview`, mã thủ tục, ID database và liên kết chi tiết đúng.
4. Gọi API chi tiết, xác nhận có dữ liệu giấy tờ và các bước đầy đủ.
5. Gọi Ollama qua API thử của backend, nhận kết quả “Giấy chứng nhận kết hôn”.
6. Tạo hội thoại người dùng, hỏi tiếp về giấy tờ tùy thân, đọc lại lịch sử và kiểm tra nguồn/ID được giữ.
7. Sửa lệ phí trong bản sao, tăng phiên bản lên 2 và chờ lập chỉ mục xong.
8. Hỏi lại, nhận mức thử mới và liên kết phiên bản 2.
9. Tìm toàn danh mục đang được database cho phép, nhận đúng nguồn vừa nhập.
10. Bấm đồng bộ toàn bộ, xác nhận hàng đợi xử lý thành công.
11. Ngừng áp dụng, xác nhận RAG gỡ nguồn, API chi tiết công khai trả 404 và hỏi tiếp không trả câu trả lời từ nguồn cũ.
12. Đọc lại hội thoại cũ: giữ văn bản lịch sử, không còn thẻ mở chi tiết đã ngừng.

16 điểm trong file JSON chia riêng các bước lưu/đồng bộ/đọc ở một số mục trên. [Kết quả và nội dung phản hồi](data/assistant-stack-20261130.json) đã loại thông tin đăng nhập và token.

## Thời gian quan sát

| Ca thử | Nhánh xử lý | Thời gian AI báo |
| --- | --- | ---: |
| Hồ sơ đăng ký kết hôn, đã chọn thủ tục | Tóm tắt từ nguồn | 9 ms |
| Kết quả đăng ký kết hôn, đã chọn thủ tục | Ollama sinh | 6.582 giây |
| Mức phí thử sau cập nhật, có ghi chú trong nguồn | Ollama sinh | 29.656 giây |
| Giấy tờ tùy thân, không chọn sẵn thủ tục | Truy xuất thật rồi trích nguồn | 21.964 giây |
| Hỏi thủ tục đã ngừng | Chặn vì không còn nguồn | 1 ms |

Đây là thời gian của một lượt trên cache và máy hiện tại, không phải trung bình, p95 hay SLA; chưa bao gồm toàn bộ độ trễ giao diện/mạng. Câu hỏi trích nguồn nhanh không chứng minh tốc độ sinh của model. Câu kết quả ngắn và model đã được làm nóng cũng không đại diện cho câu quy trình dài.

## Phạm vi còn lại

Luồng này đủ để bạn thử hỏi đáp, đối chiếu chi tiết và thay đổi nguồn bằng admin. Chưa đủ bằng chứng để công bố tỷ lệ chính xác chung, chịu tải nhiều người hay độ chính xác pháp lý của toàn bộ dữ liệu. Cần tiếp tục kiểm tra câu hỏi giữ riêng và điều kiện ngoại lệ. Model vẫn có thể bỏ sót hoặc diễn đạt sai; RAG, guard và liên kết chi tiết giúp kiểm soát nhưng không loại bỏ toàn bộ lỗi.

Không thay trọng số GGUF hay tài sản runtime xuất cùng model. Không sửa mobile. Mobile cần nối API thật, hiển thị thẻ chi tiết/lựa chọn và xử lý thời gian chờ trong đợt tiếp theo. Các tiến trình thử nghiệm được dừng sau kiểm tra; Ollama có sẵn của người dùng được giữ nguyên.

Cách sử dụng và hợp đồng API: [Hỏi đáp và xem chi tiết](../../modules/assistant-answer-details.md).
