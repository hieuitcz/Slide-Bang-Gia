import 'package:flutter_test/flutter_test.dart';
import 'package:slide_bang_gia/cap_nhat.dart';

void main() {
  group('parseLatestRelease', () {
    test('tag windows-N + dung asset thi doc duoc', () {
      final info = parseLatestRelease({
        'tag_name': 'windows-9',
        'assets': [
          {
            'name': 'SlideBangGia-windows-9.zip',
            'browser_download_url': 'https://x/zip',
          },
          {
            'name': 'SlideBangGia-Setup-windows-9.exe',
            'browser_download_url': 'https://x/exe',
          },
        ],
      });
      expect(info?.number, 9);
      expect(info?.downloadUrl, 'https://x/exe');
    });

    test('tag sai hoac thieu asset thi null', () {
      expect(parseLatestRelease({'tag_name': 'v1', 'assets': []}), isNull);
      expect(
        parseLatestRelease({'tag_name': 'windows-9', 'assets': []}),
        isNull,
      );
      expect(parseLatestRelease(null), isNull);
    });
  });
}
