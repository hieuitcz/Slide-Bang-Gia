// Test hàm thuần trong display_geometry.dart (hình học màn hình
// Win32) — không mở cửa sổ thật, không gọi FFI, chỉ kiểm tra logic
// chọn màn chiếu + khung cửa sổ Cài đặt + chuỗi chẩn đoán.
// Dữ liệu mẫu lấy đúng từ máy anh (bản 15): Màn 1 1024×768 tại
// (0,0) chính, Màn 2 1280×720 tại (1024,0) theo Win32 thật.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/display_geometry.dart';
import 'package:slide_bang_gia/slideshow_logic.dart';
import 'package:slide_bang_gia/win32_display.dart';

const primary = WinDisplayInfo(
  deviceName: r'\\.\DISPLAY1',
  x: 0,
  y: 0,
  width: 1024,
  height: 768,
  isPrimary: true,
);
const second = WinDisplayInfo(
  deviceName: r'\\.\DISPLAY2',
  x: 1024,
  y: 0,
  width: 1280,
  height: 720,
  isPrimary: false,
);

void main() {
  group('pickTargetDisplayIndex', () {
    test('màn chính (0,0) + màn phụ (1024,0) -> chọn màn phụ', () {
      expect(pickTargetDisplayIndex([primary, second], 'auto'), 1);
    });

    test('chỉ 1 màn hình -> 0', () {
      expect(pickTargetDisplayIndex([primary], 'auto'), 0);
      expect(pickTargetDisplayIndex([primary], '2'), 0);
    });

    test('không có màn hình -> 0', () {
      expect(pickTargetDisplayIndex([], 'auto'), 0);
    });

    test('màn phụ liệt kê trước màn chính -> chọn màn phụ (chỉ số 0)', () {
      expect(pickTargetDisplayIndex([second, primary], 'auto'), 0);
    });

    test('chọn tay Màn 1 / Màn 2', () {
      expect(pickTargetDisplayIndex([primary, second], '1'), 0);
      expect(pickTargetDisplayIndex([primary, second], '2'), 1);
    });

    test('số ngoài tầm / sai định dạng -> về auto (màn phụ)', () {
      expect(pickTargetDisplayIndex([primary, second], '9'), 1);
      expect(pickTargetDisplayIndex([primary, second], '0'), 1);
      expect(pickTargetDisplayIndex([primary, second], 'abc'), 1);
    });

    test('không có màn chính thì lấy màn thứ 2', () {
      const noPrimary = WinDisplayInfo(
        deviceName: r'\\.\DISPLAY2',
        x: 1024,
        y: 0,
        width: 1280,
        height: 720,
        isPrimary: false,
      );
      expect(pickTargetDisplayIndex([primary, noPrimary], 'auto'), 1);
    });
  });

  group('primaryDisplay', () {
    test('trả màn chính, không có thì màn đầu tiên', () {
      expect(primaryDisplay([second, primary]), primary);
      expect(primaryDisplay([second]), second);
      expect(primaryDisplay([]), isNull);
    });
  });

  group('centeredSettingsRect', () {
    test('cửa sổ Cài đặt nằm giữa màn chính', () {
      final rect = centeredSettingsRect(primary);
      expect(rect.width, 540);
      expect(rect.height, 691); // 768 * 0.9 = 691.2 -> 691
      expect(rect.left, (1024 - 540) ~/ 2);
      expect(rect.top, (768 - 691) ~/ 2);
    });

    test('màn chính thấp thì chiều cao bị kẹp 90%', () {
      const small = WinDisplayInfo(
        deviceName: r'\\.\DISPLAY1',
        x: 0,
        y: 0,
        width: 800,
        height: 600,
        isPrimary: true,
      );
      final rect = centeredSettingsRect(small);
      expect(rect.height, 540); // 600 * 0.9
      expect(rect.top, 30);
    });

    test('màn chính lệch gốc (màn phụ làm chính) vẫn căn giữa đúng', () {
      const shifted = WinDisplayInfo(
        deviceName: r'\\.\DISPLAY1',
        x: 1024,
        y: 0,
        width: 1280,
        height: 720,
        isPrimary: true,
      );
      final rect = centeredSettingsRect(shifted);
      expect(rect.left, 1024 + (1280 - 540) ~/ 2);
      expect(rect.height, 648); // 720 * 0.9
    });
  });

  group('displayLabel', () {
    test('Màn 2 — 1280×720, màn chính có ghi chú', () {
      expect(displayLabel(second, 1), 'Màn 2 — 1280×720');
      expect(displayLabel(primary, 0), 'Màn 1 — 1024×768 · màn chính');
    });
  });

  group('chẩn đoán màn hình', () {
    test('dòng 1 màn hình có kích thước + gốc tọa độ Win32 thật', () {
      expect(
        formatDisplayDiagnosticLine(primary, 0),
        'Màn 1 — 1024×768 tại (0, 0) · chính',
      );
      expect(
        formatDisplayDiagnosticLine(second, 1),
        'Màn 2 — 1280×720 tại (1024, 0)',
      );
    });

    test('dòng vị trí cửa sổ', () {
      expect(
        formatWindowBoundsLine(const Rect.fromLTWH(1024, 0, 1280, 720)),
        'Cửa sổ đang ở (1024, 0, 1280×720)',
      );
      expect(formatWindowBoundsLine(null), 'Cửa sổ: chưa đọc được vị trí');
    });
  });

  group('rectMatchesTarget', () {
    test('khớp đúng / lệch trong sai số 4px / lệch nhiều', () {
      const target = Rect.fromLTWH(1024, 0, 1280, 720);
      expect(rectMatchesTarget(target, target), isTrue);
      expect(
        rectMatchesTarget(const Rect.fromLTWH(1026, 2, 1281, 719), target),
        isTrue,
      );
      expect(
        rectMatchesTarget(const Rect.fromLTWH(341, 0, 1280, 720), target),
        isFalse,
      );
    });
  });

  group('kích thước struct Win32', () {
    test(
      'layout khớp Windows thật: DISPLAY_DEVICE 840, DEVMODE 220, RECT 16',
      () {
        final sizes = win32StructSizes();
        expect(sizes['DISPLAY_DEVICE'], 840);
        expect(sizes['DEVMODE'], 220);
        expect(sizes['RECT'], 16);
      },
    );
  });

  group('displayMode trong AppSettings', () {
    test('ghi rồi đọc lại giữ nguyên', () {
      const settings = AppSettings(
        folder: r'C:\Anh',
        secondsPerImage: 10,
        autostart: false,
        displayMode: '2',
      );
      final back = parseSettingsJson(
        settingsToJson(settings),
        userProfile: r'C:\Users\Test',
      );
      expect(back.displayMode, '2');
    });

    test('JSON cũ thiếu trường -> auto; sai -> auto', () {
      final missing = parseSettingsJson(
        '{"folder": "C:\\\\Anh"}',
        userProfile: r'C:\Users\Test',
      );
      expect(missing.displayMode, 'auto');
      final bad = parseSettingsJson(
        '{"displayMode": "xyz"}',
        userProfile: r'C:\Users\Test',
      );
      expect(bad.displayMode, 'auto');
    });
  });

  group('taskbarExStyle', () {
    test('ẩn: gắn TOOLWINDOW, gỡ APPWINDOW, giữ cờ khác', () {
      expect(
        taskbarExStyle(wsExAppWindow, hiddenFromTaskbar: true),
        wsExToolWindow,
      );
      // 0x00080000 (WS_EX_LAYERED) phải còn nguyên sau khi đổi.
      expect(
        taskbarExStyle(wsExAppWindow | 0x00080000, hiddenFromTaskbar: true),
        wsExToolWindow | 0x00080000,
      );
      expect(taskbarExStyle(0, hiddenFromTaskbar: true), wsExToolWindow);
    });

    test('hiện: gắn APPWINDOW, gỡ TOOLWINDOW, giữ cờ khác', () {
      expect(
        taskbarExStyle(wsExToolWindow, hiddenFromTaskbar: false),
        wsExAppWindow,
      );
      expect(
        taskbarExStyle(wsExToolWindow | 0x00080000, hiddenFromTaskbar: false),
        wsExAppWindow | 0x00080000,
      );
      expect(taskbarExStyle(0, hiddenFromTaskbar: false), wsExAppWindow);
    });

    test('áp 2 lần vẫn vậy (idempotent)', () {
      final hiddenOnce = taskbarExStyle(0x00080000, hiddenFromTaskbar: true);
      expect(taskbarExStyle(hiddenOnce, hiddenFromTaskbar: true), hiddenOnce);
      final shownOnce = taskbarExStyle(hiddenOnce, hiddenFromTaskbar: false);
      expect(taskbarExStyle(shownOnce, hiddenFromTaskbar: false), shownOnce);
    });
  });

  group('formatTaskbarDiagnosticLine', () {
    test('đã ẩn / đang hiện / chưa đọc được', () {
      expect(formatTaskbarDiagnosticLine(true), 'Taskbar: đã ẩn nút app');
      expect(formatTaskbarDiagnosticLine(false), 'Taskbar: đang hiện nút app');
      expect(formatTaskbarDiagnosticLine(null), 'Taskbar: chưa đọc được');
    });
  });
}
