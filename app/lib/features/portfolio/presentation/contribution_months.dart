import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/phase3_providers.dart';
import 'package:hisaab/core/money/money.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// What was put into a pension or small-savings holding, added up month by
/// month from the SMS and mail that reported it (FR-16-45). Draws nothing
/// when there are none.
class ContributionMonths extends ConsumerWidget {
  /// Creates the list for holding [identifier].
  const ContributionMonths({required this.identifier, super.key});

  /// `NPS:1234`, `APY:5566`, `SSY:4321`, `EPF:…`.
  final String identifier;

  static const _names = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// `2026-09` as `Sep 2026`.
  static String label(String month) {
    final p = month.split('-');
    final m = p.length == 2 ? int.tryParse(p[1]) : null;
    return m == null || m < 1 || m > 12 ? month : '${_names[m - 1]} ${p[0]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return FutureBuilder(
      future:
          ref.read(holdingRepositoryProvider).contributionMonths(identifier),
      builder: (context, snap) {
        final rows = snap.data;
        if (rows == null || rows.isEmpty) return const SizedBox.shrink();
        final total = rows.fold<int>(0, (a, r) => a + r.totalMinor);
        String money(int minor) =>
            formatMoney(Money(minor), showPaise: minor % 100 != 0);
        return Column(
          key: const Key('contribution-months'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(t('Contributions by month'), style: text.titleSmall),
            const SizedBox(height: 6),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(label(r.month))),
                    Text(money(r.totalMinor)),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(t('Total added'), style: text.titleSmall),
                ),
                Text(
                  key: const Key('contribution-total'),
                  money(total),
                  style: text.titleSmall,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
