import 'package:flutter/material.dart' hide Text;
import 'package:hisaab/features/categorization/domain/brand_logos.dart';
import 'package:hisaab/features/categorization/domain/brand_style.dart';
import 'package:hisaab/shared/widgets/brand_logo.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Short label of a card network for the corner chip.
String? cardNetworkLabel(String? network) => switch (network) {
      'visa' => 'VISA',
      'mastercard' => 'MC',
      'rupay' => 'RuPay',
      'amex' => 'AMEX',
      'diners' => 'DC',
      'discover' => 'DISC',
      'jcb' => 'JCB',
      'maestro' => 'MAE',
      _ => null,
    };

/// Brand colour of a bank, ARGB, or null when it is not a known one.
int? bankColor(String bankName) {
  final key = BrandLogos.bank(bankName);
  return key == null ? null : brandColors[key];
}

/// Whether the dark theme is pure black (FR-28-12): the tap tint is left out
/// there, so the screen stays black.
bool isPureBlack(BuildContext context) {
  final s = Theme.of(context).colorScheme;
  return s.brightness == Brightness.dark &&
      s.surface.computeLuminance() < 0.004;
}

/// Splash and highlight of a card row when tapped: a soft wash of the bank's
/// colour; none on a pure black theme (FR-14-32).
({Color splash, Color highlight}) cardTapColors(
  BuildContext context,
  int? argb,
) {
  if (isPureBlack(context)) {
    return (splash: Colors.transparent, highlight: Colors.transparent);
  }
  final base =
      argb == null ? Theme.of(context).colorScheme.primary : Color(argb);
  return (
    splash: base.withValues(alpha: 0.22),
    highlight: base.withValues(alpha: 0.12),
  );
}

/// A card's badge: its bank's logo (a letter in the bank's colour when none is
/// bundled, or in the colour the user chose) with a small network chip in the
/// corner (FR-14-32).
class CardBadge extends StatelessWidget {
  /// Creates the badge.
  const CardBadge({
    required this.bankName,
    this.network,
    this.colorArgb,
    this.size = 36,
    super.key,
  });

  /// Issuer name.
  final String bankName;

  /// `visa`, `mastercard`, `rupay`, `amex`, ... or null.
  final String? network;

  /// A colour the user chose for the card, ARGB.
  final int? colorArgb;

  /// Side of the badge.
  final double size;

  @override
  Widget build(BuildContext context) {
    final logo = BrandLogos.bank(bankName);
    final color = colorArgb ?? bankColor(bankName);
    final label = cardNetworkLabel(network);
    final Widget base;
    if (logo != null && colorArgb == null) {
      base = BrandLogo(label: bankName, logoKey: logo, size: size);
    } else {
      final c = color == null
          ? Theme.of(context).colorScheme.secondaryContainer
          : Color(color);
      base = Container(
        key: const Key('card-badge-letter'),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text(
          bankName.trim().isEmpty ? '?' : bankName.trim()[0].toUpperCase(),
          style: TextStyle(
            fontSize: size * 0.46,
            fontWeight: FontWeight.w700,
            color: c.computeLuminance() > 0.55 ? Colors.black : Colors.white,
          ),
        ),
      );
    }
    if (label == null) return base;
    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: 0, top: 0, child: base),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              key: const Key('card-network-chip'),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 0.5,
                ),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 7,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
