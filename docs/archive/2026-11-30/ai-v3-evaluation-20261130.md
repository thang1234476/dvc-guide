# Kết quả tích hợp và đánh giá AI-service v3 ngày 30/11/2026

> Báo cáo lịch sử tại ngày 30/11/2026. Giữ nguyên số liệu theo phiên bản lúc đo; không dùng làm kết luận cho mã nguồn hiện tại. Xem [kết quả kiểm thử mới hơn](../../reports/README.md).

## Kết luận

Đã ghép model `tthc-v3:q8` với runtime `tthc-v3.2` vào API/RAG hiện có. API dùng đúng dữ liệu nguồn trong các ca hồi quy đã đối chiếu, giữ được đồng bộ theo phiên bản và phân biệt đáp án chưa hoàn chỉnh với thiếu thông tin. **Chưa đáp ứng toàn bộ yêu cầu để demo ứng dụng một cách trơn tru:** câu hỏi toàn bộ giấy tờ vẫn bị cắt, bản model tóm tắt quy trình còn bỏ nhánh, và nhiều câu vượt timeout backend/mobile.

Các kết quả là đối chiếu với `clean.json` hiện có, không phải xác minh hiệu lực pháp luật hay chứng nhận độ chính xác trên mọi câu hỏi.

## Phạm vi và môi trường

- CPU: AMD Ryzen 7 5825U, 16 luồng logic; RAM hệ điều hành báo khoảng 14,45 GiB. Đây là máy đang dùng chung với các ứng dụng khác.
- Ollama báo model 4.2B, GGUF Q8_0, chạy CPU (`size_vram=0`), context 8192, giới hạn sinh 900 token. `/api/ps` ghi kích thước model đang nạp khoảng 4,63 GiB; đây không phải số đo RSS toàn hệ thống.
- AI-service chính được thử ở cổng 8011 với 2 luồng tính toán, một worker. Lượt so sánh ở cổng 8012 dùng 8 luồng, vẫn một worker.
- Truy xuất thật: BGE-M3 + FAISS + BM25 + RRF + BGE reranker, 198 thủ tục và 3.194 đoạn. Giữ ngưỡng TAU `0.8602992594242096`, model truy xuất và cách chia đoạn.
- Model thật chạy trong Ollama; embedding/reranker thật chạy ở AI-service. 52 test tự động dùng các thành phần mô phỏng và tokenizer nhỏ để kiểm tra logic, được tách khỏi kết quả model thật.
- Các yêu cầu HTTP dùng khóa nội bộ hiện có. Snapshot/cache/log kiểm thử nằm riêng trong `/tmp/dvc-v3-evaluation`. Không kết nối MySQL để sửa hoặc xóa thủ tục thật.
- File nguồn trước/sau cùng SHA-256 `46405fb015c713e583cebffab9a34b264f54c23ff2886b1687ba27c51a48ef44`. Cache hợp lệ của dữ liệu gốc đã được giữ lại để tránh tính lại 1.415 đoạn mới khi chạy tiếp.

Phiên bản Python thực nghiệm là 3.12.3; torch 2.15.0+cpu, transformers 5.23.0, sentence-transformers 6.3.0, faiss-cpu 1.16.0, NumPy 2.5.5, underthesea 9.5.0, FastAPI 0.163.1, httpx 0.28.1. Đây là phiên bản của môi trường đang chạy, có thể khác các pin cũ trong requirements. Không thay toàn bộ môi trường huấn luyện để thực hiện đợt thử này; công cụ pytest được cài riêng ở /tmp.

## Các thay đổi đã triển khai

1. Nạp renderer/tokenizer/guard v3, xác minh hash 8 file theo manifest và kiểm tra model tag. Các tài sản huấn luyện xuất ra không bị sửa.
2. Giữ API hỏi đáp, API đồng bộ, trường nguồn/phiên bản, lọc allowed_procedures và cơ chế snapshot hiện có; không thay bằng một catalog quản lý thủ tục khác.
3. Với model v3, request sources từ backend được đối chiếu với bản canonical đúng phiên bản rồi dùng renderer v3, thay cho prompt JSON cũ.
4. Trích nguyên hàng/đoạn cho các câu hỏi hẹp về tùy thân, giấy tờ nhận kết quả, thời hạn có điều kiện, nộp trực tuyến, mức phí đơn nhất và căn cứ pháp lý. Không hardcode nội dung nghiệp vụ theo mã thủ tục.
5. Kiểm tra phần quy trình bị bỏ sót và dùng quy trình đầy đủ trong nguồn khi cần. Việc bổ sung căn cứ pháp lý là nhánh trích nguồn; không sửa system prompt/renderer sinh của model đã train.
6. Guard chỉ đối chiếu bằng chứng nguồn, không lấy số trong câu hỏi/lịch sử để hợp thức hóa đáp án. Giữ đúng giá trị chưa rõ của dữ liệu gốc.
7. `done_reason=length` trở thành HTTP 503 với thông báo bị cắt; context vượt ngân sách trả 422. Không biến hai tình huống này thành câu “không có thông tin”.
8. Giữ nguồn cho câu hỏi tiếp và không tự chuyển một mã đã bị gỡ sang thủ tục khác.
9. Bổ sung trace theo request: ứng viên/điểm, mã nguồn, thời gian truy xuất/sinh, token và ngữ cảnh thực tế khi bật chế độ đánh giá.

## Kết quả chức năng qua HTTP thật

Bộ chính có **24 yêu cầu hỏi đáp: 23 HTTP 200 và 1 HTTP 503 do đáp án bị cắt**. Trong 23 phản hồi 200 có 19 phản hồi trả lời và 4 phản hồi không trả lời do thiếu nguồn, nguồn bị gỡ hoặc dữ liệu chưa đủ. Có 9 lần gọi Ollama thật. Không diễn giải 23/24 thành “độ chính xác AI 95,8%”.

| Ca thử | HTTP | Flow | Thời gian HTTP (giây) | Có gọi model |
|---|---:|---|---:|---|
| Giấy tờ tùy thân, có chọn thủ tục | 200 | `source_identity` | 0.030 | Không |
| Quy trình, có chọn thủ tục | 200 | `source_workflow_fallback` | 90.516 | Có |
| Tổng thời hạn chưa rõ đơn vị | 200 | `model` | 24.253 | Có |
| Giấy tờ khi nhận kết quả | 200 | `source_receipt` | 0.015 | Không |
| Thời hạn và trường hợp phải xác minh | 200 | `source_deadline` | 0.014 | Không |
| Giai đoạn người dân nộp trực tuyến | 200 | `source_online_submission` | 0.020 | Không |
| Xin link biểu mẫu | 200 | `form` | 0.005 | Không |
| Kết quả đăng ký kết hôn | 200 | `answered` | 6.229 | Có |
| Giấy tờ tùy thân, RAG tự tìm | 200 | `source_identity` | 54.739 | Không |
| Quy trình, RAG tự tìm | 200 | `source_workflow_fallback` | 159.826 | Có |
| Nuôi con nuôi, RAG tự tìm | 200 | `source_deadline` | 80.832 | Có |
| Kết quả cấp GPLX — thuộc split test | 200 | `answered` | 5.430 | Có |
| Kết quả thẻ tạm trú — thuộc split test | 200 | `answered` | 9.370 | Có |
| Căn cứ pháp lý trong nguồn | 200 | `source_legal` | 0.022 | Không |
| Hỏi toàn bộ giấy tờ | 503 | `OllamaOutputIncomplete` | 226.218 | Có |
| Câu hỏi ngoài phạm vi dữ liệu | 200 | `gate` | 35.262 | Không |
| Hỏi tiếp theo nguồn lượt trước | 200 | `source_identity` | 0.018 | Không |
| Danh mục được phép rỗng | 200 | `gate` | 0.002 | Không |
| Phí mới nhập: 137000 VND | 200 | `source_fee` | 0.005 | Không |
| Giữ phí sau sự kiện cùng version sai nội dung | 200 | `source_fee` | 0.007 | Không |
| Phí sau cập nhật: 249000 VND | 200 | `source_fee` | 0.008 | Không |
| Model trả phí mới và hình thức nộp | 200 | `answered` | 8.844 | Có |
| Request sources theo hợp đồng backend | 200 | `source_fee` | 0.005 | Không |
| Nguồn đã gỡ khỏi RAG | 200 | `excluded` | 0.002 | Không |

### Nội dung đã đối chiếu

- **Tùy thân:** giữ nguyên bốn mục gồm giấy tờ, tra cứu dữ liệu theo thông tin định danh, trường hợp không khai thác được và trường hợp thông tin trực tuyến đã điền thì không phải tải lên; không lan sang toàn bộ hồ sơ.
- **Quy trình:** raw model vẫn bỏ nhánh người yêu cầu kiểm tra và xác nhận biểu mẫu điện tử, tối đa một ngày. API phát hiện thiếu và trả nguyên quy trình trong nguồn, gồm nhánh này và việc hai bên ký nhận. Kết quả cuối tốt hơn nhờ lớp xử lý nguồn, không phải model đã được train lại.
- **Nhận thẻ:** lấy đúng giấy hẹn/biên lai để đối chiếu khi nhận kết quả, không nhầm thành hồ sơ nộp ban đầu NA13/ảnh.
- **Nuôi con nuôi:** RAG tự chọn đúng mã `2.000540`; giữ 05 ngày làm việc, 10 ngày làm việc khi xác minh và cảnh báo tóm tắt ghi “5 ngày” chưa khớp phần trình tự.
- **Nộp online:** giữ giai đoạn người dân nhập thông tin/đính kèm, không thay bằng các bước cán bộ thẩm tra.
- **Biểu mẫu:** lấy URL trong dữ liệu hiện tại, không để model tự tạo link.
- **Hai ca thuộc split test:** câu hỏi kết quả giấy phép lái xe (`3.000346`) và thẻ tạm trú (`1.003358`) trả đúng tên kết quả và nguồn. Chúng đều được chọn sẵn thủ tục; hai ca không đủ chứng minh khả năng tổng quát hóa trên toàn tập test.
- **Căn cứ pháp lý:** liệt kê từ dữ liệu và nêu chưa xác minh hiệu lực; không dùng để khẳng định văn bản hiện còn áp dụng.
- **Không có thông tin:** tổng thời hạn thiếu đơn vị được từ chối suy đoán; câu ngoài phạm vi và allowed_procedures rỗng không bị trả lời dựa trên kiến thức ngoài nguồn.
- **Hỏi tiếp:** nguồn lượt gần nhất được giữ ở API khi history có metadata sources. Backend hiện chỉ gửi role/content nên cần hoàn thiện việc truyền metadata nếu muốn chứng minh toàn luồng này.

### Ca chưa đạt về khả năng trả lời

Câu “Đăng ký kết hôn cần chuẩn bị toàn bộ những giấy tờ gì?” có **2.456 token đầu vào, 900 token đầu ra**, `done_reason=length`. Tổng thời gian HTTP **226,218 giây**; trong Ollama, prefill khoảng 39,981 giây và sinh khoảng 186,163 giây. API trả 503 với nội dung “Đáp án bị cắt do hết giới hạn sinh…”.

Đây là xử lý lỗi đúng, nhưng chưa hoàn thành nhu cầu hỏi toàn bộ hồ sơ. Không nên chỉ tăng giới hạn sinh rồi coi vấn đề đã xong: cần chọn/tổ chức ngữ cảnh theo nhóm giấy tờ, kiểm soát độ đầy đủ và có cách trình bày hoặc trích nguồn phù hợp cho câu hỏi rộng. Đợt này chưa sửa model hoặc train lại để che đi hạn chế đó.

## Hiệu năng

- Chuẩn bị 1.415 vector còn thiếu trên 8 luồng mất **838,45 giây, khoảng 14 phút**, tạo đủ 3.194 đoạn. Đây không phải dựng toàn bộ vector từ cache trống. Một lượt 2 luồng trước đó đã dừng sau khoảng 1.499,61 giây và không được dùng để suy ra thời gian hoàn tất hay mức tăng tốc.
- Khởi động API với cache đã đủ mất khoảng **10,03 giây**. Cần giữ cache và chuẩn bị trước khi demo.
- Nhánh trích nguồn khi đã chọn thủ tục thường ở khoảng **0,002–0,030 giây** trong bộ thử. Đây là thời gian xử lý của ứng dụng, không phải tốc độ sinh của model 4B.
- Câu quy trình có chọn mã: **90,516 giây**, gồm Ollama load 8,620 giây, prefill 37,531 giây, sinh 44,063 giây cho 218 token.
- Câu quy trình không chọn mã: **159,826 giây**, gồm truy xuất 50,427 giây và gọi model 109,371 giây. Prompt chứa hai ứng viên nên tăng từ 1.938 lên 3.694 token.
- Câu tùy thân không chọn mã: **54,739 giây**, trong đó truy xuất 54,718 giây. RAG xếp `1.000894` đầu tiên với điểm khoảng 0,98878.
- Ba câu hỏi kết quả có chọn mã, dùng model sinh, mất khoảng **5,430–9,370 giây**.
- Trong 9 lượt gọi model, số token prompt do runtime đếm khớp số Ollama báo ở từng lượt. Điều này hỗ trợ kiểm tra tích hợp, không tự chứng minh đáp án đầy đủ.
- RSS lớn nhất ghi nhận ở riêng tiến trình AI-service khoảng **3.588 MiB, tương đương 3,50 GiB**; chưa bao gồm tiến trình Ollama, database, trình duyệt và ứng dụng khác. Có quan sát swap hệ thống gần 4 GiB/4 GiB; trước phép thử máy đã dùng khoảng 3 GiB swap. Không coi đây là phép đo RAM tối thiểu độc lập.

### So sánh số luồng cho một truy vấn

Cùng câu hỏi tùy thân không chọn mã: **2 luồng 54.739 giây → 8 luồng 26.516 giây**. Cả hai chọn `1.000894` và dùng `source_identity`. Đây là một phép đo mỗi cấu hình trên máy đang sử dụng chung, chưa phải benchmark lặp hay kết luận cho mọi câu hỏi. Không thay model, ngưỡng hoặc cách chia đoạn để có kết quả này.

Backend mặc định timeout 55 giây, Flutter receive timeout 30 giây. Nhiều ca trong bộ thử vượt các mốc này. Ngay mức 26,516 giây của một ca 8 luồng cũng gần 30 giây, không có bảo đảm mọi lần đều kịp. Tăng timeout giúp tránh ngắt sớm nhưng không làm suy luận nhanh hơn. Với câu hỏi dài, cần cân nhắc xử lý nền/polling hoặc luồng phản hồi từng phần và tối ưu ngữ cảnh/truy xuất trước khi demo toàn luồng.

Không dùng median chung 0,022 giây trong JSON làm tốc độ model: thống kê đó trộn nhiều nhánh rất nhanh với vài nhánh gọi model lâu. Bộ này chạy tuần tự, không đo tải đồng thời hay p95 đáng tin cậy.

## Đồng bộ dữ liệu thật qua API, với catalog kiểm thử riêng

Các số tiền dưới đây là dữ liệu tổng hợp, không phải mức phí pháp lý thật.

| Thao tác | Kết quả |
|---|---|
| Thêm nguồn thử version 1, phí 137000 VND | Tạo chỉ mục và trả đúng phí |
| Gửi lặp đúng version/nội dung | Không áp dụng lần nữa |
| Cùng version 1 nhưng đổi phí thành 999000 | HTTP 409, phí cũ 137000 được giữ |
| Cập nhật version 2, phí 249000 | Nguồn trả đúng 249000 |
| Hỏi đồng thời phí và hình thức nộp | Model thật trả “Nộp trực tiếp: 249000 VND”, khoảng 8,844 giây |
| Gửi sources theo cấu trúc backend, có version 2 và content cũ 9 VND | Dùng dữ liệu canonical 249000 và trả đúng source_versions |
| Gỡ nguồn ở version 3 | Loại khỏi chỉ mục; câu hỏi chọn nguồn trả excluded |
| Gửi lại sự kiện version 2 | Không hồi sinh nguồn |
| Khởi động lại rồi gửi lại version 2 và hỏi | Vẫn giữ version 3 đã gỡ, applied=false, không có nguồn trả lời |

Đã kiểm chứng đường **API đồng bộ → snapshot/index → câu hỏi → Ollama/nhánh nguồn → API trả lời**. Chưa chạy admin-web → Spring Boot → MySQL trên dữ liệu thật trong đợt này. Cơ chế outbox phía backend được giữ nguyên; không tạo hệ quản lý thủ tục chính thứ hai.

## Kiểm thử tự động và giới hạn đánh giá

**52/52 test qua** trên mã sau tích hợp, gồm 11 test cũ và các hồi quy v3. Test tự động kiểm tra hash, prompt/budget, nguồn không được phép, số liệu không có trong nguồn, câu hỏi nhiều ý, callback hội thoại, bản ghi gỡ, lỗi Ollama và dữ liệu lồng. Embedding/reranker/Ollama trong bộ test được thay thế; kết quả này độc lập với 24 yêu cầu HTTP dùng model thật ở trên.

Các mã hồi quy được cung cấp phần lớn nằm trong split train. Hai câu thuộc split test đã bổ sung chỉ kiểm tra kết quả đầu ra với thủ tục chọn sẵn. Chưa có đánh giá mù đầy đủ 19 thủ tục split test, bộ câu hỏi lớn, khảo sát người dùng, kiểm thử tải, benchmark lặp hoặc kết quả end-to-end trên Flutter. Không đưa ra một tỷ lệ accuracy chung từ bộ này.

## Chạy lại và sử dụng

```bash
cd /home/thawn/worksapce/DVC/ai-service
# Mặc định API dùng 2 luồng, một worker, cổng 8000.
bash scripts/run-ai-v3.sh

# Cấu hình 8 luồng đã được thử với một câu truy xuất:
DVC_AI_THREADS=8 bash scripts/run-ai-v3.sh
```

Các instance đánh giá 8011/8012 đã được dừng sau khi đo; Ollama có sẵn của người dùng không bị dừng. Chưa tự đổi timeout hoặc nối lại repository chat Flutter. Cần kiểm tra khóa AI-service trùng với backend, đồng bộ đủ phiên bản thủ tục từ backend và hoàn thiện phần chat mobile trước khi coi ứng dụng đã chạy end-to-end.

Ưu tiên tiếp theo theo bằng chứng thực nghiệm: giải quyết câu hỏi toàn bộ hồ sơ; giảm ngữ cảnh dư và thời gian truy xuất; kiểm tra nhánh quan trọng của các loại quy trình khác; thống nhất cơ chế chờ phản hồi trên backend/mobile; mở rộng đánh giá ngoài các ca train. Chưa có căn cứ cần train lại ngay chỉ để sửa các lỗi tích hợp này.

## Tài liệu và bằng chứng

- [Kết quả HTTP đầy đủ, prompt, đáp án gốc, đáp án cuối và số đo](data/ai-v3-20261130.json).
- [Lượt so sánh 8 luồng](data/ai-v3-threads8-20261130.json).
- [JUnit 52 test tự động](data/ai-v3-tests-20261130.xml).
- [Hướng dẫn tích hợp, cấu hình và script kiểm thử](../../technical/ai-v3-integration.md).

Các JSON có context/đáp án chi tiết của bộ thủ tục và dữ liệu thử, không chứa khóa truy cập. Trace chi tiết chỉ bật cho môi trường đánh giá; không bật tùy tiện với câu hỏi riêng của người dùng thật.
