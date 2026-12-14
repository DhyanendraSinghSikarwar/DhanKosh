import 'package:flutter/material.dart' hide Text;
import 'package:hisaab/features/categorization/domain/brand_style.dart';
import 'package:hisaab/shared/widgets/brand_logo.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// A brand colour made readable on the current theme: very light colours (a
/// yellow on white) are darkened a little and very dark ones (black on a dark
/// screen) lightened, keeping the hue (FR-09-34).
Color readableBrandColor(BuildContext context, int argb) {
  final c = Color(argb);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final l = c.computeLuminance();
  if (!dark && l > 0.55) return Color.lerp(c, Colors.black, 0.22)!;
  if (dark && l < 0.12) return Color.lerp(c, Colors.white, 0.45)!;
  return c;
}

/// The round-square badge of a branded payee: its logo, or a monogram in the
/// brand colour when no logo is bundled (FR-09-34).
class TxBrandBadge extends StatelessWidget {
  /// Creates the badge.
  const TxBrandBadge({required this.style, this.size = 38, super.key});

  /// The brand.
  final BrandStyle style;

  /// Side of the badge.
  final double size;

  @override
  Widget build(BuildContext context) {
    if (style.logoKey != null) {
      return BrandLogo(label: style.label, logoKey: style.logoKey, size: size);
    }
    final radius = BorderRadius.circular(size * 0.28);
    final color = Color(style.color);
    return Container(
      key: const Key('brand-monogram'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: radius),
      child: Text(
        style.label.trim().isEmpty ? '?' : style.label.trim()[0].toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.46,
          fontWeight: FontWeight.w700,
          color: color.computeLuminance() > 0.55 ? Colors.black : Colors.white,
        ),
      ),
    );
  }
}
