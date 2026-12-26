// Hệ thiết kế iOS — giống app chấm công Gio-Lam:
// indigo #4554D9, blue #1F7AF5, teal #0DC4A8, nền trang xám nhạt #F2F2F7,
// thẻ trắng bo 20 + bóng đen 5% + viền đen 7%, font Lexend.
// Chỉ dùng cho panel Cài đặt và màn hình chờ khi chưa có ảnh;
// màn slideshow chính vẫn là ảnh phủ kín toàn màn hình, nền đen.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

const iosIndigo = Color(0xFF4554D9);
const iosBlue = Color(0xFF1F7AF5);
const iosTeal = Color(0xFF0DC4A8);
const iosPageBg = Color(0xFFF2F2F7);
const iosLabel = Color(0xFF1C1C1E);
const iosSecondary = Color(0xFF6E6E73);
const iosBorder = Color(0x12000000); // đen 7%
const iosRed = Color(0xFFFF3B30);

const iosBrandGradient = LinearGradient(
  colors: [iosIndigo, iosBlue, iosTeal],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Thẻ trắng kiểu iOS: bo góc 20, bóng đen 5% (blur 12, y 5),
/// viền 1px đen 7%.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: iosBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Ô icon vuông bo góc: nền màu tint 12%, icon màu tint.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  const IconTile({super.key, required this.icon, required this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 16, color: tint),
    );
  }
}

/// Nút chính: nền gradient thương hiệu, chữ trắng, bo góc 14, cao ~48.
class PrimaryButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData? icon;
  final String label;
  final bool destructive;
  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Container(
        decoration: BoxDecoration(
          gradient: destructive ? null : iosBrandGradient,
          color: destructive ? iosRed : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
          onPressed: onPressed,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút phụ: nền màu tint 11%, chữ màu tint.
class TintedButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData? icon;
  final String label;
  final Color tint;
  const TintedButton({
    super.key,
    required this.label,
    required this.tint,
    this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(13),
        ),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
          onPressed: onPressed,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: tint, size: 17),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nhãn nhóm trong sheet: 13px đậm xám.
class SheetLabel extends StatelessWidget {
  final String text;
  const SheetLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: iosSecondary,
      ),
    );
  }
}
