# Slide Bảng Giá

Bản clone riêng của Slide Quảng Cáo cho máy Windows nối tivi qua HDMI,
chỉ hiện ảnh bảng tỉ giá — không dùng chung thư mục ảnh/cài đặt với
app Slide Quảng Cáo nên các máy kia không bị đổi ảnh.

- Ảnh nằm ở `Pictures\BangGia`. Lần đầu mở app, ảnh bảng tỉ giá mặc
  định tự chép vào thư mục đó và chiếu toàn màn hình trên tivi (màn 2,
  chế độ Extend).
- Đổi bảng giá: thay file ảnh trong `Pictures\BangGia` (jpg/png/webp/
  bmp/gif), app tự cập nhật.
- `Esc` hoặc chuột phải: Cài đặt. `←`/`→`: đổi ảnh. `Space`: tạm dừng.

Build bằng GitHub Actions (`.github/workflows/build-windows.yml`):
đẩy lên `main` là có release `windows-<số bản>` kèm file cài đặt.
