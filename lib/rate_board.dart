// Bảng tỉ giá vẽ trực tiếp trong app (không còn ảnh tĩnh): tỉ giá
// lấy từ Cài đặt, ngày tự theo ngày hiện tại của máy nên mỗi ngày
// chỉ cần sửa giá trong Cài đặt (Esc), không phải làm lại ảnh.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'slideshow_logic.dart';

const _maroon = Color(0xFF80141C);
const _navy = Color(0xFF101236);
const _cyan = Color(0xFF46BEDC);
const _headerBg = Color(0xFFEEF0F8);

class _RateRow {
  final String name;
  final String code;
  final double buy;
  final double sell;
  final String flag;
  const _RateRow(this.name, this.code, this.buy, this.sell, this.flag);
}

/// Bảng tỉ giá toàn màn hình, thiết kế ở khổ 1920×1080 rồi co giãn
/// vừa màn hình chiếu, giữ đúng tỉ lệ 16:9.
class RateBoard extends StatelessWidget {
  final AppSettings settings;
  final DateTime date;
  const RateBoard({super.key, required this.settings, required this.date});

  @override
  Widget build(BuildContext context) {
    final rows = [
      _RateRow('Euro', 'EUR', settings.eurBuy, settings.eurSell, 'eu'),
      _RateRow(
        'Americký dolar',
        'USD',
        settings.usdBuy,
        settings.usdSell,
        'us',
      ),
      _RateRow(
        'Anglická libra',
        'GBP',
        settings.gbpBuy,
        settings.gbpSell,
        'uk',
      ),
      _RateRow(
        'Švýcarský frank',
        'CHF',
        settings.chfBuy,
        settings.chfSell,
        'ch',
      ),
    ];
    return ColoredBox(
      color: _headerBg,
      child: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1920,
              height: 1080,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  _tableHeader(),
                  for (var i = 0; i < rows.length; i++)
                    _row(rows[i], alternate: i.isOdd),
                  Expanded(child: _footer()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    const style = TextStyle(
      fontSize: 42,
      fontWeight: FontWeight.bold,
      color: _maroon,
    );
    return Container(
      color: _headerBg,
      padding: const EdgeInsets.fromLTRB(60, 30, 60, 18),
      child: Column(
        children: [
          Row(
            children: [
              const Text('0 % poplatek', style: style),
              const Expanded(
                child: Text(
                  'TONY POTRAVINY s.r.o.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: _maroon,
                  ),
                ),
              ),
              const Text('commission 0 %', style: style),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'IČ / Company ID: 23142791',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: _maroon,
                  ),
                ),
              ),
              SizedBox(width: 70),
              Text(
                'www.prahaexchange.cz',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: _maroon,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tableHeader() {
    const cyan = TextStyle(
      fontSize: 25,
      fontWeight: FontWeight.bold,
      color: _cyan,
    );
    return Container(
      height: 62,
      color: _navy,
      child: Row(
        children: [
          Expanded(
            flex: 900,
            child: Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(
                'Kurzovní lístek / exchange rate: ${formatBoardDate(date)}',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(
            width: 330,
            child: Text('kód měny', textAlign: TextAlign.center, style: cyan),
          ),
          const SizedBox(
            width: 345,
            child: Text(
              'my nakupujeme / we buy',
              textAlign: TextAlign.center,
              style: cyan,
            ),
          ),
          const SizedBox(
            width: 345,
            child: Text(
              'my prodáváme / we sell',
              textAlign: TextAlign.center,
              style: cyan,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(_RateRow row, {required bool alternate}) {
    final top = alternate ? const Color(0xFF8C080E) : const Color(0xFFA5080E);
    final bottom = alternate
        ? const Color(0xFF5F0509)
        : const Color(0xFF6E0509);
    const white = TextStyle(
      fontSize: 52,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    );
    return Container(
      height: 142,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ),
        border: const Border(
          top: BorderSide(color: Color(0xFFDCDCE6), width: 2),
        ),
      ),
      child: Row(
        children: [
          SizedBox(width: 110, child: Center(child: _Flag(row.flag))),
          Expanded(
            flex: 790,
            child: Padding(
              padding: const EdgeInsets.only(left: 20),
              child: Text(row.name, style: white),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              '1',
              textAlign: TextAlign.right,
              style: white.copyWith(fontSize: 46),
            ),
          ),
          SizedBox(
            width: 220,
            child: Padding(
              padding: const EdgeInsets.only(left: 20),
              child: Text(
                '${row.code} ->>',
                style: white.copyWith(fontSize: 42),
              ),
            ),
          ),
          SizedBox(
            width: 345,
            child: Padding(
              padding: const EdgeInsets.only(right: 30),
              child: Text(
                '${formatRate(row.buy)} CZK',
                textAlign: TextAlign.right,
                style: white,
              ),
            ),
          ),
          SizedBox(
            width: 345,
            child: Padding(
              padding: const EdgeInsets.only(right: 30),
              child: Text(
                '${formatRate(row.sell)} CZK',
                textAlign: TextAlign.right,
                style: white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    const style = TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    );
    return Container(
      color: const Color(0xFFD61818),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Klient má právo odstoupit od smlouvy o směnárenském obchodu do 3 hodin po jeho provedení, a to v provozovně, kde byl obchod proveden. Odstoupení se musí vztahovat na celý rozsah obchodu. Přesahuje-li částka složená klientem hodnotu 1000 EUR, odstoupení se musí vztahovat na část obchodu odpovídající částce 1000 EUR složených klientem. Lhůta pro odstoupení běží pouze během provozní doby uvedené na dokladu o provedení obchodu. Úplnou informaci o právu klienta poskytujeme vždy na dokladu o obchodu nebo na vyžádání.',
            style: style,
          ),
          SizedBox(height: 10),
          Text(
            "The client can withdraw from the foreign exchange trade contract within 3 hours of its finalisation, in the branch where the trade was transacted. The withdrawal must apply to the entire extent of the contract. If the amount presented by the client exceeds 1000 EUR, the withdrawal applies to the extent to which the sum corresponds to the sum of 1000 EUR paid by the client. The withdrawal period applies only during working hours stated on the final receipt. Full information about client's rights will always be provided on the final receipt or on request.",
            style: style,
          ),
        ],
      ),
    );
  }
}

/// Cờ vẽ đơn giản bằng CustomPaint (không dùng emoji cờ vì Windows
/// hiện emoji cờ thành 2 chữ cái).
class _Flag extends StatelessWidget {
  final String kind;
  const _Flag(this.kind);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      height: 94,
      child: CustomPaint(painter: _FlagPainter(kind)),
    );
  }
}

class _FlagPainter extends CustomPainter {
  final String kind;
  const _FlagPainter(this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    Paint fill(Color c) => Paint()..color = c;
    switch (kind) {
      case 'eu':
        canvas.drawRect(rect, fill(const Color(0xFF003399)));
        for (var i = 0; i < 12; i++) {
          final a = 2 * math.pi * i / 12 - math.pi / 2;
          canvas.drawCircle(
            Offset(
              w / 2 + math.cos(a) * w * 0.30,
              h / 2 + math.sin(a) * h * 0.32,
            ),
            5,
            fill(const Color(0xFFFFCC00)),
          );
        }
      case 'us':
        for (var i = 0; i < 7; i++) {
          canvas.drawRect(
            Rect.fromLTWH(0, i * h / 7, w, h / 7),
            fill(i.isEven ? const Color(0xFFB32234) : Colors.white),
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w * 0.45, h * 4 / 7),
          fill(const Color(0xFF0A3161)),
        );
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 5; c++) {
            canvas.drawCircle(
              Offset(8 + c * w * 0.085, 8 + r * h * 0.13),
              3,
              fill(Colors.white),
            );
          }
        }
      case 'uk':
        canvas.drawRect(rect, fill(const Color(0xFF012169)));
        final white = Paint()
          ..color = Colors.white
          ..strokeWidth = 14;
        canvas.drawLine(Offset.zero, Offset(w, h), white);
        canvas.drawLine(Offset(0, h), Offset(w, 0), white);
        final red = Paint()
          ..color = const Color(0xFFC8102E)
          ..strokeWidth = 5;
        canvas.drawLine(Offset.zero, Offset(w, h), red);
        canvas.drawLine(Offset(0, h), Offset(w, 0), red);
        canvas.drawRect(
          Rect.fromLTWH(w / 2 - 13, 0, 26, h),
          fill(Colors.white),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, h / 2 - 13, w, 26),
          fill(Colors.white),
        );
        canvas.drawRect(
          Rect.fromLTWH(w / 2 - 8, 0, 16, h),
          fill(const Color(0xFFC8102E)),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, h / 2 - 8, w, 16),
          fill(const Color(0xFFC8102E)),
        );
      default: // ch
        canvas.drawRect(rect, fill(const Color(0xFFDA291C)));
        canvas.drawRect(
          Rect.fromLTWH(w / 2 - 11, h * 0.18, 22, h * 0.64),
          fill(Colors.white),
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.22, h / 2 - 11, w * 0.56, 22),
          fill(Colors.white),
        );
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.kind != kind;
}
