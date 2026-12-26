// Hình học màn hình — HÀM THUẦN, không gọi Win32, không động vào
// cửa sổ thật, để test gọi trực tiếp được trên mọi máy (kể cả Linux).
//
// BỐI CẢNH (29/11, bản 15): tọa độ màn hình mà screen_retriever trả
// về KHÔNG khớp hệ tọa độ Windows dùng để đặt cửa sổ. Trên máy anh:
// Màn 1 1024×768 tại (0,0) chính, Màn 2 1280×720 "tại (341,0)" theo
// screen_retriever — nhưng thực tế màn 2 bắt đầu ở x=1024 (sai tỉ
// lệ đúng ~3 lần: 341×3 = 1023). App đặt cửa sổ ở (341,0,1280×720)
// tưởng đã khít màn 2, nhưng Windows đặt nó tách đôi: nửa trên màn
// máy tính, nửa nhỏ trên tivi. Mọi cách sửa dùng screen_retriever
// + window_manager đều tiếp tục sai trên máy này, vì đầu vào đã
// sai. Từ giờ tọa độ màn hình + đặt cửa sổ đều lấy từ Win32 thật
// (EnumDisplayDevices/EnumDisplaySettings cho rect vật lý,
// MoveWindow cho đặt cửa sổ) — cùng 1 hệ tọa độ, không qua lớp
// chuyển đổi nào. File này chỉ chứa logic thuần trên các rect đó.
import 'dart:ui';

import 'slideshow_logic.dart';

/// 1 màn hình theo Win32 thật: rect vật lý (pixel) trong không gian
/// ảo của Windows + có phải màn chính không. deviceName là tên
/// thiết bị dạng `\\.\DISPLAY1` (để gọi EnumDisplaySettings).
class WinDisplayInfo {
  final String deviceName;
  final int x;
  final int y;
  final int width;
  final int height;
  final bool isPrimary;

  const WinDisplayInfo({
    required this.deviceName,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.isPrimary,
  });

  /// Rect đầy đủ của màn hình trong tọa độ Windows.
  Rect get rect => Rect.fromLTWH(
    x.toDouble(),
    y.toDouble(),
    width.toDouble(),
    height.toDouble(),
  );
}

/// Chọn màn CHIẾU theo chế độ người dùng chọn:
/// 'auto' -> màn đầu tiên KHÔNG phải màn chính (màn phụ);
/// '1'/'2'... -> màn số đó (đánh từ 1);
/// chỉ 1 màn, không có màn nào, số ngoài tầm, sai định dạng,
/// hoặc không xác định được màn chính -> về 'auto' (màn thứ 2
/// nếu có, không thì màn đầu tiên).
int pickTargetDisplayIndex(List<WinDisplayInfo> displays, String displayMode) {
  if (displays.isEmpty) return 0;
  if (displays.length == 1) return 0;
  if (displayMode != displayModeAuto) {
    final n = int.tryParse(displayMode);
    if (n != null && n >= 1 && n <= displays.length) return n - 1;
  }
  for (var i = 0; i < displays.length; i++) {
    if (!displays[i].isPrimary) return i;
  }
  return 1;
}

/// Màn chính trong danh sách (màn có isPrimary), không có thì màn
/// đầu tiên, không có màn nào thì null. Cài đặt luôn mở trên màn
/// chính — không theo màn chiếu đã chọn.
WinDisplayInfo? primaryDisplay(List<WinDisplayInfo> displays) {
  if (displays.isEmpty) return null;
  for (final d in displays) {
    if (d.isPrimary) return d;
  }
  return displays.first;
}

/// Khung cửa sổ Cài đặt: rộng [width], cao [height] (nhưng không
/// quá [maxHeightFraction] chiều cao màn chính), đặt ở GIỮA màn
/// chính. Đây là cửa sổ nhỏ riêng trên màn máy tính, không phải
/// popup phủ trên slideshow nữa.
Rect centeredSettingsRect(
  WinDisplayInfo primary, {
  int width = 540,
  int height = 760,
  double maxHeightFraction = 0.9,
}) {
  final w = width > primary.width ? primary.width : width;
  final maxH = (primary.height * maxHeightFraction).round();
  final h = height > maxH ? maxH : height;
  final left = primary.x + (primary.width - w) ~/ 2;
  final top = primary.y + (primary.height - h) ~/ 2;
  return Rect.fromLTWH(
    left.toDouble(),
    top.toDouble(),
    w.toDouble(),
    h.toDouble(),
  );
}

/// Nhãn 1 màn hình trong Cài đặt: "Màn 2 — 1280×720".
String displayLabel(WinDisplayInfo d, int index) {
  return 'Màn ${index + 1} — ${d.width}×${d.height}'
      '${d.isPrimary ? ' · màn chính' : ''}';
}

/// 1 dòng chẩn đoán cho 1 màn hình, ví dụ:
/// "Màn 2 — 1280×720 tại (1024, 0)".
String formatDisplayDiagnosticLine(WinDisplayInfo d, int index) {
  return 'Màn ${index + 1} — ${d.width}×${d.height} tại (${d.x}, ${d.y})'
      '${d.isPrimary ? ' · chính' : ''}';
}

/// Dòng vị trí cửa sổ hiện tại, ví dụ:
/// "Cửa sổ đang ở (1024, 0, 1280×720)".
/// Không đọc được thì báo rõ, không bịa số.
String formatWindowBoundsLine(Rect? bounds) {
  if (bounds == null) return 'Cửa sổ: chưa đọc được vị trí';
  return 'Cửa sổ đang ở (${bounds.left.toInt()}, ${bounds.top.toInt()}, '
      '${bounds.width.toInt()}×${bounds.height.toInt()})';
}

/// Cờ extended window style (WinUser.h) quyết định nút app có hiện
/// trên thanh taskbar / Alt+Tab không:
/// - WS_EX_APPWINDOW (0x00040000): hiện nút app trên taskbar.
/// - WS_EX_TOOLWINDOW (0x00000080): KHÔNG hiện trên taskbar lẫn
///   Alt+Tab (cửa sổ công cụ). Dùng cho chế độ CHIẾU để nhân viên
///   không bấm nhầm vào nút app trên thanh taskbar; chế độ CÀI ĐẶT
///   thì hiện lại bình thường để anh tìm/thao tác được.
/// LƯU Ý: đây chỉ ẩn nút trên taskbar, KHÔNG ẩn tiến trình khỏi
/// Task Manager — Task Manager liệt kê mọi tiến trình đang chạy,
/// không có cách ẩn hợp lệ nào (chỉ có kiểu rootkit mới làm).
const int wsExToolWindow = 0x00000080;
const int wsExAppWindow = 0x00040000;

/// Tính extended style mới từ style cũ theo chế độ ẩn/hiện taskbar.
/// Hàm thuần để test được trên mọi máy (không gọi Win32).
/// - hiddenFromTaskbar=true: gắn TOOLWINDOW, gỡ APPWINDOW.
/// - false: gắn APPWINDOW, gỡ TOOLWINDOW.
/// Các cờ khác trong style cũ được giữ nguyên.
int taskbarExStyle(int currentExStyle, {required bool hiddenFromTaskbar}) {
  if (hiddenFromTaskbar) {
    return (currentExStyle | wsExToolWindow) & ~wsExAppWindow;
  }
  return (currentExStyle | wsExAppWindow) & ~wsExToolWindow;
}

/// Dòng chẩn đoán trạng thái taskbar, ví dụ:
/// "Taskbar: đã ẩn nút app" / "Taskbar: đang hiện nút app".
String formatTaskbarDiagnosticLine(bool? hidden) {
  if (hidden == null) return 'Taskbar: chưa đọc được';
  return hidden ? 'Taskbar: đã ẩn nút app' : 'Taskbar: đang hiện nút app';
}

/// true khi cửa sổ đang nằm đúng khung đích (sai số [tolerance] px
/// do làm tròn). Dùng để kiểm chứng sau khi MoveWindow.
bool rectMatchesTarget(Rect actual, Rect target, {int tolerance = 4}) {
  return (actual.left - target.left).abs() <= tolerance &&
      (actual.top - target.top).abs() <= tolerance &&
      (actual.width - target.width).abs() <= tolerance &&
      (actual.height - target.height).abs() <= tolerance;
}
