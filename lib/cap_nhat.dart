// Tự cập nhật app từ GitHub Releases (repo public Slide-Bang-Gia,
// không cần token). Chỉ kiểm tra khi người dùng bấm trong Cài đặt —
// không tự bật thông báo trên màn tivi đang chiếu bảng giá.
// Số bản hiện tại do CI truyền --dart-define=APP_BUILD_NUMBER=<số run>.
import 'dart:convert';
import 'dart:io';

const int currentBuildNumber = int.fromEnvironment(
  'APP_BUILD_NUMBER',
  defaultValue: 1,
);

/// Số phiên bản hiện cho người dùng: 1.0.x (x là số build).
String versionLabel(int build) => '1.0.$build';

const String _latestReleaseApi =
    'https://api.github.com/repos/hieuitcz/Slide-Bang-Gia/releases/latest';

class UpdateInfo {
  final int number;
  final String downloadUrl;
  const UpdateInfo({required this.number, required this.downloadUrl});
}

/// Đọc JSON release mới nhất của GitHub: tag windows-N + asset bộ cài
/// đúng tên. Không khớp thì null.
UpdateInfo? parseLatestRelease(dynamic release) {
  if (release is! Map) return null;
  final tag = release['tag_name'];
  if (tag is! String || !tag.startsWith('windows-')) return null;
  final number = int.tryParse(tag.substring('windows-'.length));
  if (number == null) return null;
  final assets = release['assets'];
  if (assets is! List) return null;
  final wanted = {
    'SlideBangGia-Setup-${versionLabel(number)}.exe',
    'SlideBangGia-Setup-windows-$number.exe',
  };
  for (final asset in assets) {
    if (asset is Map && wanted.contains(asset['name'])) {
      final url = asset['browser_download_url'];
      if (url is String && url.isNotEmpty) {
        return UpdateInfo(number: number, downloadUrl: url);
      }
    }
  }
  return null;
}

/// Kiểm tra bản mới: trả UpdateInfo khi có bản mới hơn bản hiện tại,
/// null khi đã mới nhất. Ném lỗi khi mất mạng/GitHub lỗi.
Future<UpdateInfo?> checkForUpdate({HttpClient? client}) async {
  final http = client ?? HttpClient();
  try {
    final req = await http.getUrl(Uri.parse(_latestReleaseApi));
    req.headers.set('Accept', 'application/vnd.github+json');
    req.headers.set('User-Agent', 'slide-bang-gia-update-check');
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) {
      throw HttpException('GitHub trả về ${res.statusCode}');
    }
    final info = parseLatestRelease(jsonDecode(body));
    if (info == null || info.number <= currentBuildNumber) return null;
    return info;
  } finally {
    if (client == null) http.close();
  }
}

/// Tải bộ cài về thư mục tạm, kiểm tra là file .exe thật (MZ + đủ
/// lớn) rồi trả đường dẫn. Báo tiến độ qua [onProgress] (0..1,
/// -1 khi không biết tổng dung lượng).
Future<File> downloadInstaller(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
}) async {
  final http = HttpClient();
  try {
    var current = Uri.parse(info.downloadUrl);
    HttpClientResponse? res;
    for (var hop = 0; hop <= 5; hop++) {
      final req = await http.getUrl(current);
      req.followRedirects = false;
      res = await req.close();
      if (res.statusCode >= 300 && res.statusCode < 400) {
        final location = res.headers.value(HttpHeaders.locationHeader);
        if (location == null) break;
        await res.drain();
        current = current.resolve(location);
        continue;
      }
      break;
    }
    if (res == null || res.statusCode != 200) {
      throw HttpException('Tải về lỗi ${res?.statusCode}');
    }
    final file = File(
      '${Directory.systemTemp.path}\\SlideBangGia-Setup-${versionLabel(info.number)}.exe',
    );
    final sink = file.openWrite();
    var received = 0;
    final total = res.contentLength;
    await for (final chunk in res) {
      received += chunk.length;
      sink.add(chunk);
      onProgress?.call(total > 0 ? received / total : -1);
    }
    await sink.close();
    if (!await _isValidExe(file)) {
      throw const HttpException('File tải về không phải bộ cài hợp lệ');
    }
    return file;
  } finally {
    http.close();
  }
}

Future<bool> _isValidExe(File file) async {
  try {
    if (await file.length() < 1024 * 1024) return false;
    final raf = await file.open();
    try {
      final head = await raf.read(2);
      return head.length == 2 && head[0] == 0x4D && head[1] == 0x5A;
    } finally {
      await raf.close();
    }
  } catch (_) {
    return false;
  }
}

/// Chạy bộ cài silent qua wscript (ẩn, chờ app thoát hẳn) rồi thoát
/// app. Cài xong bộ cài tự mở lại app (mục [Run] trong installer.iss).
Future<void> launchInstallerAndExit(String installerPath) async {
  final vbs = File(
    '${File(installerPath).parent.path}\\slide-bang-gia-cap-nhat.vbs',
  );
  await vbs.writeAsString(
    'On Error Resume Next\r\n'
    'WScript.Sleep 3000\r\n'
    'CreateObject("WScript.Shell").Run """$installerPath"" /SILENT", 0, False\r\n'
    'CreateObject("Scripting.FileSystemObject").DeleteFile WScript.ScriptFullName\r\n',
    flush: true,
  );
  await Process.start('wscript.exe', [
    vbs.path,
  ], mode: ProcessStartMode.detached);
  exit(0);
}
