// Hàm thuần của slideshow — đều là top-level, ngoài class, để test
// gọi trực tiếp được. Không động vào UI hay màn hình ở đây.
import 'dart:convert';
import 'dart:io';

/// Đuôi file ảnh chấp nhận (so sánh chữ thường).
const Set<String> imageExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.webp',
  '.bmp',
  '.gif',
};

/// Số giây mỗi ảnh: mặc định 10, cho phép 3–60.
const int defaultSecondsPerImage = 10;
const int minSecondsPerImage = 3;
const int maxSecondsPerImage = 60;

/// Thư mục ảnh mặc định: %USERPROFILE%\Pictures\BangGia.
String defaultImageFolder(String userProfile) {
  final home = userProfile.isEmpty ? Directory.current.path : userProfile;
  return '$home\\Pictures\\BangGia';
}

/// true khi đường dẫn là file ảnh theo đuôi (không phân biệt hoa/thường).
bool isImageFile(String path) {
  final lower = path.toLowerCase();
  final dot = lower.lastIndexOf('.');
  if (dot < 0) return false;
  return imageExtensions.contains(lower.substring(dot));
}

/// Rút gọn đường dẫn dài về 1 dòng có "..." ở giữa để hiện trong
/// Cài đặt: giữ phần đầu (ổ đĩa + thư mục đầu) và phần cuối (tên
/// thư mục), cắt phần giữa. Ngắn hơn giới hạn thì giữ nguyên.
String shortenMiddle(String text, {int maxLength = 42}) {
  if (text.length <= maxLength) return text;
  final keep = maxLength - 3;
  final head = (keep * 2) ~/ 3;
  final tail = keep - head;
  return '${text.substring(0, head)}...${text.substring(text.length - tail)}';
}

/// Liệt kê file ảnh trong thư mục (không đệ quy), xếp theo tên.
/// Thư mục không có / không đọc được thì trả về danh sách rỗng,
/// không bao giờ ném lỗi.
List<File> listImageFiles(Directory dir) {
  try {
    if (!dir.existsSync()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => isImageFile(f.path))
        .toList();
    files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    return files;
  } catch (_) {
    return const [];
  }
}

/// Chỉ số ảnh kế tiếp, quay vòng. count <= 0 thì trả 0.
int nextIndex(int current, int count) {
  if (count <= 0) return 0;
  return (current + 1) % count;
}

/// Chỉ số ảnh trước đó, quay vòng. count <= 0 thì trả 0.
int prevIndex(int current, int count) {
  if (count <= 0) return 0;
  return (current - 1 + count) % count;
}

/// Kẹp số giây mỗi ảnh vào 3–60.
int clampSeconds(int value) {
  if (value < minSecondsPerImage) return minSecondsPerImage;
  if (value > maxSecondsPerImage) return maxSecondsPerImage;
  return value;
}

/// Đọc số giây người dùng nhập: số hợp lệ thì kẹp 3–60,
/// không đọc được thì giữ giá trị cũ (fallback).
int parseSeconds(String text, {int fallback = defaultSecondsPerImage}) {
  final value = int.tryParse(text.trim());
  if (value == null) return clampSeconds(fallback);
  return clampSeconds(value);
}

/// Chế độ màn hình: 'auto' = màn phụ (không phải màn chính),
/// '1'/'2'... = màn số đó. JSON cũ chưa có trường này thì về 'auto'.
String parseDisplayMode(dynamic value) {
  if (value is String) {
    if (value == displayModeAuto) return displayModeAuto;
    final n = int.tryParse(value);
    if (n != null && n >= 1) return value;
  }
  return displayModeAuto;
}

/// Chế độ chọn màn hình, dùng chung với screen_setup.dart.
const String displayModeAuto = 'auto';

/// Tỉ giá mặc định của bảng TONY POTRAVINY (26.12.2026).
const double defaultEurBuy = 23.00;
const double defaultEurSell = 24.44;
const double defaultUsdBuy = 20.00;
const double defaultUsdSell = 22.90;
const double defaultGbpBuy = 27.29;
const double defaultGbpSell = 29.29;
const double defaultChfBuy = 25.02;
const double defaultChfSell = 26.45;

/// Thông tin cửa hàng mặc định trên bảng (sửa được trong Cài đặt,
/// để trống thì phần đó tự ẩn trên bảng).
const String defaultCompanyName = 'TONY POTRAVINY s.r.o.';
const String defaultCompanyId = '23142791';
const String defaultWebsite = 'www.prahaexchange.cz';
const String defaultHeaderLeft = '0 % poplatek';
const String defaultHeaderRight = 'commission 0 %';
const String defaultFooterCz =
    'Klient má právo odstoupit od smlouvy o směnárenském obchodu do 3 hodin po jeho provedení, a to v provozovně, kde byl obchod proveden. Odstoupení se musí vztahovat na celý rozsah obchodu. Přesahuje-li částka složená klientem hodnotu 1000 EUR, odstoupení se musí vztahovat na část obchodu odpovídající částce 1000 EUR složených klientem. Lhůta pro odstoupení běží pouze během provozní doby uvedené na dokladu o provedení obchodu. Úplnou informaci o právu klienta poskytujeme vždy na dokladu o obchodu nebo na vyžádání.';
const String defaultFooterEn =
    "The client can withdraw from the foreign exchange trade contract within 3 hours of its finalisation, in the branch where the trade was transacted. The withdrawal must apply to the entire extent of the contract. If the amount presented by the client exceeds 1000 EUR, the withdrawal applies to the extent to which the sum corresponds to the sum of 1000 EUR paid by the client. The withdrawal period applies only during working hours stated on the final receipt. Full information about client's rights will always be provided on the final receipt or on request.";

/// 1 lựa chọn cờ cho loại tiền: mã lưu trong JSON + nhãn tiếng Việt
/// hiện trong Cài đặt. Bảng vẽ cờ theo mã (lib/rate_board.dart).
class FlagOption {
  final String code;
  final String label;
  const FlagOption(this.code, this.label);
}

/// Danh sách cờ chọn được trong Cài đặt.
const List<FlagOption> flagOptions = [
  FlagOption('none', 'Không cờ'),
  FlagOption('eu', 'Châu Âu (EU)'),
  FlagOption('us', 'Mỹ'),
  FlagOption('uk', 'Anh'),
  FlagOption('ch', 'Thụy Sĩ'),
  FlagOption('au', 'Úc'),
  FlagOption('ca', 'Canada'),
  FlagOption('jp', 'Nhật Bản'),
  FlagOption('pl', 'Ba Lan'),
  FlagOption('hu', 'Hungary'),
  FlagOption('ua', 'Ukraina'),
  FlagOption('ro', 'Rumani'),
  FlagOption('tr', 'Thổ Nhĩ Kỳ'),
  FlagOption('cn', 'Trung Quốc'),
  FlagOption('dk', 'Đan Mạch'),
  FlagOption('se', 'Thụy Điển'),
  FlagOption('no', 'Na Uy'),
];

/// true khi [code] là 1 mã cờ trong [flagOptions].
bool isKnownFlag(String code) => flagOptions.any((f) => f.code == code);

/// 1 loại tiền trên bảng: tên hiện trên bảng, mã (EUR...), số lượng
/// (1, hoặc 100 như JPY/HUF), giá mua/bán và cờ.
class CurrencyRate {
  final String name;
  final String code;
  final int amount;
  final double buy;
  final double sell;
  final String flag;

  const CurrencyRate({
    required this.name,
    required this.code,
    this.amount = 1,
    required this.buy,
    required this.sell,
    this.flag = 'none',
  });

  CurrencyRate copyWith({
    String? name,
    String? code,
    int? amount,
    double? buy,
    double? sell,
    String? flag,
  }) {
    return CurrencyRate(
      name: name ?? this.name,
      code: code ?? this.code,
      amount: amount ?? this.amount,
      buy: buy ?? this.buy,
      sell: sell ?? this.sell,
      flag: flag ?? this.flag,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'code': code,
    'amount': amount,
    'buy': buy,
    'sell': sell,
    'flag': flag,
  };

  /// Đọc 1 loại tiền từ JSON. Sai kiểu thì về giá trị an toàn
  /// (số lượng 1, giá 0, không cờ) — không bao giờ ném lỗi.
  factory CurrencyRate.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final code = json['code'];
    final amount = json['amount'];
    final flag = json['flag'];
    return CurrencyRate(
      name: name is String ? name : '',
      code: code is String ? code : '',
      amount: amount is int && amount > 0 ? amount : 1,
      buy: _rateFromJson(json['buy'], 0),
      sell: _rateFromJson(json['sell'], 0),
      flag: flag is String && isKnownFlag(flag) ? flag : 'none',
    );
  }
}

/// 1 loại tiền có sẵn để chọn trong Cài đặt — chọn là tự điền
/// tên/mã/số lượng/cờ, khỏi đánh tay. Giá mua/bán vẫn nhập riêng.
class CurrencyPreset {
  final String name;
  final String code;
  final int amount;
  final String flag;
  const CurrencyPreset({
    required this.name,
    required this.code,
    this.amount = 1,
    required this.flag,
  });

  /// Nhãn hiện trong dropdown, vd 'EUR — Euro'.
  String get label => '$code — $name';
}

/// Danh sách loại tiền có sẵn trong Cài đặt.
const List<CurrencyPreset> currencyPresets = [
  CurrencyPreset(name: 'Euro', code: 'EUR', flag: 'eu'),
  CurrencyPreset(name: 'Americký dolar', code: 'USD', flag: 'us'),
  CurrencyPreset(name: 'Anglická libra', code: 'GBP', flag: 'uk'),
  CurrencyPreset(name: 'Švýcarský frank', code: 'CHF', flag: 'ch'),
  CurrencyPreset(name: 'Australský dolar', code: 'AUD', flag: 'au'),
  CurrencyPreset(name: 'Kanadský dolar', code: 'CAD', flag: 'ca'),
  CurrencyPreset(name: 'Japonský jen', code: 'JPY', amount: 100, flag: 'jp'),
  CurrencyPreset(name: 'Polský zlotý', code: 'PLN', flag: 'pl'),
  CurrencyPreset(name: 'Maďarský forint', code: 'HUF', amount: 100, flag: 'hu'),
  CurrencyPreset(name: 'Ukrajinská hřivna', code: 'UAH', flag: 'ua'),
  CurrencyPreset(name: 'Rumunský leu', code: 'RON', flag: 'ro'),
  CurrencyPreset(name: 'Turecká lira', code: 'TRY', flag: 'tr'),
  CurrencyPreset(name: 'Čínský jüan', code: 'CNY', flag: 'cn'),
  CurrencyPreset(name: 'Dánská koruna', code: 'DKK', flag: 'dk'),
  CurrencyPreset(name: 'Švédská koruna', code: 'SEK', flag: 'se'),
  CurrencyPreset(name: 'Norská koruna', code: 'NOK', flag: 'no'),
];

/// Loại tiền có sẵn khớp [code] (không phân biệt hoa/thường),
/// không khớp thì null (coi như tự nhập).
CurrencyPreset? presetForCode(String code) {
  final normalized = code.trim().toUpperCase();
  for (final preset in currencyPresets) {
    if (preset.code == normalized) return preset;
  }
  return null;
}

/// 4 loại tiền mặc định của bảng TONY POTRAVINY.
const List<CurrencyRate> defaultCurrencies = [
  CurrencyRate(
    name: 'Euro',
    code: 'EUR',
    buy: defaultEurBuy,
    sell: defaultEurSell,
    flag: 'eu',
  ),
  CurrencyRate(
    name: 'Americký dolar',
    code: 'USD',
    buy: defaultUsdBuy,
    sell: defaultUsdSell,
    flag: 'us',
  ),
  CurrencyRate(
    name: 'Anglická libra',
    code: 'GBP',
    buy: defaultGbpBuy,
    sell: defaultGbpSell,
    flag: 'uk',
  ),
  CurrencyRate(
    name: 'Švýcarský frank',
    code: 'CHF',
    buy: defaultChfBuy,
    sell: defaultChfSell,
    flag: 'ch',
  ),
];

/// Đọc tỉ giá người dùng nhập: chấp nhận dấu phẩy hoặc dấu chấm
/// thập phân ("23,5" / "23.5"). Không đọc được hoặc <= 0 thì null.
double? parseRate(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value <= 0) return null;
  return value;
}

/// Hiện tỉ giá kiểu Séc: 2 số thập phân, dấu phẩy ("23,00").
String formatRate(double value) =>
    value.toStringAsFixed(2).replaceAll('.', ',');

/// Ngày hiện trên bảng: dd.MM.yyyy theo ngày hiện tại của máy.
String formatBoardDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d.$m.${date.year}';
}

double _rateFromJson(dynamic value, double fallback) {
  if (value is num && value > 0) return value.toDouble();
  return fallback;
}

String _stringFromJson(dynamic value, String fallback) {
  // Chuỗi rỗng là lựa chọn của người dùng (ẩn phần đó) nên giữ nguyên,
  // chỉ thiếu/sai kiểu mới về mặc định.
  return value is String ? value : fallback;
}

/// Dựng danh sách loại tiền từ JSON: có 'currencies' hợp lệ thì dùng,
/// không thì dựng từ các trường cũ eurBuy.../chfSell của windows-4
/// (thiếu nữa thì giá mặc định).
List<CurrencyRate> _currenciesFromJson(Map<String, dynamic> json) {
  final raw = json['currencies'];
  if (raw is List) {
    final parsed = <CurrencyRate>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        final currency = CurrencyRate.fromJson(item);
        if (currency.name.trim().isNotEmpty &&
            currency.code.trim().isNotEmpty) {
          parsed.add(currency);
        }
      }
    }
    if (parsed.isNotEmpty) return parsed;
  }
  return [
    CurrencyRate(
      name: 'Euro',
      code: 'EUR',
      buy: _rateFromJson(json['eurBuy'], defaultEurBuy),
      sell: _rateFromJson(json['eurSell'], defaultEurSell),
      flag: 'eu',
    ),
    CurrencyRate(
      name: 'Americký dolar',
      code: 'USD',
      buy: _rateFromJson(json['usdBuy'], defaultUsdBuy),
      sell: _rateFromJson(json['usdSell'], defaultUsdSell),
      flag: 'us',
    ),
    CurrencyRate(
      name: 'Anglická libra',
      code: 'GBP',
      buy: _rateFromJson(json['gbpBuy'], defaultGbpBuy),
      sell: _rateFromJson(json['gbpSell'], defaultGbpSell),
      flag: 'uk',
    ),
    CurrencyRate(
      name: 'Švýcarský frank',
      code: 'CHF',
      buy: _rateFromJson(json['chfBuy'], defaultChfBuy),
      sell: _rateFromJson(json['chfSell'], defaultChfSell),
      flag: 'ch',
    ),
  ];
}

/// Cài đặt của app. fromJson chấp nhận thiếu/sai kiểu thì về mặc định.
class AppSettings {
  final String folder;
  final int secondsPerImage;
  final bool autostart;
  final String displayMode;
  final String companyName;
  final String companyId;
  final String website;
  final String headerLeft;
  final String headerRight;
  final String footerCz;
  final String footerEn;
  final List<CurrencyRate> currencies;

  const AppSettings({
    required this.folder,
    required this.secondsPerImage,
    required this.autostart,
    this.displayMode = displayModeAuto,
    this.companyName = defaultCompanyName,
    this.companyId = defaultCompanyId,
    this.website = defaultWebsite,
    this.headerLeft = defaultHeaderLeft,
    this.headerRight = defaultHeaderRight,
    this.footerCz = defaultFooterCz,
    this.footerEn = defaultFooterEn,
    this.currencies = defaultCurrencies,
  });

  AppSettings copyWith({
    String? folder,
    int? secondsPerImage,
    bool? autostart,
    String? displayMode,
    String? companyName,
    String? companyId,
    String? website,
    String? headerLeft,
    String? headerRight,
    String? footerCz,
    String? footerEn,
    List<CurrencyRate>? currencies,
  }) {
    return AppSettings(
      folder: folder ?? this.folder,
      secondsPerImage: secondsPerImage ?? this.secondsPerImage,
      autostart: autostart ?? this.autostart,
      displayMode: displayMode ?? this.displayMode,
      companyName: companyName ?? this.companyName,
      companyId: companyId ?? this.companyId,
      website: website ?? this.website,
      headerLeft: headerLeft ?? this.headerLeft,
      headerRight: headerRight ?? this.headerRight,
      footerCz: footerCz ?? this.footerCz,
      footerEn: footerEn ?? this.footerEn,
      currencies: currencies ?? this.currencies,
    );
  }

  Map<String, dynamic> toJson() => {
    'folder': folder,
    'secondsPerImage': secondsPerImage,
    'autostart': autostart,
    'displayMode': displayMode,
    'companyName': companyName,
    'companyId': companyId,
    'website': website,
    'headerLeft': headerLeft,
    'headerRight': headerRight,
    'footerCz': footerCz,
    'footerEn': footerEn,
    'currencies': [for (final c in currencies) c.toJson()],
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final folder = json['folder'];
    final seconds = json['secondsPerImage'];
    final autostart = json['autostart'];
    return AppSettings(
      folder: folder is String && folder.isNotEmpty
          ? folder
          : defaultImageFolder(Platform.environment['USERPROFILE'] ?? ''),
      secondsPerImage: seconds is int
          ? clampSeconds(seconds)
          : defaultSecondsPerImage,
      autostart: autostart is bool ? autostart : false,
      displayMode: parseDisplayMode(json['displayMode']),
      companyName: _stringFromJson(json['companyName'], defaultCompanyName),
      companyId: _stringFromJson(json['companyId'], defaultCompanyId),
      website: _stringFromJson(json['website'], defaultWebsite),
      headerLeft: _stringFromJson(json['headerLeft'], defaultHeaderLeft),
      headerRight: _stringFromJson(json['headerRight'], defaultHeaderRight),
      footerCz: _stringFromJson(json['footerCz'], defaultFooterCz),
      footerEn: _stringFromJson(json['footerEn'], defaultFooterEn),
      currencies: _currenciesFromJson(json),
    );
  }
}

/// Đọc cài đặt từ chuỗi JSON. Chuỗi rỗng/sai thì về mặc định.
AppSettings parseSettingsJson(String text, {String userProfile = ''}) {
  if (text.trim().isEmpty) {
    return AppSettings(
      folder: defaultImageFolder(userProfile),
      secondsPerImage: defaultSecondsPerImage,
      autostart: false,
    );
  }
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) return AppSettings.fromJson(decoded);
  } catch (_) {
    // Rơi xuống mặc định bên dưới.
  }
  return AppSettings(
    folder: defaultImageFolder(userProfile),
    secondsPerImage: defaultSecondsPerImage,
    autostart: false,
  );
}

/// Ghi cài đặt ra chuỗi JSON (để lưu file).
String settingsToJson(AppSettings settings) => jsonEncode(settings.toJson());
