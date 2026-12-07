# Roadmap DVC Guide theo module

Hai thành viên có khoảng một tháng để bàn giao mã nguồn, dữ liệu mẫu, hướng dẫn chạy và APK Android. Hạn cuối là **18:00 ngày 17/12/2026**, giờ Việt Nam.

> Đây là kế hoạch gốc từ 18/11 đến 17/12/2026, không phải bảng xác nhận chức năng đã hoàn thành. Xem [kết quả kiểm thử gần nhất](../reports/README.md) để biết phần đã kiểm chứng và giới hạn còn lại.

**Bắt đầu với hai việc song song.** Thành viên 1 dựng Database và nạp dữ liệu mẫu. Thành viên 2 chạy Flutter và tạo bốn tab. Mỗi phần có ngày chốt, nơi sửa và kết quả cần thử trong [danh sách 13 module](weekly-tasks.md).

## Thứ tự triển khai

| Tuần | Thành viên 1 | Thành viên 2 | Cuối tuần phải làm được |
|---|---|---|---|
| **18–23/11** | Database, dữ liệu mẫu và Controller tra cứu | Khung Flutter, màn tìm và chi tiết | Tìm `DEMO-001` trên app, chọn trường hợp và xem đúng giấy tờ |
| **24–30/11** | Thử API đăng ký/đăng nhập, hồ sơ, checklist và dữ liệu cơ quan | Đăng ký/đăng nhập, hồ sơ, checklist và yêu thích | Đăng nhập, lập hồ sơ và mở lại app thấy dữ liệu đã lưu |
| **01–07/12** | Tìm nguồn cho AI, chạy Ollama thật và thử React admin | Nơi tiếp nhận và màn hội thoại | Hỏi từ tab AI và mở được nguồn. Chọn nơi nộp. Sửa nội dung trên admin và tra cứu thấy thay đổi |
| **08–14/12** | Kiểm tra xóa dữ liệu, làm nhắc ngày hẹn và chạy test server | Cài đặt, kiểm thử Android và tạo APK | Có APK thử được các chức năng chính và có danh sách lỗi |
| **15–17/12** | Sửa lỗi và chốt mã nguồn trên Git | Chạy lại từ commit bàn giao và kiểm tra APK | Hai người lấy được cùng mã commit và chạy được demo từ hướng dẫn |

## Bản demo gồm những phần nào

- **Trang chủ** tìm theo tên hoặc mã, lọc nhiều lĩnh vực, xem chi tiết theo trường hợp và lưu yêu thích. Giấy tờ chung xuất hiện ở mọi trường hợp. Phí chưa có số tiền và trạng thái pháp lý chưa xác minh hiện đúng dữ liệu. Nút tải chỉ hiện khi có link.
- **Hỏi trợ lý AI** trả lời từ tab riêng hoặc theo thủ tục/giấy tờ, mở được nguồn, hỏi tiếp, xem lịch sử và đánh giá. Phần triển khai hiện tại đã dùng FAISS + BM25 + BGE reranker và hàng đợi đồng bộ RAG; xem [tài liệu tích hợp AI](../technical/ai-v3-integration.md).
- **Hồ sơ của tôi** tạo hồ sơ, cập nhật năm trạng thái và đánh dấu ba mức checklist. Tìm nơi tiếp nhận mở từ chi tiết thủ tục hoặc hồ sơ. Nơi dự định nộp và nơi thực tế đã nộp được lưu riêng.
- **Cài đặt** bật tắt nhắc ngày hẹn, góp ý, quản lý lịch sử, đăng xuất và xóa hồ sơ/dữ liệu/tài khoản.
- **React admin** tạo, sửa và ngừng thủ tục. Thủ tục đã ngừng ẩn khỏi tra cứu và nguồn AI. Nhật ký lưu thay đổi và hồ sơ đã lập vẫn còn để chủ sở hữu theo dõi.

Các module dựa trên đặc tả Flutter và [schema SQL](../../infrastructure/database/schema.sql). Database dùng schema có sẵn và thêm dữ liệu thử. Các Controller hiện có được hoàn thiện và kiểm tra theo từng chức năng.

## Hạn chốt và bài thử

Mọi mốc dưới đây thuộc năm **2026**, chốt lúc **18:00 giờ Việt Nam**. Xem [danh sách module](weekly-tasks.md) để biết từng người làm gì trong các ngày trước hạn.

| Hạn | Module cần xong | Thử nhanh trước khi đánh dấu |
|---|---|---|
| **19/11** | Database, dữ liệu mẫu và khung Flutter | Nạp schema và dữ liệu lên MySQL mới. Hai người mở được server và app hiện đủ bốn tab. |
| **23/11** | Controller tra cứu và màn tra cứu | Tìm `DEMO-001` bằng tên và mã. Mở hai trường hợp để thấy giấy tờ riêng thay đổi đúng. |
| **25/11** | Đăng ký, đăng nhập và đăng xuất | Tạo tài khoản trên app, đăng nhập bằng tài khoản đó, đóng mở app rồi đăng xuất. |
| **30/11** | Hồ sơ, checklist và yêu thích | Lưu một thủ tục, tạo hồ sơ, đánh dấu ba trạng thái và mở lại app. Dùng tài khoản khác để thử quyền truy cập hồ sơ. |
| **07/12** | AI, nơi tiếp nhận và React admin | Hỏi từ tab AI và mở nguồn, lưu hai nơi nộp, sửa/ngừng một thủ tục trên admin và kiểm tra kết quả trên app. |
| **14/12** | Cài đặt, nhắc lịch và APK | Bật/tắt nhắc ngày hẹn, thử hủy và xác nhận xóa trên tài khoản demo. Cài APK và chạy lại các luồng chính. |
| **16/12** | Chạy thử từ checkout mới | Người còn lại tải đúng commit, dùng hướng dẫn để nạp dữ liệu, chạy dịch vụ và cài APK. Ghi lỗi còn mở nếu có. |
| **17/12** | Bàn giao Git | Hai người đối chiếu kết quả thử với commit trên remote, gửi link nhánh và cách lấy APK. |

**Ngày 15–17/12** dành cho sửa lỗi, thử lại và bàn giao. Nếu model thật chưa trả được câu có nguồn từ tab AI, ghi rõ phần AI chưa đạt cùng bước đang lỗi trong ghi chú bàn giao.

Khi báo một module đã xong, gửi tên module, mã commit và một kết quả cụ thể. Ví dụ **Đăng ký/Đăng nhập — tạo tài khoản mới trên emulator, đăng nhập và đăng xuất được — commit …**.

[Việc chi tiết từng module](weekly-tasks.md) · [Cách cài và chạy](../guides/development-guide.md)
