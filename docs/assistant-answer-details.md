# Hỏi đáp đúng trọng tâm và xem chi tiết thủ tục

Cập nhật ngày 30/11/2026. Phạm vi triển khai gồm AI-service, Spring Boot và web admin. Chưa sửa mã nguồn Flutter hoặc thay trọng số model đã train.

## 1. Cách dùng trong admin

1. Khởi chạy Ollama có `tthc-v3:q8`, AI-service, backend và admin theo [hướng dẫn cài AI](/home/thawn/worksapce/DVC/docs/huong-dan-cai-model-va-ai-service.md). Backend đọc `.env` khi chạy `mvn spring-boot:run`. Timeout hỏi AI mặc định 900 giây; kiểm tra `AI_SERVICE_TIMEOUT_SECONDS` nếu `.env` cũ vẫn ghi 55.
2. Vào **Đồng bộ RAG**, bấm **Đồng bộ tất cả** nếu mới nhận database hoặc dựng lại chỉ mục. Chờ các thủ tục đang áp dụng hiển thị **Đã đồng bộ**. Bản nháp/ngừng áp dụng hiển thị **Đã gỡ khỏi RAG** sau khi xử lý xong.
3. Vào **Thử trợ lý AI**, nhập câu hỏi. Có thể hỏi toàn danh mục hoặc mở chi tiết một thủ tục đang áp dụng rồi bấm **Hỏi trợ lý về thủ tục này**.
4. Câu trả lời kèm thẻ mã/tên thủ tục. Bấm **Xem chi tiết** để mở đầy đủ dữ liệu đã lưu ở database: hồ sơ, số bản, lưu ý, trình tự, cách nộp, phí và các nhóm thông tin còn lại.
5. Khi có nhiều trường hợp, chọn thủ tục trong danh sách lựa chọn. Câu hỏi tiếp giữ nguồn từ lượt trả lời trước. **Cuộc hỏi mới** xóa phiên thử trên trang.

Phiên thử của admin chỉ giữ lịch sử trong trang, không lưu vào hội thoại của người dùng. Tải lại hoặc rời trang sẽ mất phiên thử. Các hội thoại qua API người dùng vẫn được lưu database.

## 2. Quy tắc trả lời

- Câu hỏi hẹp trả lời phần được hỏi, không tự chép toàn bộ thủ tục. Ví dụ hỏi giấy tờ tùy thân thì giữ cả ngoại lệ tra cứu/xuất trình liên quan, không chỉ liệt kê tên giấy tờ.
- Câu hỏi thành phần hồ sơ có thể nhận bản tóm tắt theo các nhóm trong nguồn. Phản hồi ghi rõ `answerScope=overview`, có lời nhắc mở chi tiết; không coi bản tóm tắt là danh sách đủ mọi điều kiện.
- Câu hỏi quy trình vẫn dùng model khi cần. Nếu thiếu đoạn xác nhận hoặc điều kiện có mặt quan trọng mà bộ kiểm tra nhận diện được, hệ thống bổ sung nguyên đoạn nguồn còn thiếu. Đây là kiểm tra có phạm vi cụ thể, không bảo đảm phát hiện mọi thiếu sót.
- Các nhánh trích nguồn có `flow=source_*`, phân biệt với `flow=answered` do Ollama sinh. Runtime v3 kiểm tra hash, prompt, nguồn, số liệu và giới hạn sinh; đáp án bị cắt không được trả thành công.
- Backend chỉ cho tìm trong thủ tục đang áp dụng có ID/mã/phiên bản khớp RAG. Khi nguồn chưa đồng bộ, không dùng bản cũ để trả lời. Backend kiểm tra lại phiên bản sau khi AI trả kết quả.
- Mã/ID/tên và đường dẫn mở chi tiết trong API ứng dụng được backend lấy từ database. Không dùng ID hay đường dẫn do model tự viết trong nội dung câu trả lời.

Sửa dữ liệu qua admin vẫn lưu database trước và xếp hàng đồng bộ. AI-service đang chạy thì worker gửi tự động; nếu dịch vụ ngừng thì dữ liệu vẫn còn, hàng đợi báo lỗi và tự thử lại. Có thể bấm đồng bộ sau. JSON xuất thủ công vẫn giữ cấu trúc nguồn để bàn giao/đối chiếu; không cần xuất file mới để mỗi thay đổi có hiệu lực trong RAG.

## 3. API backend đã sẵn sàng cho giai đoạn mobile

`POST /api/v1/admin/assistant/query` yêu cầu đăng nhập admin và CSRF khi dùng cookie. Nội dung ví dụ:

```json
{
  "question": "Đăng ký kết hôn cần chuẩn bị những giấy tờ gì?",
  "procedureId": 42,
  "history": []
}
```

`procedureId` là ID số của database; bỏ trường này để tìm toàn danh mục đang áp dụng. Nó khác mã như `1.000894`. `history` tối đa 6 lượt, gồm `role`, `content`, `sources` là danh sách mã thủ tục. Phản hồi nằm trong `data`:

```json
{
  "answer": "Tóm tắt các mục hồ sơ trong dữ liệu nguồn…",
  "sourceCodes": ["1.000894"],
  "answerStatus": "answered",
  "latencyMs": 100,
  "model": "tthc-v3:q8",
  "assistant": {
    "state": "answered",
    "flow": "source_dossier_overview",
    "answerScope": "overview",
    "detailsHint": "Mở Xem chi tiết để đọc dữ liệu đầy đủ của thủ tục.",
    "procedures": [{
      "id": 42,
      "code": "1.000894",
      "name": "Thủ tục đăng ký kết hôn",
      "version": 3,
      "detailUrl": "/api/v1/procedures/42"
    }],
    "options": [],
    "related": [],
    "forms": []
  }
}
```

Đây là ví dụ cấu trúc, không phải số đo hay ID cố định. `detailUrl` là đường dẫn tương đối trên backend. `version` trong liên kết là phiên bản chi tiết hiện đang áp dụng. `options` là lựa chọn cần người dùng xác định; `related` là thủ tục tham khảo; chúng dùng cùng cấu trúc liên kết. `forms` gồm `name`, `url`; chỉ giữ URL HTTP/HTTPS có host.

API người dùng vẫn dùng Bearer token và các đường dẫn đã có:

| API | Công dụng |
| --- | --- |
| `POST /api/v1/conversations` | Tạo hội thoại; có thể chọn `procedureId` |
| `POST /api/v1/conversations/{id}/messages` | Gửi `{"content":"Cần giấy tờ gì?"}`; lấy `data.reply` |
| `GET /api/v1/conversations/{id}/messages` | Đọc lịch sử, mỗi tin assistant có thêm trường `assistant` như trên |
| `GET /api/v1/procedures/{id}` | Lấy chi tiết đầy đủ từ database |
| `POST /api/v1/admin/rag/sync-all` | Xếp hàng đồng bộ toàn danh mục, không chờ lập chỉ mục xong |

Các trường cũ `content`, `sourceCodes`, `answerStatus` của tin nhắn được giữ. Metadata bổ sung lưu ở cột JSON `tin_nhan.tham_so` đã tồn tại, không cần migration mới cho phần này. Lịch sử cũ chưa có metadata vẫn đọc được. Nếu thủ tục đã sửa, lịch sử nhắc đối chiếu nội dung mới; nếu đã ngừng, giữ văn bản cũ nhưng ẩn liên kết chi tiết và biểu mẫu.

## 4. Kiểm chứng và giới hạn

Kết quả mới của luồng này nằm trong [báo cáo kiểm tra toàn luồng](/home/thawn/worksapce/DVC/docs/assistant-stack-verification-20261130.md). Các phép đo trước khi bổ sung bản tóm tắt nằm riêng trong [đánh giá AI v3 ban đầu](/home/thawn/worksapce/DVC/docs/ai-v3-evaluation-20261130.md).

Luồng hiện dùng HTTP chờ kết quả, một tiến trình AI sở hữu chỉ mục; chưa có cơ chế job/polling cho câu hỏi, chưa kiểm thử tải nhiều người. Timeout 900 giây hỗ trợ CPU nhưng không làm giảm thời gian sinh. Không suy ra độ chính xác chung từ vài ca thử; cần tiếp tục bổ sung câu hỏi giữ riêng và đọc đối chiếu nguồn. Mobile cần được nối API, hiển thị lựa chọn/thẻ chi tiết và chỉnh thời gian chờ ở giai đoạn sau.
