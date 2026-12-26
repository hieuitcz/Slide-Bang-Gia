// Lưu/đọc cài đặt vào file JSON trong thư mục riêng của app này
// (AppData\Roaming\com.hieule\slide_bang_gia), không dùng chung
// thư mục với app chấm công hay app nào khác.
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'slideshow_logic.dart';

/// Tên file cài đặt trong thư mục riêng của app.
const String kSettingsFileName = 'settings.json';

/// Đọc cài đặt đã lưu. Chưa có file / file hỏng thì về mặc định.
/// Không bao giờ ném lỗi ra ngoài.
Future<AppSettings> loadSettings() async {
  final userProfile = Platform.environment['USERPROFILE'] ?? '';
  try {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}\\$kSettingsFileName');
    if (!await file.exists()) {
      return AppSettings(
        folder: defaultImageFolder(userProfile),
        secondsPerImage: defaultSecondsPerImage,
        autostart: false,
      );
    }
    return parseSettingsJson(await file.readAsString(),
        userProfile: userProfile);
  } catch (_) {
    return AppSettings(
      folder: defaultImageFolder(userProfile),
      secondsPerImage: defaultSecondsPerImage,
      autostart: false,
    );
  }
}

/// Ghi cài đặt ra file. Lỗi thì trả false, bên gọi tự báo.
Future<bool> saveSettings(AppSettings settings) async {
  try {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final file = File('${dir.path}\\$kSettingsFileName');
    await file.writeAsString(settingsToJson(settings));
    return true;
  } catch (_) {
    return false;
  }
}
