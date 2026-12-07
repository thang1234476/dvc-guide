# Tích hợp runtime v3 với AI-service

AI-service dùng model `tthc-v3:q8` trong Ollama và runtime xuất `tthc-v3.2`. Python chỉ nạp tokenizer/renderer/guard, cùng các model embedding và reranker; không nạp thêm trọng số model sinh văn bản.

## Khởi động trên laptop hiện tại

```bash
cd /home/thawn/worksapce/DVC/ai-service
bash scripts/run-ai-v3.sh
```

Script đọc cấu hình trong `~/.config/tthc/env.sh` và `dvc-keys.env`, sau đó đặt lại `TTHC_ROOT` về AI-service. Khóa không được in ra. Mặc định chạy một worker ở `127.0.0.1:8000`, timeout Ollama 900 giây, context 8192 và giới hạn sinh 900 token. Các giá trị này phục vụ CPU, không phải cam kết mỗi câu trả lời xong trong 900 giây.

Các biến `DVC_AI_PORT`, `DVC_AI_HOST`, `DVC_AI_PYTHON`, `DVC_AI_THREADS`, `DVC_AI_TIMEOUT_SECONDS`, `DVC_V3_MODEL` cho phép đổi cấu hình chạy. Dùng môi trường Python CPU hiện có; môi trường mới tham khảo `requirements-v3.txt` và kiểm tra lại phiên bản cài đặt thực tế.

Ollama phải đang chạy và đã nhập model. Runtime mặc định nằm tại `/home/thawn/AI-Storage/runtime/tthc-v3/runtime_assets`, có thể đổi bằng `TTHC_RUNTIME_ASSETS`. Khi khởi động, loader xác minh hash các tài sản và template, đồng thời kiểm tra model tag. Không dùng installer tham khảo để ghi đè toàn bộ AI-service.

Nếu chưa có đủ cache, có thể chuẩn bị trước bằng `/home/thawn/tthc/venv/bin/python scripts/prepare-rag-cache.py --threads 8`, rồi chạy API với số luồng thấp hơn. Script chỉ dựng cache của dữ liệu/snapshot hiện có, không sửa `clean.json` hoặc database. Không chạy đồng thời script và API ghi cùng cache. Lần đầu trên CPU có thể mất nhiều phút; lần sau tái sử dụng đoạn có hash khớp.

## Các luồng được giữ và bổ sung

- Giữ endpoint `/api/v1/rag/query`, `/api/v1/rag/procedures/{id}`, khóa `X-API-Key`, danh mục phiên bản được backend cho phép, hàng đợi SQL và snapshot hiện tại.
- Giữ FAISS, BM25, RRF, BGE-M3, BGE reranker, cách chia đoạn và ngưỡng đã cấu hình.
- Với v3, request `sources` từ backend được kiểm tra với dữ liệu hiện tại rồi dùng renderer v3; không dùng lại prompt JSON cũ cho model v3. Nguồn có phiên bản sai hoặc chưa đồng bộ trả 409.
- Câu hỏi tiếp chỉ ghim nguồn khi lượt assistant gần nhất cung cấp một mã hợp lệ. Một thủ tục được chọn nhưng không còn trong phạm vi nguồn không tự chuyển sang thủ tục khác.
- Câu hỏi hẹp có thể nhận trích đoạn nguồn nguyên vẹn: giấy tờ tùy thân và ngoại lệ, giấy tờ nhận kết quả, thời hạn có điều kiện, bước nộp trực tuyến, mức phí đơn nhất và danh sách căn cứ pháp lý. Các nhánh này có `flow=source_*`, không được tính là đáp án do model sinh.
- Các câu khác dùng renderer/tokenizer/guard v3. Guard loại câu hỏi khỏi ngữ cảnh kiểm chứng. Số lượng giấy tờ chưa rõ chỉ bị bỏ khỏi bản sao dùng để render, không biến thành số 0 trong dữ liệu gốc.
- Khi tóm tắt quy trình bỏ đoạn xác nhận trực tuyến quan trọng, API bổ sung các đoạn lưu ý quan trọng còn thiếu trích từ nguồn vào bản tóm tắt; flow ghi nhận fallback.
- Ollama `done_reason=length` trả 503 với thông báo đáp án bị cắt, không giả thành “không có thông tin”. Vượt ngân sách ngữ cảnh trả 422 và yêu cầu hỏi cụ thể hơn.

## Đo thời gian và xem ngữ cảnh

Mỗi yêu cầu có request ID, thời gian chờ, tổng thời gian, ứng viên/điểm truy xuất, nguồn đã dùng, thời gian sinh và thống kê token khi có gọi Ollama. Log mặc định là `logs/requests.jsonl`; đổi thư mục bằng `TTHC_LOG_DIR`.

Chỉ bật `TTHC_TRACE_CONTEXT=1` khi cần kiểm thử có kiểm soát: log sẽ chứa prompt, đáp án gốc và ngữ cảnh kiểm chứng. Không bật tùy tiện với dữ liệu riêng của người dùng; không đưa khóa vào log. Chế độ thông thường không ghi các phần ngữ cảnh/đáp án chi tiết này.

## Kiểm thử thật trong môi trường riêng

`scripts/evaluate-v3.py` gọi API HTTP tuần tự và ghi kết quả ngay sau từng ca. Nó đọc `TTHC_API_KEYS` từ môi trường, không nhận khóa trên dòng lệnh.

```bash
cd /home/thawn/worksapce/DVC/ai-service
# Trước đó chạy một instance riêng và nạp khóa vào môi trường.
python scripts/evaluate-v3.py --url http://127.0.0.1:8011 \
  --out /tmp/dvc-v3-evaluation/results \
  --trace /tmp/dvc-v3-evaluation/logs/requests.jsonl
```

Chỉ thêm `--isolated-sync` khi instance dùng `TTHC_RUNTIME` và cache riêng: tùy chọn này gửi sự kiện thêm/sửa/gỡ nguồn thử. Nó không kết nối MySQL và không thay thế kiểm thử admin → backend → AI. Không chạy tùy chọn đó vào catalog đang phục vụ người dùng.

Đánh giá phải tách câu có/không chọn sẵn mã, nhánh trích nguồn và nhánh gọi model, thời gian khởi động/lập chỉ mục và thời gian từng truy vấn. Kiểm tra từ khóa chỉ là tín hiệu hồi quy, cần đọc câu trả lời và đối chiếu nguồn. Một bộ câu hỏi nhỏ không đủ suy ra độ chính xác chung hoặc khả năng chịu tải.

`top_score=1.0` khi đã chọn sẵn thủ tục là giá trị đánh dấu định tuyến trong code, không phải xác suất model trả lời đúng. Các ca hồi quy đã biết cũng có thể thuộc tập train; cần tách chúng khỏi ca giữ riêng trong manifest khi trình bày kết quả.

## Giới hạn tích hợp cần theo dõi

Backend mặc định chờ AI 900 giây, và lịch sử đã truyền `sources` để theo dõi thủ tục ở câu hỏi tiếp. Cấu hình `.env` riêng vẫn có thể ghi đè mặc định; cần kiểm tra `AI_SERVICE_TIMEOUT_SECONDS`. Flutter đã nối API chat; thời gian chờ nhận riêng cho chat mặc định 930 giây, API thường vẫn 30 giây. Xem [kết nối mobile](../modules/mobile-ai-integration.md).

Backend/admin đã có luồng thử trợ lý, mã/ID và liên kết chi tiết từ database, cùng nút đồng bộ toàn bộ danh mục. Xem [hướng dẫn luồng hỏi đáp và chi tiết](../modules/assistant-answer-details.md). Việc tăng timeout không làm model chạy nhanh hơn; luồng hiện tại vẫn là HTTP đồng bộ.

Chỉ mục/snapshot hiện thuộc một tiến trình. Không tăng số worker mà chưa thiết kế cơ chế đồng bộ bộ nhớ. Chỉnh dữ liệu thủ tục không cần train lại model khi truy xuất dùng đúng phiên bản đã đồng bộ.

Kết quả đo ngày 30/11/2026 nằm trong [báo cáo đánh giá](../archive/2026-11-30/ai-v3-evaluation-20261130.md).

## Tối ưu ngày 06/12/2026

Đã bổ sung định tuyến tên/mã chính xác, hỏi chọn nguồn khi mơ hồ, cache theo snapshot/phạm vi nguồn, cửa sổ sinh theo ngân sách token và mã lỗi đáp án chưa hoàn tất. Xem [cơ chế và kết quả kiểm thử](../reports/ai-optimization-20261206.md). Các số đo ngày 30/11 được giữ như kết quả lịch sử.
