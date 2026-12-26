# Lấy tài nguyên nhị phân lúc build (không lưu trong repo).
#
# Lý do: cơ chế đẩy code lên GitHub của Muse (push-files) chỉ nhận
# file UTF-8, không đẩy được file nhị phân (.ttf/.ico/.png). Nên 2 thứ
# dưới đây KHÔNG có trong repo mà được tạo lại ở mỗi lần build CI:
#   1. Font Lexend (biến thể wght) — tải từ repo google/fonts (public,
#      giấy phép SIL OFL, đúng font đã dùng ở app chấm công Gio-Lam).
#   2. Icon app RIÊNG (tự vẽ từ đầu bằng Pillow, không lấy ké icon
#      của app nào khác): nền gradient indigo -> teal bo tròn, 2 khung
#      slide chồng sau, màn hình TV ở giữa chiếu ảnh núi + mặt trời.
#      Xuất .png + .ico cho cả asset khay hệ thống lẫn runner.
# Chạy tay:  python tools/fetch_assets.py   (cần: pip install pillow)
# CI chạy bước này TRƯỚC `flutter pub get` / `flutter build windows`.
import os
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FONT_URLS = [
    # Tên file có dấu [ ] nên phải mã hoá %5B %5D.
    "https://github.com/google/fonts/raw/main/ofl/lexend/Lexend%5Bwght%5D.ttf",
    "https://raw.githubusercontent.com/google/fonts/main/ofl/lexend/Lexend%5Bwght%5D.ttf",
]
FONT_DEST = os.path.join(ROOT, "assets", "fonts", "Lexend-Variable.ttf")


def download_font():
    last_error = None
    for url in FONT_URLS:
        try:
            req = urllib.request.Request(
                url, headers={"User-Agent": "SlideBangGia-build/1.0"}
            )
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = resp.read()
            if len(data) < 50000 or data[:4] != b"\x00\x01\x00\x00":
                raise ValueError("tai ve khong phai file TTF hop le (%d bytes)" % len(data))
            os.makedirs(os.path.dirname(FONT_DEST), exist_ok=True)
            with open(FONT_DEST, "wb") as f:
                f.write(data)
            print("font: da tai %d bytes -> %s" % (len(data), FONT_DEST))
            return
        except Exception as e:  # noqa: BLE001 - thu URL tiep theo
            last_error = e
            print("font: that bai %s: %s" % (url, e))
    print("LOI: khong tai duoc font Lexend: %s" % last_error)
    sys.exit(1)


def make_icon():
    from PIL import Image, ImageDraw

    size = 512
    top = (69, 84, 217)      # indigo #4554D9
    mid = (31, 122, 245)     # blue #1F7AF5
    bot = (13, 196, 168)     # teal #0DC4A8

    def lerp(a, b, t):
        return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

    # Nền gradient dọc indigo -> blue -> teal.
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    grad = Image.new("RGB", (size, size))
    px = grad.load()
    for y in range(size):
        t = y / (size - 1)
        c = lerp(top, mid, t * 2) if t < 0.5 else lerp(mid, bot, (t - 0.5) * 2)
        for x in range(size):
            px[x, y] = c
    # Bo tròn góc (bán kính 96) để icon giống app iOS.
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=96, fill=255)
    img.paste(grad, (0, 0), mask)
    draw = ImageDraw.Draw(img, "RGBA")

    # 2 khung slide chồng phía sau màn hình chính (lệch lên-trái, mờ dần),
    # gợi ý nhiều ảnh xếp chồng nhau đang chạy slide.
    draw.rounded_rectangle([84, 72, 396, 312], radius=26, fill=(255, 255, 255, 70))
    draw.rounded_rectangle([100, 88, 412, 328], radius=26, fill=(255, 255, 255, 120))

    # Màn hình TV chính: khung trắng, chân đế ở dưới.
    draw.rounded_rectangle([116, 104, 428, 344], radius=28, fill=(255, 255, 255, 255))
    draw.rectangle([244, 344, 268, 368], fill=(255, 255, 255, 255))
    draw.rounded_rectangle([196, 368, 316, 386], radius=9, fill=(255, 255, 255, 255))

    # Ảnh trong màn hình TV: bầu trời, mặt trời, 2 dãy núi.
    # Vẽ riêng 1 lớp rồi cắt theo khung bo tròn của màn hình.
    pic = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pic)
    pic_box = [130, 118, 414, 330]
    pd.rounded_rectangle(pic_box, radius=18, fill=(207, 233, 255, 255))  # trời
    pd.ellipse([352, 140, 396, 184], fill=(255, 197, 61, 255))  # mặt trời
    pd.polygon([(130, 330), (238, 192), (322, 296), (414, 330)], fill=(91, 200, 176, 255))  # núi sau
    pd.polygon([(130, 330), (208, 248), (296, 330)], fill=(13, 196, 168, 255))  # núi trước trái
    pd.polygon([(268, 330), (352, 238), (414, 330)], fill=(8, 158, 138, 255))  # núi trước phải
    pic_mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(pic_mask).rounded_rectangle(pic_box, radius=18, fill=255)
    img.paste(pic, (0, 0), pic_mask)

    # Chuyển sang RGB để lưu .png/.ico (nền ngoài bo tròn thành đen như trước).
    img = img.convert("RGB")

    png_runner = os.path.join(ROOT, "windows", "runner", "resources", "app_icon.png")
    os.makedirs(os.path.dirname(png_runner), exist_ok=True)
    img.save(png_runner, "PNG")
    print("icon: %s" % png_runner)
    # .ico cần nhiều cỡ; Pillow tự thu nhỏ từ ảnh 512.
    for dest in (
        os.path.join(ROOT, "assets", "icon", "app_icon.ico"),
        os.path.join(ROOT, "windows", "runner", "resources", "app_icon.ico"),
    ):
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        img.save(dest, "ICO", sizes=[(16, 16), (32, 32), (48, 48), (256, 256)])
        print("icon: %s" % dest)


if __name__ == "__main__":
    download_font()
    make_icon()
    print("fetch_assets: xong")
