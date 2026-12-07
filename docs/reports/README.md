# Báo cáo kiểm thử DVC Guide

Tổng hợp các kết quả đã lưu đến ngày 07/12/2026. Đây là mục lục bằng chứng kiểm thử, không phải lần chạy test mới trong đợt dọn tài liệu.

## Kết quả gần nhất theo thành phần

| Thành phần | Kết quả đã ghi nhận | Bằng chứng |
| --- | --- | --- |
| Backend | 72 test, không lỗi | [Kiểm tra toàn dự án 07/12](data/project-audit-20261207.json) |
| AI-service | 70 test đạt; dùng mô phỏng cho embedding/Ollama trong bộ test tự động | [Kiểm tra toàn dự án 07/12](data/project-audit-20261207.json) |
| React admin | 8 test đạt và build thành công | [Kiểm tra toàn dự án 07/12](data/project-audit-20261207.json) |
| Flutter sau sửa | 144 test đạt, 0 lỗi, 1 test HTTP thật bỏ qua; analyze không có vấn đề | [Kiểm thử hồi quy mobile sau sửa 07/12](data/mobile-regression-fixes-20261207.json) |
| Android | Build APK release thành công; chưa thử trên điện thoại thật trong đợt này | [Kiểm thử hồi quy mobile sau sửa 07/12](data/mobile-regression-fixes-20261207.json) |

Báo cáo kiểm tra toàn dự án ban đầu còn 18 lỗi mobile; dùng báo cáo sau sửa để xem trạng thái của nhóm lỗi đó. Không sửa số liệu cũ để biến một lần chạy trước thành kết quả mới.

Đợt kiểm tra trực tiếp đã có một luồng Flutter repository → Spring Boot/H2 tạm → RAG thật, cùng một câu gọi model thật. Bộ test tự động và các ca trực tiếp có phạm vi khác nhau; các số liệu này chưa đủ suy ra độ chính xác chung hoặc khả năng chịu tải nhiều người.

## Giới hạn còn ghi nhận

- Chưa xác nhận thao tác cuối cùng trên điện thoại Android thật; một ca HTTP phụ thuộc môi trường được chủ động bỏ qua trong lần chạy toàn bộ mobile sau sửa.
- Tìm nơi tiếp nhận hiện chỉ dùng database, chưa tích hợp API AI tra địa chỉ bên ngoài. Trong đợt audit, 198 thủ tục đang áp dụng chưa có cơ quan/địa chỉ được liên kết để trả danh sách nơi tiếp nhận.
- Backend đang chạy lúc audit chưa có API nơi tiếp nhận mới; cần khởi động lại bản code mới trước khi thử chức năng đó. Đây là ghi nhận tại thời điểm audit, không phải phép kiểm tra trạng thái dịch vụ hiện tại.
- Flutter web chưa được cấu hình và iOS chưa được build trên môi trường Linux. React admin là ứng dụng web riêng đã build thành công.
- Địa chỉ LAN và đường dẫn APK/log trong JSON là thông tin của môi trường lúc đo; file `/tmp/` và artifact build có thể không còn khi chạy trên máy khác.

## Danh mục báo cáo gần đây

| Mốc | Nội dung | Tài liệu/kết quả |
| --- | --- | --- |
| 07/12 | Sửa 18 lỗi kiểm thử mobile và build APK | [JSON hồi quy](data/mobile-regression-fixes-20261207.json) |
| 07/12 | Kiểm tra toàn bộ dự án, có lỗi nền và giới hạn triển khai | [JSON audit gốc](data/project-audit-20261207.json) |
| 07/12 | Tìm nơi tiếp nhận từ database | [Phạm vi chức năng](../modules/receiving-address-lookup.md), [JSON](data/receiving-address-20261207.json) |
| 07/12 | Bổ sung cơ quan thực hiện từ database vào thẻ nguồn | [Luồng hiển thị](../modules/assistant-answer-details.md), [JSON](data/assistant-agency-20261207.json) |
| 06/12 | Nối hội thoại AI trên mobile | [Hướng dẫn tích hợp](../modules/mobile-ai-integration.md), [JSON lúc tích hợp](data/mobile-ai-20261206.json) |
| 06/12 | Tối ưu định tuyến, cache và sinh câu trả lời | [Báo cáo tối ưu](ai-optimization-20261206.md), [JSON](data/ai-optimization-20261206.json) |

## Kết quả lịch sử

- [Đánh giá AI v3 ngày 30/11](../archive/2026-11-30/ai-v3-evaluation-20261130.md): môi trường, prompt, đáp án, độ trễ và các ca chưa đạt; dữ liệu JSON/XML nằm cùng thư mục con `data/`.
- [Kiểm tra toàn luồng ngày 30/11](../archive/2026-11-30/assistant-stack-verification-20261130.md): hợp đồng hỏi đáp và đồng bộ tại phiên bản lúc đó.

Khi dùng cho báo cáo đồ án, nêu ngày đo, cấu hình, loại kiểm thử mô phỏng/thật và giới hạn tương ứng. Các báo cáo lịch sử không thay thế kết quả kiểm chứng của bản bàn giao.
