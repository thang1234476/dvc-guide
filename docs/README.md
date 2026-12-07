# Tài liệu DVC Guide

Mục lục tài liệu dự án, sắp xếp ngày 07/12/2026. Chọn theo việc cần làm bên dưới; các báo cáo có ngày tháng phản ánh phiên bản tại thời điểm kiểm thử.

## Bắt đầu từ đâu?

| Bạn cần làm gì? | Đọc tài liệu |
| --- | --- |
| Cài và chạy backend, admin, mobile | [Hướng dẫn phát triển](guides/development-guide.md) |
| Cài model, Ollama và AI-service, gồm Windows/WSL2 | [Hướng dẫn cài AI](guides/huong-dan-cai-model-va-ai-service.md) |
| Hiểu kiến trúc và nơi sửa mã nguồn | [Kiến trúc và cấu trúc dự án](technical/architecture.md) |
| Xem việc của hai thành viên và hạn bàn giao | [Roadmap và deadline](planning/roadmap.md), [task chi tiết theo module](planning/weekly-tasks.md) |
| Xem kết quả đã kiểm chứng để demo/viết báo cáo | [Mục lục báo cáo và giới hạn](reports/README.md) |

## Các module

| Tài liệu | Nội dung |
| --- | --- |
| [Quản lý thủ tục](modules/admin-procedures.md) | Biểu mẫu tạo, sửa, ngừng áp dụng và xuất dữ liệu |
| [Nhập JSON và đồng bộ RAG](modules/import-rag-sync.md) | Xem trước, xử lý trùng, lưu database và cập nhật nguồn AI |
| [Lịch sử thay đổi](modules/change-history.md) | Bộ lọc và nội dung trước/sau khi chỉnh sửa |
| [Hỏi đáp và xem chi tiết](modules/assistant-answer-details.md) | Hợp đồng phản hồi AI, mã/ID thủ tục và liên kết database |
| [Tích hợp AI trên mobile](modules/mobile-ai-integration.md) | API hội thoại, thẻ nguồn, lựa chọn và chạy điện thoại thật |
| [Tìm nơi tiếp nhận](modules/receiving-address-lookup.md) | Chọn địa phương, nguồn địa chỉ hiện tại và phần chưa triển khai |

## Tài liệu kỹ thuật

- [Quy ước lập trình](technical/coding-conventions.md).
- [Tích hợp runtime AI v3](technical/ai-v3-integration.md).
- [Schema hiện hành](../infrastructure/database/schema.sql) và [các migration](../infrastructure/database/migrations/). Dùng hướng dẫn phát triển để chọn đúng cách khởi tạo/nâng cấp database.

## Cách sắp xếp

```text
docs/
├── README.md       # Mục lục này
├── guides/         # Cài đặt và chạy dự án
├── modules/        # Chức năng và hợp đồng API
├── technical/      # Kiến trúc, cấu trúc, quy ước và runtime AI
├── planning/       # Roadmap, deadline và task cho hai thành viên
├── reports/        # Báo cáo kiểm thử gần đây, dữ liệu chi tiết trong data/
└── archive/        # Báo cáo 30/11 và SQL gốc để đối chiếu
```

Deadline đã gộp vào roadmap; cấu trúc thư mục đã gộp vào kiến trúc. Kế hoạch không tự xác nhận task hoàn thành. Khi có kết quả kiểm thử mới, thêm file có ngày tháng và cập nhật mục lục báo cáo; giữ số liệu cũ để truy vết.

Trong `archive/2026-11-30/` có [đánh giá AI v3 ban đầu](archive/2026-11-30/ai-v3-evaluation-20261130.md) và [kiểm tra toàn luồng](archive/2026-11-30/assistant-stack-verification-20261130.md). [SQL gốc](archive/database/dvcGuideSchema.sql) chỉ để tham khảo, không thay thế schema hiện hành trong `infrastructure/`.
