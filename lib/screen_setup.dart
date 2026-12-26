// Điều khiển cửa sổ app — 2 chế độ, 1 cửa sổ duy nhất:
//
//  - CHIẾU (mặc định khi mở app): cửa sổ không khung, đặt đúng khít
//    rect màn chiếu (màn phụ, hoặc màn user chọn: auto/1/2), hiện
//    slideshow toàn màn hình trên tivi.
//  - CÀI ĐẶT: cửa sổ có thanh tiêu đề bình thường, nhỏ gọn (~540px),
//    đặt ở GIỮA MÀN HÌNH CHÍNH (máy tính) để anh thao tác.
//
// Chuyển chế độ: Esc (hoặc chuột phải) lúc đang chiếu -> Cài đặt ở
// màn máy tính. Nút X lúc đang ở Cài đặt -> quay lại CHIẾU trên
// tivi (không tắt, không thu xuống khay). Bấm Lưu -> cũng quay lại
// CHIẾU trên tivi. Thu xuống khay thì ẩn hẳn cửa sổ (tivi tối).
// Click trái icon khay -> mở lại CÀI ĐẶT trên màn máy tính.
//
// Taskbar (29/11): đang CHIẾU thì ẩn nút app khỏi thanh taskbar +
// Alt+Tab (WS_EX_TOOLWINDOW) để nhân viên không bấm nhầm; đang CÀI
// ĐẶT thì hiện lại nút app (WS_EX_APPWINDOW). Chỉ ẩn nút taskbar —
// tiến trình vẫn hiện trong Task Manager như mọi app (không ẩn
// kiểu rootkit).
//
// QUAN TRỌNG (29/11, bản 15): tọa độ màn hình + đặt cửa sổ KHÔNG
// dùng screen_retriever/window_manager nữa — screen_retriever trả
// tọa độ đã qua lớp chuyển đổi (màn 2 "tại (341,0)" trong khi thực
// tế bắt đầu ở x=1024), làm cửa sổ tách đôi 2 màn dù app tưởng đã
// khít. Từ giờ đọc màn hình + dời cửa sổ đều bằng Win32 thật
// (lib/win32_display.dart: EnumDisplayDevices/EnumDisplaySettings
// + MoveWindow/GetWindowRect) — cùng 1 hệ tọa độ vật lý.
// window_manager chỉ còn làm: chờ cửa sổ sẵn sàng, đổi khung/không
// khung, hiện/ẩn/focus, chặn đóng (cho khay).
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

import 'display_geometry.dart';
import 'slideshow_logic.dart';
import 'win32_display.dart';

/// 2 chế độ của 1 cửa sổ duy nhất.
enum WindowMode { present, settings }

/// Chế độ hiện tại — SlideshowScreen lắng nghe để đổi giao diện,
/// TrayController đọc để quyết định khi bấm X / icon khay.
final ValueNotifier<WindowMode> windowModeNotifier = ValueNotifier<WindowMode>(
  WindowMode.present,
);

/// Chế độ màn chiếu đang dùng — main() và Cài đặt ghi vào đây, lần
/// hiện lại từ khay (không biết settings) thì dùng lại giá trị này.
String currentDisplayMode = displayModeAuto;

/// Chỉ số màn chiếu lần gần nhất (0 = màn đầu tiên). Chẩn đoán hiện
/// cho user biết app đang chiếu ở màn nào.
int currentPresentDisplayIndex = 0;

/// Lấy danh sách màn hình Win32 thật cho Cài đặt (mục "Màn hình
/// hiển thị") và chẩn đoán. Lỗi thì trả về rỗng.
Future<List<WinDisplayInfo>> fetchDisplays() async {
  try {
    return await fetchWin32Displays();
  } catch (_) {
    return const [];
  }
}

/// Dữ liệu chẩn đoán màn hình cho Cài đặt: danh sách màn hình Win32
/// thật + vị trí cửa sổ thật (GetWindowRect) + chế độ hiện tại +
/// trạng thái ẩn/hiện nút app trên taskbar. Mục nào lỗi thì để
/// trống mục đó, không ném lỗi lên Cài đặt.
class DisplayDiagnostics {
  final List<WinDisplayInfo> displays;
  final Rect? windowBounds;
  final WindowMode mode;
  final int presentDisplayIndex;
  final bool? taskbarHidden;
  const DisplayDiagnostics({
    required this.displays,
    required this.windowBounds,
    required this.mode,
    required this.presentDisplayIndex,
    required this.taskbarHidden,
  });
}

Future<DisplayDiagnostics> fetchDisplayDiagnostics() async {
  List<WinDisplayInfo> displays = const [];
  Rect? bounds;
  bool? taskbarHidden;
  try {
    displays = await fetchWin32Displays();
  } catch (_) {}
  try {
    bounds = await getAppWindowRect();
  } catch (_) {}
  try {
    taskbarHidden = await isTaskbarHidden();
  } catch (_) {}
  return DisplayDiagnostics(
    displays: displays,
    windowBounds: bounds,
    mode: windowModeNotifier.value,
    presentDisplayIndex: currentPresentDisplayIndex,
    taskbarHidden: taskbarHidden,
  );
}

/// Dòng chế độ trong chẩn đoán, ví dụ:
/// "Chế độ: Đang chiếu trên Màn 2" / "Chế độ: Đang cài đặt".
String formatModeDiagnosticLine(WindowMode mode, int presentIndex) {
  if (mode == WindowMode.settings) return 'Chế độ: Đang cài đặt';
  return 'Chế độ: Đang chiếu trên Màn ${presentIndex + 1}';
}

/// Đưa cửa sổ về chế độ CHIẾU: không khung, đặt đúng khít rect màn
/// chiếu bằng MoveWindow (Win32), rồi hiện + focus.
/// Trả về chỉ số màn chiếu đã chọn (0 = màn đầu tiên).
/// displayMode: 'auto' (màn phụ) hoặc '1'/'2'... (màn số đó).
/// Gọi không truyền displayMode thì dùng lại chế độ đã ghi trước
/// đó (để lần hiện lại từ khay không cần biết settings).
///
/// Trình tự bắt buộc:
/// 1. waitUntilReadyToShow() — chờ cửa sổ native sẵn sàng;
/// 2. setTitle + setAsFrameless() (bỏ khung) TRƯỚC khi dời —
///    đổi khung sau khi dời sẽ làm Windows tính lại vị trí;
/// 3. show() rồi MoveWindow sang rect màn đích (Win32, có kiểm
///    chứng bằng GetWindowRect bên trong moveAppWindow);
/// 4. focus + ghi chế độ.
Future<int> enterPresentMode({String? displayMode}) async {
  if (displayMode != null) currentDisplayMode = displayMode;
  final mode = currentDisplayMode;
  try {
    await windowManager.waitUntilReadyToShow();
    await windowManager.setTitle(appWindowTitle);
    try {
      await windowManager.setAsFrameless();
    } catch (_) {}
    await windowManager.show();
    if (Platform.isWindows) {
      final displays = await fetchWin32Displays();
      if (displays.isNotEmpty) {
        final targetIndex = pickTargetDisplayIndex(displays, mode);
        currentPresentDisplayIndex = targetIndex;
        await moveAppWindow(displays[targetIndex].rect);
      }
      // Đang chiếu trên tivi thì ẩn nút app khỏi taskbar + Alt+Tab
      // (WS_EX_TOOLWINDOW) để nhân viên không bấm nhầm. Slide vẫn
      // chiếu bình thường; mở lại Cài đặt bằng icon khay hệ thống.
      await setTaskbarVisibility(hidden: true);
    }
    await windowManager.focus();
  } catch (_) {
    // Lỗi gì cũng hiện cửa sổ lên, app không bao giờ mở mà
    // không thấy cửa sổ.
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }
  windowModeNotifier.value = WindowMode.present;
  return currentPresentDisplayIndex;
}

/// Đưa cửa sổ về chế độ CÀI ĐẶT: có thanh tiêu đề bình thường, nhỏ
/// gọn, đặt ở GIỮA MÀN HÌNH CHÍNH (máy tính) bằng MoveWindow
/// (Win32), rồi hiện + focus. Cài đặt luôn ở màn chính, không theo
/// màn chiếu đã chọn.
Future<void> enterSettingsMode() async {
  try {
    await windowManager.waitUntilReadyToShow();
    await windowManager.setTitle(appWindowTitle);
    try {
      await windowManager.setTitleBarStyle(TitleBarStyle.normal);
    } catch (_) {}
    await windowManager.show();
    if (Platform.isWindows) {
      final displays = await fetchWin32Displays();
      final primary = primaryDisplay(displays);
      if (primary != null) {
        await moveAppWindow(centeredSettingsRect(primary));
      }
      // Cài đặt mở trên màn máy tính cho anh thao tác thì hiện lại
      // nút app trên taskbar (WS_EX_APPWINDOW) để anh tìm/thấy nó.
      await setTaskbarVisibility(hidden: false);
    }
    await windowManager.focus();
  } catch (_) {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }
  windowModeNotifier.value = WindowMode.settings;
}
