// Bật/tắt "Khởi động cùng Windows" bằng key Run trong registry
// (HKCU — theo từng user). Dùng lệnh `reg` có sẵn trên mọi máy Windows,
// giống app chấm công Gio-Lam. Chỉ dùng trên Windows.
import 'dart:io';

/// Tên value trong key Run (nhìn thấy trong Registry Editor).
const String kAutostartValueName = 'SlideBangGia';

const String _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';

/// Lệnh đọc trạng thái: `reg query` trả exit code 0 khi value có mặt,
/// 1 khi chưa có.
List<String> autostartQueryArgs() =>
    ['query', _runKey, '/v', kAutostartValueName];

/// Lệnh bật: ghi value = đường dẫn exe trong dấu ngoặc kép.
List<String> autostartEnableArgs(String exePath) => [
      'add',
      _runKey,
      '/v',
      kAutostartValueName,
      '/t',
      'REG_SZ',
      '/d',
      '"$exePath"',
      '/f',
    ];

/// Lệnh tắt: xóa value (không hỏi lại).
List<String> autostartDisableArgs() =>
    ['delete', _runKey, '/v', kAutostartValueName, '/f'];

/// Chạy 1 lệnh reg, trả về true khi exit code 0.
Future<bool> runReg(List<String> args) async {
  try {
    final result = await Process.run('reg', args);
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// true khi app đang bật khởi động cùng Windows.
Future<bool> isAutostartEnabled() => runReg(autostartQueryArgs());

/// Bật/tắt khởi động cùng Windows cho exe hiện tại.
/// Tắt khi value chưa có sẵn cũng coi như xong (reg delete trả lỗi
/// khi value không tồn tại — trước đây làm mọi lần Lưu báo
/// "Lưu chưa xong" dù cài đặt đã lưu được).
Future<bool> setAutostartEnabled(bool enabled) async {
  if (enabled) {
    return runReg(autostartEnableArgs(Platform.resolvedExecutable));
  }
  if (!await isAutostartEnabled()) return true;
  return runReg(autostartDisableArgs());
}
