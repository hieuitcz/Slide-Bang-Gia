// Màn chiếu hiện bảng tỉ giá vẽ trực tiếp: đủ 4 loại tiền, giá
// mặc định và ngày hôm nay, không crash.
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/main.dart';
import 'package:slide_bang_gia/slideshow_logic.dart';

void main() {
  testWidgets('Man chieu hien bang ti gia 4 loai', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const settings = AppSettings(
      folder: r'C:\BangGia',
      secondsPerImage: 10,
      autostart: false,
    );
    await tester.pumpWidget(const MyApp(settings: settings));
    await tester.pump();
    expect(find.text('TONY POTRAVINY s.r.o.'), findsOneWidget);
    expect(find.text('Euro'), findsOneWidget);
    expect(find.text('Americký dolar'), findsOneWidget);
    expect(find.text('Anglická libra'), findsOneWidget);
    expect(find.text('Švýcarský frank'), findsOneWidget);
    expect(find.text('23,00 CZK'), findsOneWidget);
    expect(find.text('26,45 CZK'), findsOneWidget);
    expect(
      find.textContaining(formatBoardDate(DateTime.now())),
      findsOneWidget,
    );
  });
}
