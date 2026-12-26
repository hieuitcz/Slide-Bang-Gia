// Hàm thuần của slideshow — đều là top-level, ngoài class, để test
// gọi trực tiếp được. Không động vào UI hay màn hình ở đây.
import 'dart:convert';
import 'dart:io';

/// Đuôi file ảnh chấp nhận (so sánh chữ thường).
const Set<String> imageExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.webp',
  '.bmp',
  '.gif',
};

/// Số giây mỗi ảnh: mặc định 10, cho phép 3–60.
const int defaultSecondsPerImage = 10;
const int minSecondsPerImage = 3;
const int maxSecondsPerImage = 60;

/// Thư mục ảnh mặc định: %USERPROFILE%\Pictures\BangGia.
String defaultImageFolder(String userProfile) {
  final home = userProfile.isEmpty ? Directory.current.path : userProfile;
  return '$home\\Pictures\\BangGia';
}

/// true khi đường dẫn là file ảnh theo đuôi (không phân biệt hoa/thường).
bool isImageFile(String path) {
  final lower = path.toLowerCase();
  final dot = lower.lastIndexOf('.');
  if (dot < 0) return false;
  return imageExtensions.contains(lower.substring(dot));
}

/// Rút gọn đường dẫn dài về 1 dòng có "..." ở giữa để hiện trong
/// Cài đặt: giữ phần đầu (ổ đĩa + thư mục đầu) và phần cuối (tên
/// thư mục), cắt phần giữa. Ngắn hơn giới hạn thì giữ nguyên.
String shortenMiddle(String text, {int maxLength = 42}) {
  if (text.length <= maxLength) return text;
  final keep = maxLength - 3;
  final head = (keep * 2) ~/ 3;
  final tail = keep - head;
  return '${text.substring(0, head)}...${text.substring(text.length - tail)}';
}

/// Liệt kê file ảnh trong thư mục (không đệ quy), xếp theo tên.
/// Thư mục không có / không đọc được thì trả về danh sách rỗng,
/// không bao giờ ném lỗi.
List<File> listImageFiles(Directory dir) {
  try {
    if (!dir.existsSync()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => isImageFile(f.path))
        .toList();
    files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    return files;
  } catch (_) {
    return const [];
  }
}

/// Chỉ số ảnh kế tiếp, quay vòng. count <= 0 thì trả 0.
int nextIndex(int current, int count) {
  if (count <= 0) return 0;
  return (current + 1) % count;
}

/// Chỉ số ảnh trước đó, quay vòng. count <= 0 thì trả 0.
int prevIndex(int current, int count) {
  if (count <= 0) return 0;
  return (current - 1 + count) % count;
}

/// Kẹp số giây mỗi ảnh vào 3–60.
int clampSeconds(int value) {
  if (value < minSecondsPerImage) return minSecondsPerImage;
  if (value > maxSecondsPerImage) return maxSecondsPerImage;
  return value;
}

/// Đọc số giây người dùng nhập: số hợp lệ thì kẹp 3–60,
/// không đọc được thì giữ giá trị cũ (fallback).
int parseSeconds(String text, {int fallback = defaultSecondsPerImage}) {
  final value = int.tryParse(text.trim());
  if (value == null) return clampSeconds(fallback);
  return clampSeconds(value);
}

/// Chế độ màn hình: 'auto' = màn phụ (không phải màn chính),
/// '1'/'2'... = màn số đó. JSON cũ chưa có trường này thì về 'auto'.
String parseDisplayMode(dynamic value) {
  if (value is String) {
    if (value == displayModeAuto) return displayModeAuto;
    final n = int.tryParse(value);
    if (n != null && n >= 1) return value;
  }
  return displayModeAuto;
}

/// Chế độ chọn màn hình, dùng chung với screen_setup.dart.
const String displayModeAuto = 'auto';

/// Tỉ giá mặc định của bảng TONY POTRAVINY (26.12.2026).
const double defaultEurBuy = 23.00;
const double defaultEurSell = 24.44;
const double defaultUsdBuy = 20.00;
const double defaultUsdSell = 22.90;
const double defaultGbpBuy = 27.29;
const double defaultGbpSell = 29.29;
const double defaultChfBuy = 25.02;
const double defaultChfSell = 26.45;

/// Đọc tỉ giá người dùng nhập: chấp nhận dấu phẩy hoặc dấu chấm
/// thập phân ("23,5" / "23.5"). Không đọc được hoặc <= 0 thì null.
double? parseRate(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value <= 0) return null;
  return value;
}

/// Hiện tỉ giá kiểu Séc: 2 số thập phân, dấu phẩy ("23,00").
String formatRate(double value) =>
    value.toStringAsFixed(2).replaceAll('.', ',');

/// Ngày hiện trên bảng: dd.MM.yyyy theo ngày hiện tại của máy.
String formatBoardDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d.$m.${date.year}';
}

double _rateFromJson(dynamic value, double fallback) {
  if (value is num && value > 0) return value.toDouble();
  return fallback;
}

/// Cài đặt của app. fromJson chấp nhận thiếu/sai kiểu thì về mặc định.
class AppSettings {
  final String folder;
  final int secondsPerImage;
  final bool autostart;
  final String displayMode;
  final double eurBuy;
  final double eurSell;
  final double usdBuy;
  final double usdSell;
  final double gbpBuy;
  final double gbpSell;
  final double chfBuy;
  final double chfSell;

  const AppSettings({
    required this.folder,
    required this.secondsPerImage,
    required this.autostart,
    this.displayMode = displayModeAuto,
    this.eurBuy = defaultEurBuy,
    this.eurSell = defaultEurSell,
    this.usdBuy = defaultUsdBuy,
    this.usdSell = defaultUsdSell,
    this.gbpBuy = defaultGbpBuy,
    this.gbpSell = defaultGbpSell,
    this.chfBuy = defaultChfBuy,
    this.chfSell = defaultChfSell,
  });

  AppSettings copyWith({
    String? folder,
    int? secondsPerImage,
    bool? autostart,
    String? displayMode,
    double? eurBuy,
    double? eurSell,
    double? usdBuy,
    double? usdSell,
    double? gbpBuy,
    double? gbpSell,
    double? chfBuy,
    double? chfSell,
  }) {
    return AppSettings(
      folder: folder ?? this.folder,
      secondsPerImage: secondsPerImage ?? this.secondsPerImage,
      autostart: autostart ?? this.autostart,
      displayMode: displayMode ?? this.displayMode,
      eurBuy: eurBuy ?? this.eurBuy,
      eurSell: eurSell ?? this.eurSell,
      usdBuy: usdBuy ?? this.usdBuy,
      usdSell: usdSell ?? this.usdSell,
      gbpBuy: gbpBuy ?? this.gbpBuy,
      gbpSell: gbpSell ?? this.gbpSell,
      chfBuy: chfBuy ?? this.chfBuy,
      chfSell: chfSell ?? this.chfSell,
    );
  }

  Map<String, dynamic> toJson() => {
    'folder': folder,
    'secondsPerImage': secondsPerImage,
    'autostart': autostart,
    'displayMode': displayMode,
    'eurBuy': eurBuy,
    'eurSell': eurSell,
    'usdBuy': usdBuy,
    'usdSell': usdSell,
    'gbpBuy': gbpBuy,
    'gbpSell': gbpSell,
    'chfBuy': chfBuy,
    'chfSell': chfSell,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final folder = json['folder'];
    final seconds = json['secondsPerImage'];
    final autostart = json['autostart'];
    return AppSettings(
      folder: folder is String && folder.isNotEmpty
          ? folder
          : defaultImageFolder(Platform.environment['USERPROFILE'] ?? ''),
      secondsPerImage: seconds is int
          ? clampSeconds(seconds)
          : defaultSecondsPerImage,
      autostart: autostart is bool ? autostart : false,
      displayMode: parseDisplayMode(json['displayMode']),
      eurBuy: _rateFromJson(json['eurBuy'], defaultEurBuy),
      eurSell: _rateFromJson(json['eurSell'], defaultEurSell),
      usdBuy: _rateFromJson(json['usdBuy'], defaultUsdBuy),
      usdSell: _rateFromJson(json['usdSell'], defaultUsdSell),
      gbpBuy: _rateFromJson(json['gbpBuy'], defaultGbpBuy),
      gbpSell: _rateFromJson(json['gbpSell'], defaultGbpSell),
      chfBuy: _rateFromJson(json['chfBuy'], defaultChfBuy),
      chfSell: _rateFromJson(json['chfSell'], defaultChfSell),
    );
  }
}

/// Đọc cài đặt từ chuỗi JSON. Chuỗi rỗng/sai thì về mặc định.
AppSettings parseSettingsJson(String text, {String userProfile = ''}) {
  if (text.trim().isEmpty) {
    return AppSettings(
      folder: defaultImageFolder(userProfile),
      secondsPerImage: defaultSecondsPerImage,
      autostart: false,
    );
  }
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) return AppSettings.fromJson(decoded);
  } catch (_) {
    // Rơi xuống mặc định bên dưới.
  }
  return AppSettings(
    folder: defaultImageFolder(userProfile),
    secondsPerImage: defaultSecondsPerImage,
    autostart: false,
  );
}

/// Ghi cài đặt ra chuỗi JSON (để lưu file).
String settingsToJson(AppSettings settings) => jsonEncode(settings.toJson());
