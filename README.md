# Slide Bảng Giá

Bản clone riêng của Slide Quảng Cáo cho máy Windows nối tivi qua HDMI,
hiện bảng tỉ giá toàn màn hình trên tivi (màn 2, chế độ Extend) —
tách riêng nên các máy kia không bị đổi ảnh/giá.

- Bảng vẽ trực tiếp trong app. Mặc định là bảng TONY POTRAVINY s.r.o.
  với 4 loại EUR, USD, GBP, CHF.
- Thay được hết trong Cài đặt (nhấn `Esc` hoặc chuột phải ở màn chiếu,
  Cài đặt hiện ở màn máy tính, sửa xong bấm **Lưu** là bảng trên tivi
  đổi ngay):
  - **Thông tin cửa hàng:** tên công ty, IČ, trang web, chữ trái/phải
    trên đầu bảng, chữ cuối bảng tiếng Séc + tiếng Anh. Để trống ô
    nào thì phần đó tự ẩn trên bảng.
  - **Loại tiền:** thêm/xóa/đổi thứ tự loại tiền; mỗi loại sửa tên,
    mã, số lượng (1, 100 như JPY/HUF), giá mua/bán và chọn cờ
    (EU, Mỹ, Anh, Thụy Sĩ, Úc, Canada, Nhật, Ba Lan, Hungary,
    Ukraina, Rumani, Thổ Nhĩ Kỳ, Trung Quốc hoặc không cờ).
    Thêm nhiều loại thì các dòng trên bảng tự thấp lại cho vừa màn hình.
- Ngày trên bảng tự theo ngày hiện tại của máy.
- Bộ cài kèm sẵn DLL Visual C++ nên máy chưa có runtime vẫn chạy.

Build bằng GitHub Actions (`.github/workflows/build-windows.yml`):
đẩy lên `main` là có release `windows-<số bản>` kèm file cài đặt.
