// Màn hình chính — 1 cửa sổ, 2 chế độ (xem screen_setup.dart):
//  - CHIẾU (mặc định): slideshow toàn màn hình trên tivi.
//  - CÀI ĐẶT: toàn bộ cửa sổ (đang ở giữa màn hình chính) hiện
//    bảng Cài đặt kiểu iOS — không còn popup phủ trên slideshow nữa.
// Ảnh phủ kín toàn màn hình (nền đen), chuyển ảnh mờ dần 1 giây,
// lặp vô hạn. Phong cách iOS của app chấm công Gio-Lam (nền
// #F2F2F7, thẻ trắng bo 20, tông indigo/blue/teal, font Lexend).
import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'autostart.dart';
import 'cap_nhat.dart';
import 'display_geometry.dart';
import 'ios_theme.dart';
import 'rate_board.dart';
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
  bool _showHint = true;
  DateTime _today = DateTime.now();
  Timer? _dateTimer;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    windowModeNotifier.addListener(_onModeChanged);
    // Kiểm tra mỗi phút: sang ngày mới thì ngày trên bảng tự đổi.
    _dateTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = DateTime.now();
      if (now.day != _today.day ||
          now.month != _today.month ||
          now.year != _today.year) {
        if (mounted) setState(() => _today = now);
      }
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
    _dateTimer?.cancel();
    _hintTimer?.cancel();
    super.dispose();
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
      _today = DateTime.now();
    });
    if (!ok || !autostartOk) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lưu chưa xong — thử lại sau.')),
      );
    }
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
    // Scaffold bọc màn chiếu: thiếu Material/Scaffold thì Text
    // dính style debug gạch vàng dưới chữ.
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          onSecondaryTap: _openSettings,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RateBoard(settings: _settings, date: _today),
              if (_showHint)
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
                        'Esc: Cài đặt tỉ giá  ·  Alt+F4: thu xuống khay',
                        style: TextStyle(fontSize: 13, color: Colors.white),
                      ),
                    ),
                  ),
                ),
            ],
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
  // Ô nhập thông tin cửa hàng.
  late final TextEditingController _companyNameController;
  late final TextEditingController _companyIdController;
  late final TextEditingController _websiteController;
  late final TextEditingController _headerLeftController;
  late final TextEditingController _headerRightController;
  late final TextEditingController _footerCzController;
  late final TextEditingController _footerEnController;
  // Danh sách loại tiền đang sửa (thêm/xóa/đổi thứ tự tại chỗ).
  late final List<_CurrencyEdit> _currencies;
  late bool _autostart;
  late String _displayMode;
  List<WinDisplayInfo> _displays = [];
  Rect? _windowBounds;
  WindowMode _mode = WindowMode.settings;
  int _presentDisplayIndex = 0;
  bool? _taskbarHidden;
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    final st = widget.settings;
    _companyNameController = TextEditingController(text: st.companyName);
    _companyIdController = TextEditingController(text: st.companyId);
    _websiteController = TextEditingController(text: st.website);
    _headerLeftController = TextEditingController(text: st.headerLeft);
    _headerRightController = TextEditingController(text: st.headerRight);
    _footerCzController = TextEditingController(text: st.footerCz);
    _footerEnController = TextEditingController(text: st.footerEn);
    final currencies = st.currencies.isEmpty
        ? defaultCurrencies
        : st.currencies;
    _currencies = [for (final c in currencies) _CurrencyEdit.fromRate(c)];
    _autostart = widget.settings.autostart;
    _displayMode = widget.settings.displayMode;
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

  @override
  void dispose() {
    _companyNameController.dispose();
    _companyIdController.dispose();
    _websiteController.dispose();
    _headerLeftController.dispose();
    _headerRightController.dispose();
    _footerCzController.dispose();
    _footerEnController.dispose();
    for (final c in _currencies) {
      c.dispose();
    }
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _addCurrency() {
    setState(() {
      final used = {
        for (final c in _currencies) c.codeController.text.trim().toUpperCase(),
      };
      CurrencyPreset? next;
      for (final preset in currencyPresets) {
        if (!used.contains(preset.code)) {
          next = preset;
          break;
        }
      }
      _currencies.add(
        next == null ? _CurrencyEdit.empty() : _CurrencyEdit.fromPreset(next),
      );
    });
  }

  /// Chọn loại tiền có sẵn thì tự điền tên/mã/số lượng/cờ;
  /// chọn Tự nhập (null) thì giữ nguyên chữ đang có để sửa tay.
  void _onPresetChanged(int index, String? presetCode) {
    setState(() {
      final edit = _currencies[index];
      edit.presetCode = presetCode;
      final preset = presetCode == null ? null : presetForCode(presetCode);
      if (preset != null) edit.applyPreset(preset);
    });
  }

  void _deleteCurrency(int index) {
    setState(() {
      _currencies.removeAt(index).dispose();
    });
  }

  void _moveCurrency(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _currencies.length) return;
    setState(() {
      final item = _currencies.removeAt(index);
      _currencies.insert(target, item);
    });
  }

  /// Bấm Lưu: kiểm tra danh sách loại tiền, sai thì báo tiếng Việt
  /// và không lưu; đúng thì lưu hết rồi quay lại chiếu.
  void _onSavePressed() {
    if (_currencies.isEmpty) {
      _showError('Cần ít nhất 1 loại tiền — bấm Thêm loại tiền.');
      return;
    }
    final currencies = <CurrencyRate>[];
    for (var i = 0; i < _currencies.length; i++) {
      final edit = _currencies[i];
      final label = 'Loại tiền ${i + 1}';
      final name = edit.nameController.text.trim();
      final code = edit.codeController.text.trim().toUpperCase();
      if (name.isEmpty || code.isEmpty) {
        _showError('$label: chưa nhập tên hoặc mã tiền.');
        return;
      }
      final amount = int.tryParse(edit.amountController.text.trim());
      if (amount == null || amount <= 0) {
        _showError('$label: số lượng phải là số nguyên dương (1, 100...).');
        return;
      }
      final buy = parseRate(edit.buyController.text);
      final sell = parseRate(edit.sellController.text);
      if (buy == null || sell == null) {
        _showError('$label: giá mua/bán chưa đúng — nhập số như 23,50.');
        return;
      }
      currencies.add(
        CurrencyRate(
          name: name,
          code: code,
          amount: amount,
          buy: buy,
          sell: sell,
          flag: edit.flag,
        ),
      );
    }
    widget.onSave(
      widget.settings.copyWith(
        autostart: _autostart,
        displayMode: _displayMode,
        companyName: _companyNameController.text.trim(),
        companyId: _companyIdController.text.trim(),
        website: _websiteController.text.trim(),
        headerLeft: _headerLeftController.text.trim(),
        headerRight: _headerRightController.text.trim(),
        footerCz: _footerCzController.text.trim(),
        footerEn: _footerEnController.text.trim(),
        currencies: currencies,
      ),
    );
  }

  /// Kiểm tra cập nhật: có bản mới thì hỏi, đồng ý thì tải bộ cài
  /// và cài đè, app tự mở lại.
  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final info = await checkForUpdate();
      if (!mounted) return;
      if (info == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Đã là bản mới nhất.')));
        return;
      }
      final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Có bản mới'),
          content: Text(
            'Bản ${versionLabel(info.number)} đã có sẵn (bản hiện tại ${versionLabel(currentBuildNumber)}). Cập nhật ngay?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Để sau'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cập nhật ngay'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đang tải bản mới…')));
      final installer = await downloadInstaller(info);
      await launchInstallerAndExit(installer.path);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kiểm tra cập nhật chưa được — xem lại mạng.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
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
          const _SectionTitle('THÔNG TIN CỬA HÀNG'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _TextEditRow(
                  label: 'Tên công ty',
                  controller: _companyNameController,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'IČ (mã số công ty)',
                  controller: _companyIdController,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'Trang web',
                  controller: _websiteController,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'Chữ phía trái trên đầu bảng',
                  controller: _headerLeftController,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'Chữ phía phải trên đầu bảng',
                  controller: _headerRightController,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'Chữ cuối bảng (tiếng Séc)',
                  controller: _footerCzController,
                  multiline: true,
                ),
                const _RowDivider(),
                _TextEditRow(
                  label: 'Chữ cuối bảng (tiếng Anh)',
                  controller: _footerEnController,
                  multiline: true,
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Để trống ô nào thì phần đó tự ẩn trên bảng.',
              style: TextStyle(fontSize: 13, color: iosSecondary),
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('LOẠI TIỀN'),
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (var i = 0; i < _currencies.length; i++) ...[
                  if (i > 0) const _RowDivider(),
                  _CurrencyEditBlock(
                    index: i,
                    edit: _currencies[i],
                    isFirst: i == 0,
                    isLast: i == _currencies.length - 1,
                    onPresetChanged: (code) => _onPresetChanged(i, code),
                    onFlagChanged: (flag) =>
                        setState(() => _currencies[i].flag = flag),
                    onMoveUp: () => _moveCurrency(i, -1),
                    onMoveDown: () => _moveCurrency(i, 1),
                    onDelete: () => _deleteCurrency(i),
                  ),
                ],
                if (_currencies.isNotEmpty) const _RowDivider(),
                _SettingsRow(
                  icon: Icons.add_circle,
                  tint: iosTeal,
                  title: 'Thêm loại tiền',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: iosSecondary,
                  ),
                  onTap: _addCurrency,
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Sửa xong bấm Lưu — bảng trên tivi đổi ngay, ngày tự theo ngày hiện tại.',
              style: TextStyle(fontSize: 13, color: iosSecondary),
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
                  icon: Icons.system_update,
                  tint: iosIndigo,
                  title: 'Kiểm tra cập nhật',
                  subtitle: 'Phiên bản ${versionLabel(currentBuildNumber)}',
                  trailing: _checkingUpdate
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right, color: iosSecondary),
                  onTap: _checkUpdate,
                ),
                const _RowDivider(),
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
            onPressed: _onSavePressed,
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

/// Trạng thái sửa 1 loại tiền trong Cài đặt: loại tiền có sẵn đã
/// chọn ([presetCode], null = tự nhập) + các ô nhập + cờ.
class _CurrencyEdit {
  final TextEditingController nameController;
  final TextEditingController codeController;
  final TextEditingController amountController;
  final TextEditingController buyController;
  final TextEditingController sellController;
  String flag;
  String? presetCode;

  _CurrencyEdit({
    required this.nameController,
    required this.codeController,
    required this.amountController,
    required this.buyController,
    required this.sellController,
    required this.flag,
    this.presetCode,
  });

  /// Mã khớp loại tiền có sẵn thì dropdown hiện đúng loại đó và
  /// tên/mã/số lượng/cờ lấy theo mẫu; không khớp thì tự nhập.
  factory _CurrencyEdit.fromRate(CurrencyRate rate) {
    final preset = presetForCode(rate.code);
    final edit = _CurrencyEdit(
      nameController: TextEditingController(text: rate.name),
      codeController: TextEditingController(text: rate.code),
      amountController: TextEditingController(text: '${rate.amount}'),
      buyController: TextEditingController(text: formatRate(rate.buy)),
      sellController: TextEditingController(text: formatRate(rate.sell)),
      flag: isKnownFlag(rate.flag) ? rate.flag : 'none',
      presetCode: preset?.code,
    );
    if (preset != null) edit.applyPreset(preset);
    return edit;
  }

  factory _CurrencyEdit.fromPreset(CurrencyPreset preset) {
    final edit = _CurrencyEdit.empty();
    edit.presetCode = preset.code;
    edit.applyPreset(preset);
    return edit;
  }

  factory _CurrencyEdit.empty() {
    return _CurrencyEdit(
      nameController: TextEditingController(),
      codeController: TextEditingController(),
      amountController: TextEditingController(text: '1'),
      buyController: TextEditingController(),
      sellController: TextEditingController(),
      flag: 'none',
    );
  }

  bool get isCustom => presetCode == null;

  /// Tự điền tên/mã/số lượng/cờ theo loại tiền có sẵn.
  void applyPreset(CurrencyPreset preset) {
    nameController.text = preset.name;
    codeController.text = preset.code;
    amountController.text = '${preset.amount}';
    flag = preset.flag;
  }

  void dispose() {
    nameController.dispose();
    codeController.dispose();
    amountController.dispose();
    buyController.dispose();
    sellController.dispose();
  }
}

/// Ô nhập chữ có nhãn phía trên, dùng chung cho Cài đặt.
class _LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool multiline;
  final bool numeric;
  final bool center;
  final String? hint;
  const _LabeledField({
    required this.label,
    required this.controller,
    this.multiline = false,
    this.numeric = false,
    this.center = false,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: iosSecondary)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : (multiline ? TextInputType.multiline : TextInputType.text),
          textAlign: center ? TextAlign.center : TextAlign.start,
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? 5 : 1,
          style: TextStyle(
            fontSize: multiline ? 14 : 16,
            fontWeight: numeric ? FontWeight.bold : FontWeight.w600,
            color: numeric ? iosIndigo : iosLabel,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            filled: true,
            fillColor: iosPageBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

/// Dropdown có nhãn phía trên, cùng kiểu ô nhập của Cài đặt.
class _LabeledDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;
  const _LabeledDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: iosSecondary)),
        const SizedBox(height: 4),
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: iosPageBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: iosLabel,
              ),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

/// 1 dòng sửa thông tin cửa hàng: nhãn + ô nhập hết chiều ngang.
class _TextEditRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool multiline;
  const _TextEditRow({
    required this.label,
    required this.controller,
    this.multiline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: _LabeledField(
        label: label,
        controller: controller,
        multiline: multiline,
      ),
    );
  }
}

/// Nút icon nhỏ (lên/xuống/xóa) trong khối sửa loại tiền.
class _SmallIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  const _SmallIconButton({
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 20),
      color: color,
      disabledColor: iosBorder,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      onPressed: onPressed,
    );
  }
}

/// Khối sửa 1 loại tiền: dropdown chọn loại tiền có sẵn (tự điền
/// tên/mã/số lượng/cờ) hoặc Tự nhập để gõ tay; giá mua/bán 2 ô
/// bằng nhau; nút lên/xuống/xóa.
class _CurrencyEditBlock extends StatelessWidget {
  final int index;
  final _CurrencyEdit edit;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<String?> onPresetChanged;
  final ValueChanged<String> onFlagChanged;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;
  const _CurrencyEditBlock({
    required this.index,
    required this.edit,
    required this.isFirst,
    required this.isLast,
    required this.onPresetChanged,
    required this.onFlagChanged,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Loại tiền ${index + 1}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: iosLabel,
                  ),
                ),
              ),
              _SmallIconButton(
                icon: Icons.arrow_upward,
                color: iosIndigo,
                onPressed: isFirst ? null : onMoveUp,
              ),
              _SmallIconButton(
                icon: Icons.arrow_downward,
                color: iosIndigo,
                onPressed: isLast ? null : onMoveDown,
              ),
              _SmallIconButton(
                icon: Icons.delete_outline,
                color: iosRed,
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _LabeledDropdown(
            label: 'Loại tiền',
            value: edit.presetCode ?? 'custom',
            items: [
              for (final preset in currencyPresets)
                DropdownMenuItem(value: preset.code, child: Text(preset.label)),
              const DropdownMenuItem(value: 'custom', child: Text('Tự nhập…')),
            ],
            onChanged: (value) =>
                onPresetChanged(value == 'custom' ? null : value),
          ),
          if (edit.isCustom) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _LabeledField(
                    label: 'Tên hiện trên bảng',
                    controller: edit.nameController,
                    hint: 'Ví dụ: Japonský jen',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _LabeledField(
                    label: 'Mã',
                    controller: edit.codeController,
                    center: true,
                    hint: 'JPY',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _LabeledField(
                    label: 'Số lượng',
                    controller: edit.amountController,
                    numeric: true,
                    center: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _LabeledDropdown(
                    label: 'Cờ',
                    value: edit.flag,
                    items: [
                      for (final option in flagOptions)
                        DropdownMenuItem(
                          value: option.code,
                          child: Text(option.label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) onFlagChanged(value);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _LabeledField(
                  label: 'Mua',
                  controller: edit.buyController,
                  numeric: true,
                  center: true,
                  hint: '23,50',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LabeledField(
                  label: 'Bán',
                  controller: edit.sellController,
                  numeric: true,
                  center: true,
                  hint: '24,50',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
