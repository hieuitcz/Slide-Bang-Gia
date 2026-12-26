// Test các hàm thuần top-level trong slideshow_logic.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/autostart.dart';
import 'package:slide_bang_gia/slideshow_logic.dart';

void main() {
  group('isImageFile', () {
    test('nhan dung duoi anh, khong phan biet hoa thuong', () {
      expect(isImageFile('a.jpg'), isTrue);
      expect(isImageFile('a.JPEG'), isTrue);
      expect(isImageFile('a.PNG'), isTrue);
      expect(isImageFile('a.webp'), isTrue);
      expect(isImageFile('a.bmp'), isTrue);
      expect(isImageFile('a.gif'), isTrue);
    });

    test('tu choi file khong phai anh', () {
      expect(isImageFile('a.txt'), isFalse);
      expect(isImageFile('a.mp4'), isFalse);
      expect(isImageFile('khong-co-duoi'), isFalse);
      expect(isImageFile('a.jpg.exe'), isFalse);
    });
  });

  group('listImageFiles', () {
    test('chi lay file anh, xep theo ten, bo qua thu muc con', () async {
      final dir = await Directory.systemTemp.createTemp('slide-test-');
      try {
        await File('${dir.path}/b.png').writeAsString('x');
        await File('${dir.path}/a.JPG').writeAsString('x');
        await File('${dir.path}/c.txt').writeAsString('x');
        await Directory('${dir.path}/sub').create();
        await File('${dir.path}/sub/d.jpg').writeAsString('x');
        final files = listImageFiles(dir);
        // pathSegments cua uri dung '/' ca tren Windows lan Linux.
        expect(files.map((f) => f.uri.pathSegments.last).toList(), [
          'a.JPG',
          'b.png',
        ]);
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('thu muc khong co tra ve danh sach rong, khong nem loi', () {
      expect(listImageFiles(Directory('/khong/co/thu/muc/nay')), isEmpty);
    });

    test('thu muc trong that tra ve danh sach rong', () async {
      final dir = await Directory.systemTemp.createTemp('slide-empty-');
      try {
        expect(listImageFiles(dir), isEmpty);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('shortenMiddle', () {
    test('ngắn thì giữ nguyên, dài thì cắt giữa có ...', () {
      expect(shortenMiddle('C:\\Anh'), 'C:\\Anh');
      final long = 'C:\\Users\\HieuLe\\Pictures\\BangGia\\ThuMucAnhDai';
      final short = shortenMiddle(long);
      expect(short.length, 42);
      expect(short.contains('...'), isTrue);
      expect(short.startsWith('C:\\Users\\HieuLe'), isTrue);
      expect(short.endsWith('ThuMucAnhDai'), isTrue);
    });
  });

  group('nextIndex / prevIndex', () {
    test('quay vong o hai dau', () {
      expect(nextIndex(2, 3), 0);
      expect(nextIndex(0, 3), 1);
      expect(prevIndex(0, 3), 2);
      expect(prevIndex(1, 3), 0);
    });

    test('0 anh thi tra 0', () {
      expect(nextIndex(0, 0), 0);
      expect(prevIndex(0, 0), 0);
    });

    test('1 anh thi van o 0', () {
      expect(nextIndex(0, 1), 0);
      expect(prevIndex(0, 1), 0);
    });
  });

  group('clampSeconds / parseSeconds', () {
    test('kep 3-60', () {
      expect(clampSeconds(1), 3);
      expect(clampSeconds(100), 60);
      expect(clampSeconds(10), 10);
    });

    test('doc so nhap, sai thi giu cu', () {
      expect(parseSeconds('15'), 15);
      expect(parseSeconds('  7  '), 7);
      expect(parseSeconds('1'), 3);
      expect(parseSeconds('abc', fallback: 10), 10);
      expect(parseSeconds('', fallback: 10), 10);
    });
  });

  group('AppSettings json', () {
    test('ghi roi doc lai du nguyen', () {
      const settings = AppSettings(
        folder: r'C:\Anh',
        secondsPerImage: 12,
        autostart: true,
      );
      final back = parseSettingsJson(
        settingsToJson(settings),
        userProfile: r'C:\Users\Test',
      );
      expect(back.folder, r'C:\Anh');
      expect(back.secondsPerImage, 12);
      expect(back.autostart, isTrue);
      expect(back.companyName, defaultCompanyName);
      expect(back.companyId, defaultCompanyId);
      expect(back.currencies.length, 4);
      expect(back.currencies.first.code, 'EUR');
      expect(back.currencies.first.buy, defaultEurBuy);
      expect(back.currencies.last.code, 'CHF');
      expect(back.currencies.last.sell, defaultChfSell);
    });

    test('thong tin cua hang + loai tien ghi/doc lai du nguyen', () {
      const settings = AppSettings(
        folder: r'C:\Anh',
        secondsPerImage: 10,
        autostart: false,
        companyName: 'HTH SHOP s.r.o.',
        companyId: '12345678',
        website: 'www.example.cz',
        headerLeft: '',
        headerRight: 'commission 0 %',
        footerCz: 'Chu tieng Sec',
        footerEn: '',
        currencies: [
          CurrencyRate(
            name: 'Euro',
            code: 'EUR',
            buy: 23.5,
            sell: 24.9,
            flag: 'eu',
          ),
          CurrencyRate(
            name: 'Japonský jen',
            code: 'JPY',
            amount: 100,
            buy: 12.5,
            sell: 14.25,
            flag: 'jp',
          ),
          CurrencyRate(name: 'Loai khong co', code: 'XXX', buy: 1, sell: 2),
        ],
      );
      final back = parseSettingsJson(settingsToJson(settings));
      expect(back.companyName, 'HTH SHOP s.r.o.');
      expect(back.companyId, '12345678');
      expect(back.website, 'www.example.cz');
      // Chuoi rong la lua chon an phan do, phai giu nguyen.
      expect(back.headerLeft, '');
      expect(back.footerEn, '');
      expect(back.footerCz, 'Chu tieng Sec');
      expect(back.currencies.length, 3);
      expect(back.currencies[0].buy, 23.5);
      expect(back.currencies[1].amount, 100);
      expect(back.currencies[1].flag, 'jp');
      expect(back.currencies[2].flag, 'none');
    });

    test('json cu windows-4 (eurBuy...) doc duoc thanh currencies', () {
      final back = parseSettingsJson(
        '{"folder":"C:\\\\Anh","secondsPerImage":10,"autostart":true,'
        '"eurBuy":23.5,"eurSell":24.9,"usdBuy":20.1,"chfSell":26.9}',
      );
      expect(back.currencies.length, 4);
      expect(back.currencies[0].name, 'Euro');
      expect(back.currencies[0].code, 'EUR');
      expect(back.currencies[0].buy, 23.5);
      expect(back.currencies[0].sell, 24.9);
      expect(back.currencies[0].flag, 'eu');
      expect(back.currencies[1].buy, 20.1);
      // Truong cu thieu thi ve gia mac dinh.
      expect(back.currencies[1].sell, defaultUsdSell);
      expect(back.currencies[3].code, 'CHF');
      expect(back.currencies[3].sell, 26.9);
      // Thong tin cua hang thieu thi ve mac dinh TONY POTRAVINY.
      expect(back.companyName, defaultCompanyName);
      expect(back.website, defaultWebsite);
    });

    test('currencies rong/sai thi ve 4 loai mac dinh', () {
      final empty = parseSettingsJson('{"currencies":[]}');
      expect(empty.currencies.length, 4);
      final bad = parseSettingsJson(
        '{"currencies":[{"name":"","code":""},{"foo":1},42]}',
      );
      expect(bad.currencies.length, 4);
      expect(bad.currencies.first.code, 'EUR');
    });

    test('json hong hoac thieu thi ve mac dinh, khong nem loi', () {
      final bad = parseSettingsJson(
        'khong phai json',
        userProfile: r'C:\Users\Test',
      );
      expect(bad.folder, r'C:\Users\Test\Pictures\BangGia');
      expect(bad.secondsPerImage, 10);
      expect(bad.autostart, isFalse);

      final partial = parseSettingsJson(
        '{"secondsPerImage": 999}',
        userProfile: r'C:\Users\Test',
      );
      expect(partial.secondsPerImage, 60);
    });
  });

  group('defaultImageFolder', () {
    test('mac dinh la Pictures/BangGia', () {
      expect(
        defaultImageFolder(r'C:\Users\Hieu'),
        r'C:\Users\Hieu\Pictures\BangGia',
      );
    });
  });

  group('ti gia', () {
    test('parseRate chap nhan dau phay va dau cham', () {
      expect(parseRate('23,50'), 23.5);
      expect(parseRate('23.50'), 23.5);
      expect(parseRate(' 24 '), 24);
      expect(parseRate('abc'), isNull);
      expect(parseRate('0'), isNull);
      expect(parseRate('-1'), isNull);
      expect(parseRate(''), isNull);
    });

    test('formatRate 2 so thap phan dau phay', () {
      expect(formatRate(23), '23,00');
      expect(formatRate(24.44), '24,44');
      expect(formatRate(20.9), '20,90');
    });

    test('formatBoardDate dd.MM.yyyy', () {
      expect(formatBoardDate(DateTime(2026, 12, 26)), '26.12.2026');
      expect(formatBoardDate(DateTime(2027, 1, 5)), '05.01.2027');
    });
  });

  group('autostart args', () {
    test('lenh reg dung dang, khong doi duong dan co khoang trang', () {
      expect(autostartQueryArgs(), [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
        '/v',
        'SlideBangGia',
      ]);
      expect(
        autostartEnableArgs(r'C:\Program Files\Slide\app.exe'),
        contains(r'"C:\Program Files\Slide\app.exe"'),
      );
      expect(autostartDisableArgs(), [
        'delete',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
        '/v',
        'SlideBangGia',
        '/f',
      ]);
    });
  });
  group('currencyPresets', () {
    test('du 16 loai, ma khong trung, co hop le', () {
      expect(currencyPresets.length, 16);
      expect(currencyPresets.map((p) => p.code).toSet().length, 16);
      for (final preset in currencyPresets) {
        expect(isKnownFlag(preset.flag), isTrue, reason: preset.code);
        expect(preset.label, '${preset.code} — ${preset.name}');
      }
    });

    test('JPY/HUF so luong 100, con lai 1', () {
      expect(presetForCode('JPY')?.amount, 100);
      expect(presetForCode('HUF')?.amount, 100);
      expect(presetForCode('EUR')?.amount, 1);
      expect(presetForCode('DKK')?.flag, 'dk');
      expect(presetForCode('SEK')?.flag, 'se');
      expect(presetForCode('NOK')?.flag, 'no');
    });

    test('presetForCode khop ma khong phan biet hoa thuong', () {
      expect(presetForCode('eur')?.name, 'Euro');
      expect(presetForCode(' Usd ')?.flag, 'us');
      expect(presetForCode('XXX'), isNull);
      expect(presetForCode(''), isNull);
    });
  });
}
