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
  - **Loại tiền:** thêm/xóa/đổi thứ tự loại tiền; chọn loại tiền
    có sẵn trong danh sách (EUR, USD, GBP, CHF, AUD, CAD, JPY, PLN,
    HUF, UAH, RON, TRY, CNY, DKK, SEK, NOK) là tự điền tên, mã,
    số lượng (JPY/HUF là 100) và cờ, chỉ nhập giá mua/bán; chọn
    **Tự nhập…** mới phải gõ tên/mã/số lượng/cờ bằng tay.
    Thêm nhiều loại thì các dòng trên bảng tự thấp lại cho vừa màn hình.
- Ngày trên bảng tự theo ngày hiện tại của máy.
- Bộ cài kèm sẵn DLL Visual C++ nên máy chưa có runtime vẫn chạy.

Build bằng GitHub Actions (`.github/workflows/build-windows.yml`):
đẩy lên `main` là có release `windows-<số bản>` kèm file cài đặt.
