SET NAMES utf8mb4;
START TRANSACTION;

-- Địa chỉ cơ quan trung ương (đã tra từ nguồn chính thức, kiểm chứng ngày 2026-12-10)
UPDATE co_quan SET
  dia_chi = 'Số 69 Mạc Thái Tổ, phường Yên Hòa, thành phố Hà Nội (nộp hồ sơ tại cổng số 2, phố Nguyễn Quốc Trị)',
  nguon_dia_chi = 'quan_tri', da_kiem_chung = 1, kiem_chung_luc = '2026-12-10'
WHERE id = 2 AND ten LIKE 'Cục quản lý xuất nhập cảnh%';

UPDATE co_quan SET
  dia_chi = 'Số 40 Trần Phú, phường Ba Đình, thành phố Hà Nội',
  so_dien_thoai = '024.3799.3415',
  nguon_dia_chi = 'quan_tri', da_kiem_chung = 1, kiem_chung_luc = '2026-12-10'
WHERE id = 13 AND ten LIKE 'Cục Lãnh sự%';

UPDATE co_quan SET
  dia_chi = 'Số 58-60 phố Trần Phú, phường Ba Đình, thành phố Hà Nội',
  website = 'https://moj.gov.vn',
  nguon_dia_chi = 'quan_tri', da_kiem_chung = 1, kiem_chung_luc = '2026-12-10'
WHERE id = 21 AND ten LIKE 'Bộ Tư pháp%';

-- Thủ tục 47 (giám hộ có yếu tố nước ngoài): chuyển từ cấp huyện sang UBND cấp xã
UPDATE thu_tuc_co_quan SET co_quan_id = 3
WHERE thu_tuc_id = 47 AND co_quan_id = 24
  AND EXISTS (SELECT 1 FROM thu_tuc WHERE id = 47 AND ten LIKE 'Thủ tục đăng ký giám hộ có yếu tố nước ngoài%');

DELETE FROM thu_tuc_co_quan
WHERE thu_tuc_id = 47 AND co_quan_id = 26
  AND EXISTS (SELECT 1 FROM thu_tuc_co_quan WHERE thu_tuc_id = 47 AND co_quan_id = 3);

COMMIT;