# Slide Bảng Giá

Bản clone riêng của Slide Quảng Cáo cho máy Windows nối tivi qua HDMI,
hiện bảng tỉ giá TONY POTRAVINY s.r.o. toàn màn hình trên tivi (màn 2,
chế độ Extend) — tách riêng nên các máy kia không bị đổi ảnh/giá.

- Bảng vẽ trực tiếp trong app, chỉ 4 loại: EUR, USD, GBP, CHF.
- Đổi tỉ giá: nhấn `Esc` (hoặc chuột phải) mở Cài đặt ở màn máy tính,
  sửa giá Mua/Bán từng loại rồi bấm **Lưu** — bảng trên tivi đổi ngay.
- Ngày trên bảng tự theo ngày hiện tại của máy.
- Bộ cài kèm sẵn DLL Visual C++ nên máy chưa có runtime vẫn chạy.

Build bằng GitHub Actions (`.github/workflows/build-windows.yml`):
đẩy lên `main` là có release `windows-<số bản>` kèm file cài đặt.
