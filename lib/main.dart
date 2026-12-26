// Slide Bảng Giá — app chạy slide ảnh quảng cáo toàn màn hình trên
// màn hình thứ 2 (tivi cắm HDMI vào máy tính). Ảnh lấy từ 1 thư mục
// trên máy, đổi ảnh chỉ cần copy file vào thư mục đó.
// Mở app là tự chạy, không cần kéo cửa sổ sang màn 2 như PowerPoint.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import 'ios_theme.dart';
import 'screen_setup.dart';
import 'settings_store.dart';
import 'slideshow_logic.dart';
import 'slideshow_screen.dart';
import 'tray_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final settings = await loadSettings();
  // Tạo sẵn thư mục ảnh riêng (Pictures\BangGia — không dùng chung
  // Pictures\QuangCao của app Slide Quảng Cáo). Thư mục chưa có ảnh
  // thì chép ảnh bảng tỉ giá mặc định vào để mở app là chiếu ngay;
  // muốn đổi bảng giá chỉ cần thay file trong thư mục đó.
  try {
    final dir = await Directory(settings.folder).create(recursive: true);
    if (listImageFiles(dir).isEmpty) {
      final data = await rootBundle.load('assets/bang_gia_mac_dinh.jpg');
      await File('${dir.path}\\bang-ti-gia.jpg')
          .writeAsBytes(data.buffer.asUint8List());
    }
  } catch (_) {}

  // Mở app là chiếu ngay trên tivi: cửa sổ không khung, đặt đúng
  // khít rect màn chiếu bằng Win32 thật (MoveWindow) — xem
  // screen_setup.dart. Bản 15 dùng screen_retriever đặt cửa sổ
  // nên bị tách đôi 2 màn (tọa độ nó trả không khớp tọa độ Windows).
  await enterPresentMode(displayMode: settings.displayMode);

  // Bật khay hệ thống: bấm X lúc đang Cài đặt thì quay lại chiếu
  // trên tivi, bấm X lúc đang chiếu thì thu xuống khay, không tắt.
  await systemTray.init();

  runApp(MyApp(settings: settings));
}

class MyApp extends StatelessWidget {
  final AppSettings settings;
  const MyApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Slide Bảng Giá',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Lexend',
        scaffoldBackgroundColor: iosPageBg,
        colorScheme: ColorScheme.fromSeed(seedColor: iosIndigo),
        useMaterial3: true,
      ),
      home: SlideshowScreen(initialSettings: settings),
    );
  }
}
