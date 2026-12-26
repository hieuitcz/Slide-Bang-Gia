// Win32 THẬT qua FFI — liệt kê màn hình + dời cửa sổ bằng cùng 1
// hệ tọa độ vật lý của Windows (EnumDisplayDevices /
// EnumDisplaySettings / MoveWindow / GetWindowRect). Đây là cách
// sửa triệt để lỗi tách màn ở bản 15: screen_retriever trả tọa độ
// đã qua lớp chuyển đổi (màn 2 "tại (341,0)" trong khi thực tế bắt
// đầu ở x=1024), còn Win32 trả đúng rect vật lý.
//
// LƯU Ý KỸ THUẬT — vì sao KHÔNG dùng package win32 mà tự viết
// binding FFI tối thiểu ở đây (đã kiểm chứng trên máy này):
//  - win32 5.15.0 nạp user32.dll bằng top-level
//    `final _user32 = DynamicLibrary.open('user32.dll')`
//    (win32-5.15.0/lib/src/functions.dart:7) — import thường sẽ
//    crash ngay lúc nạp trên Linux, kể cả `flutter test`.
//  - Import win32 dạng deferred cũng không được: Dart cấm dùng
//    kiểu của thư viện deferred trong khai báo/cast
//    (`calloc<win32.DISPLAY_DEVICE>()` báo lỗi
//    type_annotation_deferred_class) — đúng chỗ cần dùng nhất.
// Vì vậy file này tự định nghĩa struct + hàm Win32 cần dùng bằng
// dart:ffi, với DynamicLibrary nạp LAZY (biến top-level trong Dart
// vốn khởi tạo lười — chỉ mở user32.dll khi hàm đầu tiên chạy trên
// Windows). Trên máy khác (test/Linux) mọi hàm public trả về rỗng/false mà không chạm
// vào DLL. Layout struct đối chiếu đúng từng trường với
// win32-5.15.0/lib/src/structs.g.dart (DISPLAY_DEVICE 840 byte,
// DEVMODE 220 byte, RECT 16 byte).
import 'dart:ffi';
import 'dart:io';
import 'dart:ui';

import 'package:ffi/ffi.dart';

import 'display_geometry.dart';

/// Tên lớp cửa sổ của Flutter trên Windows (xem
/// windows/runner/win32_window.cpp: kWindowClassName). Tìm cửa sổ
/// theo tên lớp thì không phụ thuộc tiêu đề cửa sổ (tiêu đề lúc
/// mới mở là "Slide Bang Gia", sau khi window_manager đặt lại là
/// "Slide Bảng Giá").
const String flutterWindowClassName = 'FLUTTER_RUNNER_WIN32_WINDOW';

/// Tiêu đề cửa sổ app (window_manager đặt lúc mở app).
const String appWindowTitle = 'Slide Bảng Giá';

/// Cờ StateFlags của DISPLAY_DEVICE (xem WinUser.h).
const int _displayDeviceAttachedToDesktop = 0x00000001;
const int _displayDevicePrimaryDevice = 0x00000004;

/// Chế độ hiện tại cho EnumDisplaySettings (ENUM_CURRENT_SETTINGS).
const int _enumCurrentSettings = 0xFFFFFFFF;

/// nCmdShow cho ShowWindow: hiện cửa sổ.
const int _swShow = 5;

// ------------------------------------------------------------------
// Struct Win32 (layout đối chiếu win32-5.15.0 structs.g.dart).
// ------------------------------------------------------------------

/// DISPLAY_DEVICEW — 840 byte.
base class _DisplayDevice extends Struct {
  @Uint32()
  external int cb;

  @Array(32)
  external Array<Uint16> deviceName;

  @Array(128)
  external Array<Uint16> deviceString;

  @Uint32()
  external int stateFlags;

  @Array(128)
  external Array<Uint16> deviceId;

  @Array(128)
  external Array<Uint16> deviceKey;
}

/// Phần hợp (union) trong DEVMODE: dmPosition (POINTL) + 2 DWORD.
/// 16 byte, bắt đầu ở offset 76 trong DEVMODE.
base class _DevModePosition extends Struct {
  @Int32()
  external int x;

  @Int32()
  external int y;

  @Uint32()
  external int displayOrientation;

  @Uint32()
  external int displayFixedOutput;
}

/// DEVMODEW — 220 byte.
base class _DevMode extends Struct {
  @Array(32)
  external Array<Uint16> deviceName;

  @Uint16()
  external int specVersion;

  @Uint16()
  external int driverVersion;

  @Uint16()
  external int size;

  @Uint16()
  external int driverExtra;

  @Uint32()
  external int fields;

  external _DevModePosition position;

  @Uint16()
  external int color;

  @Uint16()
  external int duplex;

  @Int16()
  external int yResolution;

  @Uint16()
  external int ttOption;

  @Uint16()
  external int collate;

  @Array(32)
  external Array<Uint16> formName;

  @Uint16()
  external int logPixels;

  @Uint32()
  external int bitsPerPel;

  @Uint32()
  external int pelsWidth;

  @Uint32()
  external int pelsHeight;

  @Uint32()
  external int displayFlags;

  @Uint32()
  external int displayFrequency;

  @Uint32()
  external int icmMethod;

  @Uint32()
  external int icmIntent;

  @Uint32()
  external int mediaType;

  @Uint32()
  external int ditherType;

  @Uint32()
  external int reserved1;

  @Uint32()
  external int reserved2;

  @Uint32()
  external int panningWidth;

  @Uint32()
  external int panningHeight;
}

/// RECT — 16 byte.
base class _Rect extends Struct {
  @Int32()
  external int left;

  @Int32()
  external int top;

  @Int32()
  external int right;

  @Int32()
  external int bottom;
}

// ------------------------------------------------------------------
// Nạp user32.dll LAZY — biến top-level trong Dart khởi tạo lười,
// chỉ mở khi hàm Win32 đầu tiên chạy trên Windows. Nhờ vậy import
// file này trên Linux/test không chạm vào DLL.
// ------------------------------------------------------------------

final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');

final int Function(
  Pointer<Utf16> lpDevice,
  int iDevNum,
  Pointer<_DisplayDevice> lpDisplayDevice,
  int dwFlags,
)
_enumDisplayDevices = _user32
    .lookupFunction<
      Int32 Function(Pointer<Utf16>, Uint32, Pointer<_DisplayDevice>, Uint32),
      int Function(Pointer<Utf16>, int, Pointer<_DisplayDevice>, int)
    >('EnumDisplayDevicesW');

final int Function(
  Pointer<Utf16> lpszDeviceName,
  int iModeNum,
  Pointer<_DevMode> lpDevMode,
)
_enumDisplaySettings = _user32
    .lookupFunction<
      Int32 Function(Pointer<Utf16>, Uint32, Pointer<_DevMode>),
      int Function(Pointer<Utf16>, int, Pointer<_DevMode>)
    >('EnumDisplaySettingsW');

final int Function(Pointer<Utf16> lpClassName, Pointer<Utf16> lpWindowName)
_findWindow = _user32
    .lookupFunction<
      IntPtr Function(Pointer<Utf16>, Pointer<Utf16>),
      int Function(Pointer<Utf16>, Pointer<Utf16>)
    >('FindWindowW');

final int Function(
  int hWnd,
  int x,
  int y,
  int nWidth,
  int nHeight,
  int bRepaint,
)
_moveWindow = _user32
    .lookupFunction<
      Int32 Function(IntPtr, Int32, Int32, Int32, Int32, Int32),
      int Function(int, int, int, int, int, int)
    >('MoveWindow');

final int Function(int hWnd, Pointer<_Rect> lpRect) _getWindowRect = _user32
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<_Rect>),
      int Function(int, Pointer<_Rect>)
    >('GetWindowRect');

final int Function(int hWnd, int nCmdShow) _showWindow = _user32
    .lookupFunction<Int32 Function(IntPtr, Int32), int Function(int, int)>(
      'ShowWindow',
    );

final int Function(int hWnd) _setForegroundWindow = _user32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
      'SetForegroundWindow',
    );

/// Chỉ số Get/SetWindowLongPtr cho extended window style.
const int _gwlExStyle = -20;

/// Cờ SetWindowPos: giữ nguyên thứ tự z / không kích hoạt cửa sổ /
/// tính lại khung sau khi đổi style.
const int _swpNoZOrder = 0x0004;
const int _swpNoActivate = 0x0010;
const int _swpFrameChanged = 0x0020;

final int Function(int hWnd, int nIndex) _getWindowLongPtr = _user32
    .lookupFunction<IntPtr Function(IntPtr, Int32), int Function(int, int)>(
      'GetWindowLongPtrW',
    );

final int Function(int hWnd, int nIndex, int dwNewLong) _setWindowLongPtr =
    _user32.lookupFunction<
      IntPtr Function(IntPtr, Int32, IntPtr),
      int Function(int, int, int)
    >('SetWindowLongPtrW');

final int Function(
  int hWnd,
  int hWndInsertAfter,
  int x,
  int y,
  int cx,
  int cy,
  int uFlags,
)
_setWindowPos = _user32
    .lookupFunction<
      Int32 Function(IntPtr, IntPtr, Int32, Int32, Int32, Int32, Uint32),
      int Function(int, int, int, int, int, int, int)
    >('SetWindowPos');

/// Kích thước (byte) các struct Win32 dùng ở đây — test kiểm chứng
/// layout khớp Windows thật (DISPLAY_DEVICE 840, DEVMODE 220,
/// RECT 16). Chỉ tính toán, không chạm DLL nên chạy được trên Linux.
Map<String, int> win32StructSizes() => {
  'DISPLAY_DEVICE': sizeOf<_DisplayDevice>(),
  'DEVMODE': sizeOf<_DevMode>(),
  'RECT': sizeOf<_Rect>(),
};

/// Đọc chuỗi UTF-16 có kết thúc 0 trong struct thành String Dart.
String _readUtf16Array(Array<Uint16> array, int maxLength) {
  final codes = <int>[];
  for (var i = 0; i < maxLength; i++) {
    final code = array[i];
    if (code == 0) break;
    codes.add(code);
  }
  return String.fromCharCodes(codes);
}

/// Liệt kê màn hình thật bằng EnumDisplayDevices +
/// EnumDisplaySettings (chế độ hiện tại): rect vật lý + màn chính.
/// Chỉ lấy màn đang gắn với desktop. Lỗi / không phải Windows thì
/// trả về rỗng.
Future<List<WinDisplayInfo>> fetchWin32Displays() async {
  if (!Platform.isWindows) return const [];
  final displays = <WinDisplayInfo>[];
  try {
    for (var i = 0; i < 16; i++) {
      final device = calloc<_DisplayDevice>();
      try {
        device.ref.cb = sizeOf<_DisplayDevice>();
        if (_enumDisplayDevices(nullptr, i, device, 0) == 0) break;
        final flags = device.ref.stateFlags;
        if ((flags & _displayDeviceAttachedToDesktop) == 0) continue;
        final name = _readUtf16Array(device.ref.deviceName, 32);
        final isPrimary = (flags & _displayDevicePrimaryDevice) != 0;
        final mode = calloc<_DevMode>();
        try {
          mode.ref.size = sizeOf<_DevMode>();
          final namePtr = name.toNativeUtf16();
          try {
            if (_enumDisplaySettings(namePtr, _enumCurrentSettings, mode) ==
                0) {
              continue;
            }
          } finally {
            calloc.free(namePtr);
          }
          displays.add(
            WinDisplayInfo(
              deviceName: name,
              x: mode.ref.position.x,
              y: mode.ref.position.y,
              width: mode.ref.pelsWidth,
              height: mode.ref.pelsHeight,
              isPrimary: isPrimary,
            ),
          );
        } finally {
          calloc.free(mode);
        }
      } finally {
        calloc.free(device);
      }
    }
  } catch (_) {
    // Lỗi Win32 thì trả những gì đọc được (có thể rỗng).
  }
  return displays;
}

/// Tìm cửa sổ app (HWND) theo tên lớp Flutter, dự phòng theo tiêu
/// đề. Không thấy thì trả 0. Thử lại vài lần vì lúc mới mở app
/// cửa sổ có thể chưa kịp xuất hiện.
Future<int> findAppWindowHandle() async {
  if (!Platform.isWindows) return 0;
  try {
    for (var attempt = 0; attempt < 10; attempt++) {
      final classPtr = flutterWindowClassName.toNativeUtf16();
      int hwnd;
      try {
        hwnd = _findWindow(classPtr, nullptr);
      } finally {
        calloc.free(classPtr);
      }
      if (hwnd != 0) return hwnd;
      final titlePtr = appWindowTitle.toNativeUtf16();
      try {
        hwnd = _findWindow(nullptr, titlePtr);
      } finally {
        calloc.free(titlePtr);
      }
      if (hwnd != 0) return hwnd;
      await Future.delayed(const Duration(milliseconds: 150));
    }
  } catch (_) {}
  return 0;
}

/// Rect thật của cửa sổ app (GetWindowRect). Không đọc được /
/// không phải Windows thì null.
Future<Rect?> getAppWindowRect() async {
  if (!Platform.isWindows) return null;
  try {
    final hwnd = await findAppWindowHandle();
    if (hwnd == 0) return null;
    final rect = calloc<_Rect>();
    try {
      if (_getWindowRect(hwnd, rect) == 0) return null;
      return Rect.fromLTRB(
        rect.ref.left.toDouble(),
        rect.ref.top.toDouble(),
        rect.ref.right.toDouble(),
        rect.ref.bottom.toDouble(),
      );
    } finally {
      calloc.free(rect);
    }
  } catch (_) {
    return null;
  }
}

/// Dời cửa sổ app tới đúng khung [target] bằng MoveWindow (cùng hệ
/// tọa độ Win32 với rect màn hình), hiện lên + đưa lên trước, rồi
/// đọc lại GetWindowRect để kiểm chứng. Chưa khớp thì dời lại 1
/// lần. Trả true khi cửa sổ đang ở đúng khung đích.
Future<bool> moveAppWindow(Rect target) async {
  if (!Platform.isWindows) return false;
  try {
    final hwnd = await findAppWindowHandle();
    if (hwnd == 0) return false;
    for (var attempt = 0; attempt < 2; attempt++) {
      _moveWindow(
        hwnd,
        target.left.toInt(),
        target.top.toInt(),
        target.width.toInt(),
        target.height.toInt(),
        1,
      );
      _showWindow(hwnd, _swShow);
      _setForegroundWindow(hwnd);
      await Future.delayed(const Duration(milliseconds: 300));
      final now = await getAppWindowRect();
      if (now != null && rectMatchesTarget(now, target)) return true;
    }
  } catch (_) {}
  return false;
}

/// Đọc extended style hiện tại của cửa sổ app. Không đọc được /
/// không phải Windows thì null.
Future<int?> _getAppWindowExStyle() async {
  if (!Platform.isWindows) return null;
  try {
    final hwnd = await findAppWindowHandle();
    if (hwnd == 0) return null;
    return _getWindowLongPtr(hwnd, _gwlExStyle);
  } catch (_) {
    return null;
  }
}

/// true khi cửa sổ app đang ẩn khỏi taskbar (có WS_EX_TOOLWINDOW,
/// không có WS_EX_APPWINDOW). Không đọc được thì null.
Future<bool?> isTaskbarHidden() async {
  final exStyle = await _getAppWindowExStyle();
  if (exStyle == null) return null;
  return (exStyle & wsExToolWindow) != 0 && (exStyle & wsExAppWindow) == 0;
}

/// Ẩn/hiện nút app trên thanh taskbar + Alt+Tab bằng extended style:
/// - hidden=true: gắn WS_EX_TOOLWINDOW, gỡ WS_EX_APPWINDOW.
/// - hidden=false: ngược lại (gắn APPWINDOW, gỡ TOOLWINDOW).
/// Sau khi đổi style thì gọi SetWindowPos(SWAP_FRAMECHANGED) với
/// đúng rect hiện tại (đọc bằng GetWindowRect) để Windows áp dụng
/// ngay mà không dời/đổi kích thước cửa sổ. Trả true khi style sau
/// cùng đúng như yêu cầu. Không phải Windows / không tìm thấy cửa
/// sổ thì false.
///
/// Chỉ ẩn NÚT trên taskbar — tiến trình vẫn hiện trong Task Manager
/// như mọi app khác (không có cách ẩn hợp lệ nào, không làm kiểu
/// rootkit).
Future<bool> setTaskbarVisibility({required bool hidden}) async {
  if (!Platform.isWindows) return false;
  try {
    final hwnd = await findAppWindowHandle();
    if (hwnd == 0) return false;
    final current = _getWindowLongPtr(hwnd, _gwlExStyle);
    final next = taskbarExStyle(current, hiddenFromTaskbar: hidden);
    if (next != current) {
      _setWindowLongPtr(hwnd, _gwlExStyle, next);
    }
    // Áp dụng style mới với đúng rect hiện tại.
    final rect = calloc<_Rect>();
    try {
      if (_getWindowRect(hwnd, rect) != 0) {
        _setWindowPos(
          hwnd,
          0,
          rect.ref.left,
          rect.ref.top,
          rect.ref.right - rect.ref.left,
          rect.ref.bottom - rect.ref.top,
          _swpNoZOrder | _swpNoActivate | _swpFrameChanged,
        );
      }
    } finally {
      calloc.free(rect);
    }
    await Future.delayed(const Duration(milliseconds: 100));
    final after = _getWindowLongPtr(hwnd, _gwlExStyle);
    return taskbarExStyle(after, hiddenFromTaskbar: hidden) == after;
  } catch (_) {
    return false;
  }
}
