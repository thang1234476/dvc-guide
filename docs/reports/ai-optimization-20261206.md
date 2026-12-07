# Tối ưu hỏi đáp và bộ nhớ AI — 06/12/2026

Đợt này thay đổi AI-service, xử lý lỗi tích hợp của Spring Boot và một liên kết trong trang thử AI của admin. Không sửa mobile, trọng số GGUF, tài sản runtime v3 xuất cùng model, cách chia đoạn đã huấn luyện, ngưỡng TAU hoặc cấu hình RAM/swap của hệ điều hành.

## 1. Vấn đề đã xác minh

Câu `tôi muốn đăng ký kết hôn thì cần những gì?` trước đây đi qua truy xuất khoảng 56–58 giây, gửi hai thủ tục với 6.691 token vào model. Hai lượt sinh đều chạm 900 token và nhận `done_reason=length`; API trả 503 để không cung cấp đáp án bị cắt. Tổng thời gian AI-service lần lượt khoảng 420 và 232 giây.

Đây là giới hạn sinh của một yêu cầu, không phải hết hạn mức token của Ollama. Các lượt thành công trước đó chưa đủ chứng minh mọi câu hỏi thực tế ổn định.

## 2. Các thay đổi

### Chọn nguồn trước khi sinh

- Tìm mã hoặc tên thủ tục đầy đủ ngay trong catalog đã được backend cho phép. Khi xác định duy nhất, bỏ qua embedding/reranker cho lượt đó.
- Không dùng tên một phần để chọn nhanh. Các từ chỉ chủ đề như “điều kiện”, “hồ sơ” không tự được hiểu là lựa chọn một thủ tục đặc biệt.
- Nếu câu có trường hợp như người nước ngoài, biên giới hoặc trẻ em mà tên được khớp chưa thể hiện trường hợp ấy, quay lại truy xuất để phân biệt.
- Tên trùng, yêu cầu mâu thuẫn giữa mã và tên, hoặc các ứng viên đạt TAU có điểm quá gần nhau sẽ nhận `need_choice` trước khi gọi model. Khoảng cách điểm ban đầu là 0,03, giới hạn 6 lựa chọn; đây là chính sách chọn nguồn, không phải xác suất trả lời đúng.
- Câu thông thường đưa một nguồn đã chọn vào model. Câu so sánh vẫn được phép dùng nhiều nguồn trong giới hạn hiện có.

### Trả lời đúng phần được hỏi

- Cách hỏi “cần những gì” được nhận diện là yêu cầu tóm tắt hồ sơ khi không kèm chủ đề khác. Phản hồi ghi rõ bản tóm tắt và nhắc mở chi tiết.
- Yêu cầu liệt kê điều kiện chung có thể nhận nguyên trường điều kiện từ nguồn. Không dùng nhánh này để tự phán quyết điều kiện cá nhân.
- Câu hỏi kết quả có dữ liệu kết quả rõ ràng sẽ không gửi thêm toàn bộ hồ sơ và trình tự vào model. Câu hỏi nhiều nội dung vẫn giữ các nhóm dữ liệu được hỏi.
- Các trích đoạn vẫn qua guard v3. Không sửa tài sản xuất từ quá trình train và không biến thiếu dữ liệu thành thông tin chắc chắn.

### Bộ nhớ sinh và cache

Ngữ cảnh tối đa vẫn mặc định 8.192 token; giới hạn sinh vẫn 900. Mỗi lượt gọi model dùng số token do chính tokenizer/template v3 tính, cộng ngân sách sinh và 128 token dự phòng để chọn dung lượng cửa sổ phù hợp. Ví dụ, hai ca sinh đã đo chỉ cần 2.048 token. Nguồn không bị cắt để ép vào cửa sổ nhỏ; nguồn dài được phép dùng cửa sổ lớn hơn, hoặc nhận lỗi ngân sách ngữ cảnh như trước.

Ollama có thể cần cấu hình lại runner khi cửa sổ thay đổi, nên đây không phải cam kết mọi câu đều nhanh hơn. Lợi ích chính là tránh cấp cửa sổ tối đa cho mọi câu ngắn.

Cache truy xuất giữ tối đa 64 cặp kết quả/điểm, không cache câu trả lời của model. Khóa gắn với phiên bản snapshot và phạm vi nguồn được cho phép. Sửa, thêm, gỡ nguồn hoặc đổi phạm vi sẽ không nhận lại kết quả cũ. Tên câu hỏi phải khớp để dùng lại cache.

Ngưỡng TAU và embedding/reranker giữ nguyên. Truy xuất biểu mẫu cũng phải vượt ngưỡng liên quan; không tìm đủ căn cứ thì hỏi lại.

Log được bổ sung thời gian embedding, tìm vector, BM25, reranker, trạng thái cache, cách chọn nguồn, fingerprint catalog và cửa sổ sinh. Khi bật trace đầy đủ vẫn cần dùng trong môi trường kiểm thử có kiểm soát.

### Lỗi và admin

- AI-service trả thêm `code=ANSWER_TOO_LONG` cho đáp án bị cắt, cùng HTTP 503 và trường `detail` hiện có.
- Ngữ cảnh quá lớn có `code=CONTEXT_TOO_LONG`, HTTP 422.
- Backend ánh xạ các mã đã biết thành lời hướng dẫn hỏi riêng nội dung/chọn thủ tục. Không đưa nội dung lỗi hạ tầng hoặc prompt riêng ra giao diện.
- Trang thử AI có liên kết **Xem chi tiết** ngay ở thủ tục đang hỏi, kể cả khi lượt hỏi lỗi.

Các trường phản hồi thành công, mã/ID nguồn và API đồng bộ hiện có được giữ.

## 3. Kết quả kiểm tra

- 70 kiểm thử AI-service đạt.
- 66 kiểm thử backend đạt, không lỗi/bỏ qua.
- Admin build thành công; 2 file kiểm thử helper đạt.
- 10 yêu cầu HTTP kiểm thử đạt; gồm câu hỏi trực tiếp, hỏi tiếp, nguồn bị loại, yêu cầu biểu mẫu và hai lượt sinh thật.
- Thêm 3 kiểm tra sửa nguồn, chặn phiên bản cũ và gỡ nguồn trên snapshot riêng đều đạt.

Môi trường đo: model thật `tthc-v3:q8`, runtime `tthc-v3.2`, CPU; BGE-M3/reranker thật với 2 luồng. Snapshot/cache riêng trên cổng 8011 chứa 198 thủ tục, kèm ID/phiên bản đã đồng bộ. Không ghi vào MySQL hoặc snapshot đang dùng của dự án.

| Ca thử | Cách xử lý | Thời gian HTTP |
| --- | --- | ---: |
| Câu từng lỗi: muốn đăng ký kết hôn, cần những gì | Khớp tên + tóm tắt nguồn | 45 ms |
| Lặp lại câu đó | Khớp tên + tóm tắt nguồn | 20 ms |
| Giấy tờ tùy thân đăng ký kết hôn | Trích nguồn, giữ ngoại lệ | 19 ms |
| Điều kiện đăng ký thường trú | Trích đầy đủ trường điều kiện | 22 ms |
| Hỏi tiếp giấy tờ tùy thân | Giữ mã của lượt trước | 20 ms |
| Tìm biểu mẫu bằng tên chưa đủ rõ, lần đầu | Truy xuất thật rồi hỏi lại | 53,360 giây |
| Lặp lại yêu cầu biểu mẫu | Cache truy xuất rồi hỏi lại | 11 ms |
| Kết quả đăng ký kết hôn | Model sinh, 540 token vào / 18 token ra | 21,490 giây |
| Phí và hình thức nộp đăng ký kết hôn | Model sinh, 811 token vào / 235 token ra | 62,364 giây |

Hai lượt sinh dùng cửa sổ 2.048 token và đều có `done_reason=stop`. Số token input tính bởi runtime khớp thống kê Ollama ở hai ca này.

Trong các mẫu bộ nhớ của đợt đo, RAM khả dụng thấp nhất khoảng 3.084 MiB, swap dùng cao nhất khoảng 144 MiB. Số đo phụ thuộc các ứng dụng nền và trạng thái model; không phải phép so sánh RAM trước/sau trong điều kiện giống hệt nhau, không chứng minh máy sẽ không đứng ở tải khác.

Câu trả lời nguồn rất nhanh không phải tốc độ sinh của model. Ca yêu cầu biểu mẫu kết thúc bằng hỏi lại, không được tính là đã tìm đúng file tải. Truy xuất lạnh và sinh trên CPU vẫn có thể chậm.

[Kết quả, phản hồi và thống kê chi tiết](data/ai-optimization-20261206.json).

## 4. Dùng phiên bản mới

Khởi động lại AI-service và backend để nạp code mới. Không cần train lại, nhập lại GGUF hoặc đồng bộ toàn bộ chỉ để nhận các thay đổi code này. Dữ liệu thủ tục vừa sửa vẫn đi qua hàng đợi đồng bộ như bình thường.

Trên máy hiện tại, giữ Ollama chạy một model và một yêu cầu đồng thời như hướng dẫn cài AI. Chạy AI-service:

```bash
cd /home/thawn/worksapce/DVC/ai-service
bash scripts/run-ai-v3.sh
```

Sau đó khởi động backend bằng `mvn spring-boot:run` trong thư mục `server`, và admin bằng `npm run dev` trong `admin-web`. Biến `AI_SERVICE_API_KEY` trong backend phải khớp khóa của AI-service.

Đợt này không tự giới hạn Gradle, không đóng tab hoặc IDE, không sửa swap. Khi demo, nên build mobile xong trước khi hỏi AI để tránh đỉnh bộ nhớ của build và suy luận xảy ra cùng lúc.

## 5. Tái kiểm tra

Unit tests cần pytest và pytest-asyncio cùng môi trường phụ thuộc của AI-service. Các fixture dùng tokenizer nhỏ, không nạp trọng số model sinh hay model truy xuất:

```bash
cd /home/thawn/worksapce/DVC/ai-service
python -m pytest tests -q
```

Script `scripts/evaluate-optimization.py` gọi tuần tự HTTP, đọc khóa từ `TTHC_API_KEYS` trong môi trường và ghi kết quả từng ca. Chuẩn bị một instance riêng với bản sao cache/snapshot trước khi chạy; xem [quy trình thử riêng](../technical/ai-v3-integration.md). Ví dụ:

```bash
python scripts/evaluate-optimization.py \
  --url http://127.0.0.1:8011 \
  --snapshot /tmp/dvc-opt-eval/rag-state.json \
  --trace /tmp/dvc-opt-eval/logs/requests.jsonl \
  --out /tmp/dvc-opt-eval/result.json \
  --with-model
```

Không bật `--with-model` nếu chỉ muốn kiểm tra các nhánh không sinh văn bản. Script có bước kiểm tra RAM trước lượt sinh, nhưng không thay thế việc giám sát bộ nhớ trong suốt quá trình chạy. `--only` cho phép chạy lại một số ca và cập nhật chúng trong báo cáo đã có.

## 6. Giới hạn nghiệm thu

Đây là một tập hồi quy nhỏ, gồm các câu đã biết và thử thay đổi nguồn. Chưa phải tập đánh giá độc lập để công bố tỷ lệ chính xác, chưa kiểm thử nhiều người hỏi đồng thời và chưa đo toàn luồng mobile mới. Cần tiếp tục bổ sung câu hỏi giữ riêng, trường hợp cá nhân/ngoại lệ và câu so sánh trước khi chốt chất lượng chung.

Chưa cần train lại chỉ vì đã tối ưu các phần này. Nếu nguồn đã đúng và đầy đủ nhưng model vẫn lặp lại lỗi diễn đạt hoặc bỏ điều kiện quan trọng, cần đánh giá model riêng ở giai đoạn tiếp theo.
