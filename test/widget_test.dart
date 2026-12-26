// Màn hình chờ khi thư mục chưa có ảnh: hiện đúng chữ hướng dẫn
// kiểu iOS, không crash.
import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/main.dart';
import 'package:slide_bang_gia/slideshow_logic.dart';

void main() {
  testWidgets('Thu muc trong hien man cho iOS', (tester) async {
    const settings = AppSettings(
      folder: r'C:\KhongCoThuMucNay',
      secondsPerImage: 10,
      autostart: false,
    );
    await tester.pumpWidget(const MyApp(settings: settings));
    await tester.pump();
    expect(find.text('Chưa có ảnh trong thư mục'), findsOneWidget);
    expect(find.text('Copy ảnh vào thư mục này là tự chạy.'),
        findsOneWidget);
    expect(find.text('Chọn thư mục khác'), findsOneWidget);
  });
}
