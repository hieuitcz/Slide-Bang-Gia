// Test logic khay hệ thống trong tray_controller.dart — chỉ test
// các hàm thuần top-level, không cần khay thật trên Windows.
import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/screen_setup.dart';
import 'package:slide_bang_gia/tray_controller.dart';

void main() {
  group('trayActionForMenuKey', () {
    test('show -> Hiện slide, settings -> Cài đặt, quit -> Thoát', () {
      expect(trayActionForMenuKey('show'), TrayAction.show);
      expect(trayActionForMenuKey('settings'), TrayAction.settings);
      expect(trayActionForMenuKey('quit'), TrayAction.quit);
    });

    test('key lạ hoặc null thì unknown, không làm gì', () {
      expect(trayActionForMenuKey('xoa'), TrayAction.unknown);
      expect(trayActionForMenuKey(''), TrayAction.unknown);
      expect(trayActionForMenuKey(null), TrayAction.unknown);
    });
  });

  group('closeActionForMode', () {
    test('bấm X lúc đang Cài đặt thì quay lại chiếu trên tivi', () {
      expect(
        closeActionForMode(reallyQuitting: false, mode: WindowMode.settings),
        WindowCloseAction.backToPresent,
      );
    });

    test('bấm X lúc đang chiếu thì thu xuống khay', () {
      expect(
        closeActionForMode(reallyQuitting: false, mode: WindowMode.present),
        WindowCloseAction.hideToTray,
      );
    });

    test('đã bấm Thoát thì cho tắt hẳn, bất kể chế độ nào', () {
      expect(
        closeActionForMode(reallyQuitting: true, mode: WindowMode.settings),
        WindowCloseAction.quit,
      );
      expect(
        closeActionForMode(reallyQuitting: true, mode: WindowMode.present),
        WindowCloseAction.quit,
      );
    });
  });

  group('buildTrayMenu', () {
    test('menu có đúng 3 mục tiếng Việt: Hiện slide / Cài đặt / Thoát', () {
      final menu = buildTrayMenu();
      final items = (menu.items ?? [])
          .where((i) => i.type == 'normal')
          .toList();
      expect(items.map((i) => i.label).toList(), [
        'Hiện slide',
        'Cài đặt',
        'Thoát',
      ]);
      expect(items.map((i) => i.key).toList(), ['show', 'settings', 'quit']);
    });
  });

  group('tray constants', () {
    test('tooltip là tên app, icon là file .ico', () {
      expect(trayToolTip, 'Slide Bảng Giá');
      expect(trayIconAssetPath.endsWith('.ico'), isTrue);
      expect(trayIconAssetPath, 'assets/icon/app_icon.ico');
    });
  });
}
