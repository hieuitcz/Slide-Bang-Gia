// Màn chiếu hiện bảng tỉ giá vẽ trực tiếp: đủ 4 loại tiền, giá
// mặc định và ngày hôm nay, không crash.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/screen_setup.dart';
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
    expect(find.text('IČ / Company ID: 23142791'), findsOneWidget);
    expect(find.text('www.prahaexchange.cz'), findsOneWidget);
    expect(find.text('26,45 CZK'), findsOneWidget);
    expect(
      find.textContaining(formatBoardDate(DateTime.now())),
      findsOneWidget,
    );
  });

  testWidgets('Bang 16 loai tien, an header/footer trong, khong tran', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const flags = [
      'eu',
      'us',
      'uk',
      'au',
      'ca',
      'ch',
      'jp',
      'pl',
      'hu',
      'ua',
      'ro',
      'tr',
      'cn',
      'dk',
      'se',
      'no',
    ];
    final settings = AppSettings(
      folder: r'C:\BangGia',
      secondsPerImage: 10,
      autostart: false,
      companyName: '',
      companyId: '',
      website: '',
      headerLeft: '',
      headerRight: '',
      footerCz: '',
      footerEn: '',
      currencies: [
        for (var i = 0; i < flags.length; i++)
          CurrencyRate(
            name: 'Loai tien $i',
            code: 'C$i',
            amount: i == 6 ? 100 : 1,
            buy: 10 + i.toDouble(),
            sell: 11 + i.toDouble(),
            flag: flags[i],
          ),
      ],
    );
    await tester.pumpWidget(MyApp(settings: settings));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('TONY POTRAVINY s.r.o.'), findsNothing);
    expect(find.text('Loai tien 15'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('Cai dat: thong tin cua hang + them/xoa loai tien', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(540, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() => windowModeNotifier.value = WindowMode.present);
    const settings = AppSettings(
      folder: r'C:\BangGia',
      secondsPerImage: 10,
      autostart: false,
    );
    await tester.pumpWidget(const MyApp(settings: settings));
    windowModeNotifier.value = WindowMode.settings;
    await tester.pump();
    expect(
      find.text('THÔNG TIN CỬA HÀNG', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('LOẠI TIỀN', skipOffstage: false), findsOneWidget);
    expect(find.text('Loại tiền 4', skipOffstage: false), findsOneWidget);
    // 4 loại mặc định khớp preset: dropdown hiện mã — tên,
    // ô nhập tay tên/mã ẩn đi.
    expect(find.text('EUR — Euro'), findsOneWidget);
    expect(find.text('Tên hiện trên bảng', skipOffstage: false), findsNothing);

    final addButton = find.text('Thêm loại tiền', skipOffstage: false);
    await tester.ensureVisible(addButton);
    await tester.pump();
    await tester.tap(addButton);
    await tester.pump();
    expect(find.text('Loại tiền 5', skipOffstage: false), findsOneWidget);

    final deleteLast = find
        .byIcon(Icons.delete_outline, skipOffstage: false)
        .last;
    await tester.ensureVisible(deleteLast);
    await tester.pump();
    await tester.tap(deleteLast);
    await tester.pump();
    expect(find.text('Loại tiền 5', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    // Cho timer chẩn đoán màn hình (150ms) chạy hết.
    await tester.pump(const Duration(seconds: 5));
  });
}
