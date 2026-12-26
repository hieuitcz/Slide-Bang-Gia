// Màn hình chính — 1 cửa sổ, 2 chế độ (xem screen_setup.dart):
//  - CHIẾU (mặc định): slideshow toàn màn hình trên tivi.
//  - CÀI ĐẶT: toàn bộ cửa sổ (đang ở giữa màn hình chính) hiện
//    bảng Cài đặt kiểu iOS — không còn popup phủ trên slideshow nữa.
// Ảnh phủ kín toàn màn hình (nền đen), chuyển ảnh mờ dần 1 giây,
// lặp vô hạn. Phong cách iOS của app chấm công Gio-Lam (nền
// #F2F2F7, thẻ trắng bo 20, tông indigo/blue/teal, font Lexend).
import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'autostart.dart';
import 'display_geometry.dart';
import 'ios_theme.dart';
import 'screen_setup.dart';
import 'settings_store.dart';
import 'slideshow_logic.dart';
import 'tray_controller.dart';

/// Màn slideshow chính. Giao diện đổi theo chế độ cửa sổ
/// (windowModeNotifier): chiếu thì hiện ảnh, cài đặt thì hiện bảng
/// Cài đặt. Slideshow vẫn chạy ngầm (quét ảnh, đổi ảnh tạm dừng
/// lúc đang ở Cài đặt để không nhảy ảnh vô ích).
class SlideshowScreen extends StatefulWidget {
  final AppSettings initialSettings;
  const SlideshowScreen({super.key, required this.initialSettings});

  @override
  State<SlideshowScreen> createState() => _SlideshowScreenState();
}

class _SlideshowScreenState extends State<SlideshowScreen> {
  late AppSettings _settings;
  List<File> _files = [];
  int _index = 0;
  int _elapsed = 0;
  bool _paused = false;
  bool _showHint = true;
  Timer? _tickTimer;
  Timer? _rescanTimer;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    windowModeNotifier.addListener(_onModeChanged);
    _rescan(keepIndex: false);
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_paused ||
          _files.isEmpty ||
          windowModeNotifier.value == WindowMode.settings) {
        return;
      }
      _elapsed++;
      if (_elapsed >= _settings.secondsPerImage) {
        _elapsed = 0;
        _goTo(nextIndex(_index, _files.length));
      }
    });
    _rescanTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _rescan(keepIndex: true);
    });
    _hintTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  void _onModeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    windowModeNotifier.removeListener(_onModeChanged);
    _tickTimer?.cancel();
    _rescanTimer?.cancel();
    _hintTimer?.cancel();
    super.dispose();
  }

  /// Quét lại thư mục ảnh. Danh sách đổi thì cập nhật màn hình;
  /// chỉ số cũ quá dài thì quay về ảnh đầu.
  void _rescan({required bool keepIndex}) {
    final files = listImageFiles(Directory(_settings.folder));
    final changed =
        files.length != _files.length ||
        !files.asMap().entries.every(
          (e) => _files.length > e.key && _files[e.key].path == e.value.path,
        );
    if (!changed && keepIndex) return;
    setState(() {
      _files = files;
      if (_files.isEmpty) {
        _index = 0;
      } else if (!keepIndex || _index >= _files.length) {
        _index = 0;
      }
      _elapsed = 0;
    });
  }

  void _goTo(int index) {
    if (_files.isEmpty) return;
    setState(() {
      _index = index;
      _elapsed = 0;
    });
    // Tải trước ảnh kế để chuyển ảnh không bị khựng.
    final next = _files[nextIndex(_index, _files.length)];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(FileImage(next), context);
      }
    });
  }

  /// Mở Cài đặt: cửa sổ nhỏ ở giữa màn hình chính (máy tính).
  void _openSettings() {
    unawaited(enterSettingsMode());
  }

  /// Quay lại chiếu trên tivi (bấm X / Esc ở Cài đặt, hoặc Lưu).
  /// Không lưu gì ở đây — Lưu gọi _saveSettings riêng.
  void _backToPresent() {
    unawaited(enterPresentMode(displayMode: _settings.displayMode));
  }

  Future<void> _saveSettings(AppSettings next) async {
    final ok = await saveSettings(next);
    final autostartOk = await setAutostartEnabled(next.autostart);
    // Lưu xong thì quay lại chiếu trên tivi, áp dụng màn đã chọn
    // ngay (đổi màn thì slide nhảy sang màn đó luôn).
    await enterPresentMode(displayMode: next.displayMode);
    if (!mounted) return;
    setState(() {
      _settings = next;
      _elapsed = 0;
    });
    _rescan(keepIndex: false);
    if (!ok || !autostartOk) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lưu chưa xong — thử lại sau.')),
      );
    }
  }

  Future<void> _pickFolder() async {
    final path = await getDirectoryPath();
    if (path == null || !mounted) return;
    final next = _settings.copyWith(folder: path);
    await _saveSettings(next);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final inSettings = windowModeNotifier.value == WindowMode.settings;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        // Esc ở Cài đặt -> quay lại chiếu (không lưu);
        // Esc lúc chiếu -> mở Cài đặt ở màn máy tính.
        if (inSettings) {
          _backToPresent();
        } else {
          _openSettings();
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        if (inSettings) return KeyEventResult.ignored;
        _goTo(nextIndex(_index, _files.length));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        if (inSettings) return KeyEventResult.ignored;
        _goTo(prevIndex(_index, _files.length));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.space:
        if (inSettings) return KeyEventResult.ignored;
        setState(() => _paused = !_paused);
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Chế độ Cài đặt: toàn bộ cửa sổ (nhỏ, ở giữa màn máy tính)
    // hiện bảng Cài đặt.
    if (windowModeNotifier.value == WindowMode.settings) {
      return _SettingsScreen(
        settings: _settings,
        onSave: _saveSettings,
        onClose: _backToPresent,
        // "Thoát app" phải thoát hẳn — không được đi qua
        // windowManager.close() vì prevent-close sẽ thu xuống
        // khay thay vì tắt.
        onExit: () => systemTray.quit(),
        onHideToTray: () => systemTray.hideToTray(),
      );
    }
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: GestureDetector(
        onSecondaryTap: _openSettings,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_files.isEmpty)
              _EmptyState(
                folder: _settings.folder,
                onPickFolder: _pickFolder,
                onOpenSettings: _openSettings,
              )
            else
              _SlideshowImage(file: _files[_index]),
            if (_files.isNotEmpty && _showHint)
              Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Esc: Cài đặt  ·  ← →: đổi ảnh  ·  Space: tạm dừng  ·  Alt+F4: thu xuống khay',
                      style: TextStyle(fontSize: 13, color: Colors.white),
                    ),
                  ),
                ),
              ),
            if (_files.isNotEmpty && _paused)
              Positioned(
                left: 0,
                right: 0,
                bottom: 72,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Tạm dừng — nhấn Space để chạy tiếp',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 1 ảnh phủ kín màn hình, chuyển mờ dần 1 giây khi đổi ảnh.
class _SlideshowImage extends StatelessWidget {
  final File file;
  const _SlideshowImage({required this.file});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: AnimatedSwitcher(
        duration: const Duration(seconds: 1),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: Image.file(
          file,
          key: ValueKey(file.path),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
        ),
      ),
    );
  }
}

/// Màn chờ kiểu iOS khi thư mục chưa có ảnh: nền #F2F2F7, thẻ trắng
/// bo 20, nút gradient — không bao giờ crash vì thư mục trống/thiếu.
class _EmptyState extends StatelessWidget {
  final String folder;
  final VoidCallback onPickFolder;
  final VoidCallback onOpenSettings;
  const _EmptyState({
    required this.folder,
    required this.onPickFolder,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: iosPageBg,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: IconTile(icon: Icons.photo_library, tint: iosIndigo),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Chưa có ảnh trong thư mục',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: iosLabel,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    folder,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: iosSecondary),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Copy ảnh vào thư mục này là tự chạy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: iosLabel),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Chọn thư mục khác',
                    icon: Icons.folder_open,
                    onPressed: onPickFolder,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TintedButton(
                          label: 'Mở thư mục',
                          icon: Icons.folder,
                          tint: iosBlue,
                          onPressed: () {
                            try {
                              Process.run('explorer', [folder]);
                            } catch (_) {}
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TintedButton(
                          label: 'Cài đặt',
                          icon: Icons.settings,
                          tint: iosIndigo,
                          onPressed: onOpenSettings,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Nhấn Esc để mở Cài đặt',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: iosSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn hình Cài đặt — hiện toàn bộ cửa sổ nhỏ ở giữa màn hình
/// chính (máy tính). Kiểu Cài đặt iOS thật: header có icon app +
/// nút đóng X, các mục chia nhóm (ẢNH / HIỂN THỊ / KHỞI ĐỘNG /
/// ỨNG DỤNG), mỗi nhóm là 1 thẻ trắng bo 18, các dòng trong nhóm
/// ngăn bằng kẻ mảnh. Bấm X / Esc thì quay lại chiếu trên tivi
/// (không lưu); bấm Lưu thì lưu rồi quay lại chiếu.
class _SettingsScreen extends StatelessWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSave;
  final VoidCallback onClose;
  final VoidCallback onExit;
  final VoidCallback onHideToTray;
  const _SettingsScreen({
    required this.settings,
    required this.onSave,
    required this.onClose,
    required this.onExit,
    required this.onHideToTray,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: iosPageBg,
        body: _SettingsForm(
          settings: settings,
          onSave: onSave,
          onClose: onClose,
          onExit: onExit,
          onHideToTray: onHideToTray,
        ),
      ),
    );
  }
}

/// Nội dung bảng Cài đặt (cuộn được khi cửa sổ thấp): các nhóm
/// iOS, chọn màn chiếu, chẩn đoán Win32 thật.
class _SettingsForm extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSave;
  final VoidCallback onClose;
  final VoidCallback onExit;
  final VoidCallback onHideToTray;
  const _SettingsForm({
    required this.settings,
    required this.onSave,
    required this.onClose,
    required this.onExit,
    required this.onHideToTray,
  });

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late String _folder;
  late double _seconds;
  late bool _autostart;
  late String _displayMode;
  List<WinDisplayInfo> _displays = [];
  Rect? _windowBounds;
  WindowMode _mode = WindowMode.settings;
  int _presentDisplayIndex = 0;
  bool? _taskbarHidden;
  int _imageCount = 0;

  @override
  void initState() {
    super.initState();
    _folder = widget.settings.folder;
    _seconds = widget.settings.secondsPerImage.toDouble();
    _autostart = widget.settings.autostart;
    _displayMode = widget.settings.displayMode;
    _refreshImageCount();
    _loadDisplays();
  }

  /// Tải danh sách màn hình Win32 thật + vị trí cửa sổ thật cho
  /// phần chẩn đoán (số thật từ EnumDisplayDevices/GetWindowRect).
  /// Bấm "Cập nhật" trong Cài đặt cũng gọi lại hàm này.
  Future<void> _loadDisplays() async {
    final diagnostics = await fetchDisplayDiagnostics();
    if (mounted) {
      setState(() {
        _displays = diagnostics.displays;
        _windowBounds = diagnostics.windowBounds;
        _mode = diagnostics.mode;
        _presentDisplayIndex = diagnostics.presentDisplayIndex;
        _taskbarHidden = diagnostics.taskbarHidden;
      });
    }
  }

  void _refreshImageCount() {
    try {
      _imageCount = listImageFiles(Directory(_folder)).length;
    } catch (_) {
      _imageCount = 0;
    }
  }

  Future<void> _pickFolder() async {
    final path = await getDirectoryPath();
    if (path != null && mounted) {
      setState(() {
        _folder = path;
        _refreshImageCount();
      });
    }
  }

  void _changeSeconds(int delta) {
    setState(() {
      _seconds = clampSeconds(_seconds.round() + delta).toDouble();
    });
  }

  String _displayModeTitle() {
    if (_displayMode == displayModeAuto) return 'Tự động (màn phụ)';
    return 'Màn $_displayMode';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: iosBrandGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: iosIndigo.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.tv, size: 24, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cài đặt',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: iosLabel,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Cài đặt ở màn máy tính · X để quay lại chiếu',
                      style: TextStyle(fontSize: 13, color: iosSecondary),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: widget.onClose,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 17, color: iosSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: iosBorder),
          const SizedBox(height: 16),
          const _SectionTitle('ẢNH'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.folder_open,
                  tint: iosIndigo,
                  title: 'Thư mục ảnh',
                  subtitle: shortenMiddle(_folder),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: iosSecondary,
                  ),
                  onTap: _pickFolder,
                ),
                const _RowDivider(),
                _SettingsRow(
                  icon: Icons.photo_library,
                  tint: iosBlue,
                  title: 'Ảnh trong thư mục',
                  trailing: Text(
                    '$_imageCount ảnh',
                    style: const TextStyle(fontSize: 15, color: iosSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('HIỂN THỊ'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.monitor,
                  tint: iosIndigo,
                  title: 'Màn hình chiếu',
                  subtitle: _displayModeTitle(),
                  trailing: _displayMode == displayModeAuto
                      ? const Icon(Icons.check, color: iosIndigo)
                      : null,
                  onTap: () => setState(() => _displayMode = displayModeAuto),
                ),
                for (var i = 0; i < _displays.length; i++) ...[
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.tv,
                    tint: iosTeal,
                    title: displayLabel(_displays[i], i),
                    trailing: _displayMode == '${i + 1}'
                        ? const Icon(Icons.check, color: iosIndigo)
                        : null,
                    onTap: () => setState(() => _displayMode = '${i + 1}'),
                  ),
                ],
                const _RowDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const IconTile(icon: Icons.timer, tint: iosBlue),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Thời gian mỗi ảnh',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: iosLabel,
                              ),
                            ),
                          ),
                          _StepButton(
                            icon: Icons.remove,
                            onPressed: () => _changeSeconds(-1),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 78,
                            child: Text(
                              '${_seconds.round()} giây',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: iosIndigo,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _StepButton(
                            icon: Icons.add,
                            onPressed: () => _changeSeconds(1),
                          ),
                        ],
                      ),
                      CupertinoSlider(
                        value: _seconds,
                        min: minSecondsPerImage.toDouble(),
                        max: maxSecondsPerImage.toDouble(),
                        divisions: maxSecondsPerImage - minSecondsPerImage,
                        activeColor: iosIndigo,
                        onChanged: (v) => setState(() => _seconds = v),
                      ),
                    ],
                  ),
                ),
                const _RowDivider(),
                // Chẩn đoán màn hình (số thật từ Win32, để user đọc
                // cho em khi vẫn lỗi): từng màn hình phát hiện
                // được + vị trí cửa sổ hiện tại + chế độ hiện tại.
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Chẩn đoán',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: iosSecondary,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _loadDisplays,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: iosIndigo.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Cập nhật',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: iosIndigo,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (var i = 0; i < _displays.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            formatDisplayDiagnosticLine(_displays[i], i),
                            style: const TextStyle(
                              fontSize: 13,
                              color: iosSecondary,
                            ),
                          ),
                        ),
                      if (_displays.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Text(
                            'Không đọc được danh sách màn hình',
                            style: TextStyle(fontSize: 13, color: iosSecondary),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          formatWindowBoundsLine(_windowBounds),
                          style: const TextStyle(
                            fontSize: 13,
                            color: iosSecondary,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          formatModeDiagnosticLine(_mode, _presentDisplayIndex),
                          style: const TextStyle(
                            fontSize: 13,
                            color: iosSecondary,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          formatTaskbarDiagnosticLine(_taskbarHidden),
                          style: const TextStyle(
                            fontSize: 13,
                            color: iosSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('KHỞI ĐỘNG'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SettingsRow(
              icon: Icons.power_settings_new,
              tint: iosTeal,
              title: 'Khởi động cùng Windows',
              subtitle: 'Mở máy là tự chạy slide',
              trailing: CupertinoSwitch(
                value: _autostart,
                activeTrackColor: iosTeal,
                onChanged: (v) => setState(() => _autostart = v),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('ỨNG DỤNG'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.keyboard_arrow_down,
                  tint: iosTeal,
                  title: 'Thu xuống khay hệ thống',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: iosSecondary,
                  ),
                  onTap: widget.onHideToTray,
                ),
                const _RowDivider(),
                _SettingsRow(
                  icon: Icons.exit_to_app,
                  tint: iosRed,
                  title: 'Thoát app',
                  titleColor: iosRed,
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: iosSecondary,
                  ),
                  onTap: widget.onExit,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Lưu',
            icon: Icons.check,
            onPressed: () {
              widget.onSave(
                AppSettings(
                  folder: _folder,
                  secondsPerImage: _seconds.round(),
                  autostart: _autostart,
                  displayMode: _displayMode,
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Nhấn X hoặc Esc để quay lại chiếu mà không lưu',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: iosSecondary),
          ),
        ],
      ),
    );
  }
}

/// Tiêu đề nhóm kiểu iOS: chữ xám nhỏ, in hoa.
class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: iosSecondary,
        ),
      ),
    );
  }
}

/// Đường kẻ mảnh ngăn 2 dòng trong 1 thẻ, thụt vào sau icon.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 48),
      color: iosBorder,
    );
  }
}

/// 1 dòng trong thẻ Cài đặt: icon + tiêu đề (+ dòng phụ) + đuôi phải.
/// Bấm được khi có onTap (mũi tên > hiện ở cuối).
class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _SettingsRow({
    required this.icon,
    required this.tint,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          IconTile(icon: icon, tint: tint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: titleColor ?? iosLabel,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: iosSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

/// Nút − / + của stepper thời gian: vuông bo 10, nền xám nhạt.
class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  const _StepButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: iosPageBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: iosIndigo),
      ),
    );
  }
}
