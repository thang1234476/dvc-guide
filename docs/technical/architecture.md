# Kiến trúc và cấu trúc dự án DVC Guide

Cập nhật ngày 07/12/2026. Tài liệu này gộp kiến trúc tổng thể và vai trò các thư mục để tra cứu tại một nơi.

## 1. Các thành phần

```text
Flutter mobile ─────────────┐
                           ├─ HTTP/REST → Spring Boot :8080 → MySQL :3306
React admin :5173 ──────────┘                    │
                                               ├─ Hỏi đáp → FastAPI :8000 → Ollama :11434
                                               └─ Hàng đợi SQL → Đồng bộ nguồn/chỉ mục RAG
```

Mobile và admin gọi Spring Boot; khóa gọi AI-service chỉ đặt ở phía server. Các cổng trên là cấu hình phát triển, không phải địa chỉ triển khai công khai.

## 2. Mobile: Flutter, Riverpod và go_router

```text
View → ViewModel/Controller → Repository → Dio/API hoặc bộ nhớ trên thiết bị
```

| Thành phần | Trách nhiệm |
| --- | --- |
| View | Hiển thị trạng thái và nhận thao tác |
| ViewModel/Controller | Xử lý sự kiện, quản lý trạng thái bằng Riverpod |
| Repository | Hợp đồng đọc/ghi dữ liệu và triển khai gọi API |
| Model | Chuyển đổi JSON và biểu diễn dữ liệu |
| Router | Điều hướng và chuyển người chưa đăng nhập về màn đăng nhập |

`AsyncNotifierProvider` dùng cho trạng thái bất đồng bộ, `NotifierProvider` cho trạng thái đồng bộ và `Provider` cho các phụ thuộc. Phiên người dùng được khôi phục khi mở app; các đường dẫn được bảo vệ theo trạng thái đăng nhập.

API thường chờ nhận tối đa 30 giây; API chat có cấu hình riêng, mặc định 930 giây. Mobile không gọi trực tiếp Ollama. Xem [kết nối trợ lý trên mobile](../modules/mobile-ai-integration.md).

## 3. Backend: Spring Boot MVC

```text
HTTP request → Controller → Service → Repository → Entity/MySQL
                       ← DTO / ApiResponse ←
```

Controller nhận và kiểm tra đầu vào. Service xử lý nghiệp vụ và giao dịch. Repository truy vấn database; DTO là dữ liệu đưa ra API, tách khỏi entity.

Phản hồi thông thường có `success`, `message`, `data`, `timestamp`. Ví dụ cấu trúc:

```json
{
  "success": true,
  "message": "Thành công",
  "data": {},
  "timestamp": "2026-12-07T00:00:00Z"
}
```

## 4. Hỏi đáp và đồng bộ RAG

1. Spring Boot xác thực người dùng/quyền sở hữu hội thoại, lấy ngữ cảnh hội thoại và danh mục thủ tục đang áp dụng cùng ID, mã, phiên bản.
2. Backend gọi `POST /api/v1/rag/query` ngoài giao dịch lưu hội thoại. AI-service kiểm tra khóa nội bộ và phạm vi nguồn được phép.
3. RAG định tuyến theo thủ tục đã chọn hoặc tên/mã; khi cần truy xuất, dùng FAISS, BM25, RRF và BGE reranker. Các thủ tục còn mơ hồ được đưa ra cho người dùng chọn.
4. Nhánh `source_*` trích/tổng hợp theo quy tắc từ dữ liệu nguồn hiện tại. Những câu cần sinh dùng renderer/tokenizer v3, gọi model `tthc-v3:q8` qua Ollama và kiểm tra đáp án bằng guard. Vì vậy có câu trả lời không cần gọi model.
5. Backend kiểm tra lại nguồn/phiên bản, bổ sung ID, tên và cơ quan thực hiện từ database, rồi lưu cặp câu hỏi/câu trả lời nếu hội thoại chưa thay đổi. Xung đột hội thoại trả `409`.
6. Mobile/admin dùng ID database trong metadata để mở đầy đủ chi tiết thủ tục; không suy ra ID từ văn bản model sinh.

Khi admin tạo/sửa/ngừng thủ tục hoặc nhập JSON, backend lưu dữ liệu và yêu cầu đồng bộ trong database trước. Worker gửi thay đổi sang AI-service bằng API đồng bộ theo ID/phiên bản. Dịch vụ tạm ngừng thì yêu cầu được giữ để thử lại; có thể bấm đồng bộ thủ công.

AI-service lưu snapshot `runtime/rag-state.json` và cập nhật chỉ mục. Bản nháp/ngừng áp dụng bị gỡ khỏi phạm vi trả lời. Không cần ghi đè `data/clean.json` gốc hoặc train lại model để cập nhật nội dung thủ tục. Chỉ mục trong bộ nhớ hiện thuộc một tiến trình; cấu hình mặc định dùng một worker.

Chi tiết: [hợp đồng hỏi đáp](../modules/assistant-answer-details.md), [nhập dữ liệu và đồng bộ](../modules/import-rag-sync.md), [runtime AI v3](ai-v3-integration.md).

## 5. Kết nối và xác thực

| Kết nối | Cách dùng |
| --- | --- |
| Flutter → backend | REST/JSON, Bearer token; backend lưu bản băm token và thu hồi phiên khi đăng xuất |
| React admin → backend | Phiên đăng nhập bằng cookie và CSRF cho yêu cầu ghi; backend còn hỗ trợ HTTP Basic cho API quản trị |
| Backend → AI-service | HTTP nội bộ, `X-API-Key`; `AI_SERVICE_API_KEY` phải khớp khóa được AI-service chấp nhận |

Backend dùng mật khẩu BCrypt và phân quyền `admin`/`bien_tap`; quản lý tài khoản admin yêu cầu vai trò `admin`. Hồ sơ, checklist, yêu thích và hội thoại được giới hạn theo chủ sở hữu.

Android emulator dùng `http://10.0.2.2:8080`. Điện thoại thật dùng IP LAN hiện tại của máy chạy backend, cùng mạng và truy cập được cổng 8080. Khi triển khai công khai, cấu hình tên miền và HTTPS thực tế; repo không xác nhận đã triển khai ở một tên miền cụ thể.

Lỗi mạng/HTTP được Dio và lớp xử lý lỗi chuyển thành trạng thái để ViewModel hiển thị. Xem [hướng dẫn chạy và xử lý lỗi](../guides/development-guide.md).

## 6. Nơi tiếp nhận hồ sơ

Chức năng tìm nơi tiếp nhận tách khỏi AI-service hỏi đáp. Phiên bản hiện tại dùng dữ liệu cơ quan/địa chỉ trong database, lọc theo địa phương; chưa có adapter tra cứu địa chỉ qua API AI bên ngoài. Cần có dữ liệu địa chỉ để hiển thị kết quả. Xem [phạm vi và giới hạn chức năng](../modules/receiving-address-lookup.md).

## 7. Cấu trúc thư mục

```text
DVC/
├── mobile/                 # Flutter, MVVM/Riverpod
│   ├── lib/app/            # App, router, theme và provider toàn ứng dụng
│   ├── lib/core/           # Cấu hình, Dio, lỗi, lưu trữ và tiện ích
│   ├── lib/features/       # auth, home, procedure, chat, my_cases, settings, ...
│   ├── lib/shared/         # Model và widget dùng chung
│   ├── test/
│   └── pubspec.yaml
├── server/
│   ├── src/main/java/com/dvcguide/server/
│   │   ├── config/         # Security, CORS, cấu hình ứng dụng/OpenAPI
│   │   ├── common/         # ApiResponse, exception và tiện ích
│   │   ├── integration/    # Client HTTP gọi AI và đồng bộ RAG
│   │   ├── account/        # Tài khoản và phiên người dùng
│   │   ├── admin/          # Tài khoản và API quản trị
│   │   ├── procedure/      # Tra cứu và dữ liệu thủ tục
│   │   ├── catalog/        # Danh mục dùng chung
│   │   ├── knowledge/      # Nguồn/chỉ mục và đồng bộ
│   │   ├── dossier/        # Hồ sơ cá nhân
│   │   ├── chat/           # Hội thoại, tin nhắn và đánh giá
│   │   ├── feedback/       # Góp ý
│   │   └── health/         # Health check
│   ├── src/main/resources/ # application.yml và cấu hình theo môi trường
│   ├── src/test/
│   ├── pom.xml
│   └── .env.example
├── admin-web/
│   ├── src/                # Các trang React, biểu mẫu, API client và CSS
│   └── package.json
├── ai-service/
│   ├── app/api/            # Endpoint hỏi đáp, health và đồng bộ
│   ├── app/core/           # Cấu hình và runtime
│   ├── app/schemas/        # Model request/response Pydantic
│   ├── app/services/       # Truy xuất, định tuyến, trả lời và kiểm tra nguồn
│   ├── app/integrations/ollama/
│   ├── scripts/            # Chạy, dựng cache và đánh giá
│   ├── tests/
│   ├── data/               # Dữ liệu nguồn
│   └── runtime/            # Snapshot/chỉ mục cục bộ khi chạy
├── infrastructure/database/ # Schema hiện hành, migration và dữ liệu demo
├── docs/                   # Mục lục, hướng dẫn, module, kế hoạch và báo cáo
├── compose.yaml
└── README.md
```

Trong một feature Flutter, `data/models` và `data/repositories` xử lý dữ liệu; `domain/repositories` chứa hợp đồng; `presentation/screens`, `widgets`, `viewmodels` chứa phần giao diện/trạng thái. Feature backend thường chia `controller`, `service`, `repository`, `entity`, `dto` theo nhu cầu; không tạo thư mục rỗng chỉ để đủ mẫu.

Các điểm bắt đầu trên admin: `ProcedureEditor.jsx`/`ProcedureContentFields.jsx` cho biểu mẫu thủ tục, `ImportProceduresPage.jsx` cho nhập JSON, `RagSourcesPage.jsx` cho đồng bộ, `AssistantPage.jsx` cho thử hỏi đáp, `ChangeLogsPage.jsx` cho lịch sử và `AdminAccountsPage.jsx`/`MyAccountPage.jsx` cho tài khoản.

Schema dùng để khởi tạo nằm tại [infrastructure/database/schema.sql](../../infrastructure/database/schema.sql); bản SQL gốc trong kho lưu trữ docs chỉ dùng đối chiếu. Đọc [quy ước lập trình](coding-conventions.md) trước khi thêm feature.
