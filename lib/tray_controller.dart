// Khay hệ thống (system tray) — app có 2 chế độ, 1 cửa sổ:
//
//  - Bấm X lúc đang ở chế độ CÀI ĐẶT -> quay lại CHIẾU trên tivi
//    (không tắt, không thu xuống khay) — đúng ý anh: bấm X xong
//    ảnh nhảy sang màn 2.
//  - Bấm X / Alt+F4 lúc đang CHIẾU -> thu xuống khay, slide chạy ngầm.
//  - Click trái icon khay -> mở lại CÀI ĐẶT trên màn máy tính.
//  - Menu chuột phải ở khay: "Hiện slide" (chiếu trên tivi) /
//    "Cài đặt" (màn máy tính) / "Thoát" (tắt hẳn).
//  - Chỉ nút "Thoát" mới tắt hẳn app.
// Dùng tray_manager 0.5.3 + window_manager 0.5.2. Icon khay là file
// .ico của app, khai báo làm asset — tray_manager tự nối đường dẫn
// data/flutter_assets.
import 'dart:io';

import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'screen_setup.dart';

/// Đường dẫn asset của icon khay (file .ico của app).
const String trayIconAssetPath = 'assets/icon/app_icon.ico';

/// Chữ hiện khi di chuột lên icon khay.
const String trayToolTip = 'Slide Bảng Giá';

/// Key của các mục trong menu chuột phải ở khay.
const String trayShowMenuKey = 'show';
const String traySettingsMenuKey = 'settings';
const String trayQuitMenuKey = 'quit';

/// Hành động khi bấm 1 mục trong menu khay.
enum TrayAction { show, settings, quit, unknown }

/// Đổi key menu thành hành động. Key lạ/null thì unknown, không làm gì.
TrayAction trayActionForMenuKey(String? key) {
  switch (key) {
    case trayShowMenuKey:
      return TrayAction.show;
    case traySettingsMenuKey:
      return TrayAction.settings;
    case trayQuitMenuKey:
      return TrayAction.quit;
    default:
      return TrayAction.unknown;
  }
}

/// Quyết định khi cửa sổ bị đóng (bấm X / Alt+F4) theo chế độ hiện tại.
enum WindowCloseAction { backToPresent, hideToTray, quit }

/// - Đã bấm "Thoát" thì cho tắt hẳn.
/// - Đang ở Cài đặt thì quay lại CHIẾU trên tivi.
/// - Đang chiếu thì thu xuống khay.
WindowCloseAction closeActionForMode({
  required bool reallyQuitting,
  required WindowMode mode,
}) {
  if (reallyQuitting) return WindowCloseAction.quit;
  if (mode == WindowMode.settings) return WindowCloseAction.backToPresent;
  return WindowCloseAction.hideToTray;
}

/// Menu chuột phải ở khay, tiếng Việt: Hiện slide / Cài đặt / Thoát.
Menu buildTrayMenu() {
  return Menu(
    items: [
      MenuItem(key: trayShowMenuKey, label: 'Hiện slide'),
      MenuItem(key: traySettingsMenuKey, label: 'Cài đặt'),
      MenuItem.separator(),
      MenuItem(key: trayQuitMenuKey, label: 'Thoát'),
    ],
  );
}

/// Bộ điều khiển khay hệ thống — 1 instance duy nhất, dùng chung
/// cho cả app (main khởi tạo, Cài đặt gọi Thoát / Thu xuống khay).
final TrayController systemTray = TrayController();

class TrayController with WindowListener, TrayListener {
  bool _reallyQuitting = false;

  /// Có đang trong quá trình thoát hẳn không (để test logic đóng cửa sổ).
  bool get isReallyQuitting => _reallyQuitting;

  /// Bật khay + chặn đóng cửa sổ. Lỗi gì cũng nuốt để slideshow
  /// không bao giờ chết vì khay (vd chạy trên máy không có khay).
  Future<void> init() async {
    if (!Platform.isWindows) return;
    try {
      await trayManager.setIcon(trayIconAssetPath);
      await trayManager.setToolTip(trayToolTip);
      await trayManager.setContextMenu(buildTrayMenu());
      trayManager.addListener(this);
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
    } catch (_) {
      // Khay lỗi thì app vẫn chạy slideshow bình thường, bấm X
      // lúc đó sẽ đóng như cũ (không có khay để thu xuống).
    }
  }

  /// Hiện lại cửa sổ slide toàn màn hình trên màn chiếu (tivi).
  Future<void> showSlideshow() async {
    try {
      await enterPresentMode();
    } catch (_) {
      try {
        await windowManager.show();
        await windowManager.focus();
      } catch (_) {}
    }
  }

  /// Mở Cài đặt: cửa sổ nhỏ ở giữa màn hình chính (máy tính).
  Future<void> showSettings() async {
    try {
      await enterSettingsMode();
    } catch (_) {
      try {
        await windowManager.show();
        await windowManager.focus();
      } catch (_) {}
    }
  }

  /// Thu cửa sổ xuống khay (slide vẫn chạy ngầm, tivi tối vì chỉ
  /// có 1 cửa sổ).
  Future<void> hideToTray() async {
    try {
      await windowManager.hide();
    } catch (_) {}
  }

  /// Thoát hẳn app — chỉ gọi từ menu khay "Thoát" hoặc nút
  /// "Thoát app" trong Cài đặt.
  Future<void> quit() async {
    _reallyQuitting = true;
    try {
      await trayManager.destroy();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
      await windowManager.close();
    } catch (_) {}
  }

  /// Bấm X / Alt+F4: đang Cài đặt thì quay lại chiếu trên tivi,
  /// đang chiếu thì thu xuống khay, đã bấm Thoát thì tắt hẳn.
  @override
  void onWindowClose() async {
    switch (closeActionForMode(
      reallyQuitting: _reallyQuitting,
      mode: windowModeNotifier.value,
    )) {
      case WindowCloseAction.quit:
        await windowManager.destroy();
        break;
      case WindowCloseAction.backToPresent:
        await enterPresentMode();
        break;
      case WindowCloseAction.hideToTray:
        await hideToTray();
        break;
    }
  }

  /// Bấm trái vào icon khay: mở lại Cài đặt trên màn máy tính.
  @override
  void onTrayIconMouseDown() {
    showSettings();
  }

  /// Bấm phải vào icon khay: mở menu Hiện slide / Cài đặt / Thoát.
  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  /// Bấm 1 mục trong menu khay.
  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (trayActionForMenuKey(menuItem.key)) {
      case TrayAction.show:
        showSlideshow();
        break;
      case TrayAction.settings:
        showSettings();
        break;
      case TrayAction.quit:
        quit();
        break;
      case TrayAction.unknown:
        break;
    }
  }
}
