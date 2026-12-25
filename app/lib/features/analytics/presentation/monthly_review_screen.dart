import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/analytics_providers.dart';
import 'package:hisaab/core/money/money.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/analytics/domain/analytics_math.dart';
import 'package:hisaab/features/analytics/domain/civil_date.dart';
import 'package:hisaab/features/analytics/domain/monthly_review.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/empty_state.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Month in short: totals, top categories, biggest payments, fees
/// (FR-18-31). Opens on last month.
class MonthlyReviewScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const MonthlyReviewScreen({this.header, this.business = false, super.key});

  /// Book chips, bound by the router.
  final Widget? header;

  /// Words the summary as money in, money out and profit (FR-18-32).
  final bool business;

  @override
  ConsumerState<MonthlyReviewScreen> createState() => _State();
}

class _State extends ConsumerState<MonthlyReviewScreen> {
  int _back = 1;

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(monthlyReviewProvider(_back)).value;
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    final theme = Theme.of(context);
    String money(int minor) => formatMoney(Money(minor), masked: masked);

    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: 12),
              Text(value, style: theme.textTheme.titleSmall),
            ],
          ),
        );

    Widget card(String title, List<Widget> rows, {Key? key}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            key: key,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t(title), style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                ...rows,
              ],
            ),
          ),
        );

    final today = dayOf(DateTime.now().millisecondsSinceEpoch);
    final month = addMonths(DateTime.utc(today.year, today.month), -_back);
    return Scaffold(
      appBar: AppBar(title: Text(t('Monthly review'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.header != null) widget.header!,
          Row(
            children: [
              IconButton(
                key: const Key('review_previous'),
                tooltip: t('Previous month'),
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _back++),
              ),
              Expanded(
                child: Text(
                  AnalyticsMath.monthLabel(month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                key: const Key('review_next'),
                tooltip: t('Next month'),
                icon: const Icon(Icons.chevron_right),
                onPressed: _back == 0 ? null : () => setState(() => _back--),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (r == null)
            const SizedBox.shrink()
          else if (r.isEmpty)
            EmptyState(
              key: const Key('review_empty'),
              icon: Icons.inbox_outlined,
              title: t('Nothing found yet'),
              hint: t('No payments in this month.'),
            )
          else
            ..._cards(r, money, line, card),
        ],
      ),
    );
  }

  List<Widget> _cards(
    MonthlyReview r,
    String Function(int) money,
    Widget Function(String, String) line,
    Widget Function(String, List<Widget>, {Key? key}) card,
  ) =>
      [
        card('Summary', key: const Key('review_summary'), [
          if (widget.business) ...[
            line(t('Money in'), money(r.income)),
            line(t('Money out'), money(r.spent)),
            line(t('Profit'), money(r.kept)),
            line(t('Month before'), money(r.previousSpent)),
          ] else ...[
            line(t('Spent'), money(r.spent)),
            line(t('Month before'), money(r.previousSpent)),
            line(t('Income'), money(r.income)),
            line(t('Invested'), money(r.invested)),
            line(t('Left from income'), money(r.kept)),
          ],
        ]),
        if (r.categories.isNotEmpty)
          card('Top categories', [
            for (final (c, v) in r.categories) line(t(c.label), money(v)),
          ]),
        if (r.biggest.isNotEmpty)
          card('Biggest payments', [
            for (final x in r.biggest)
              line(
                x.alias ?? x.merchant ?? x.bankName,
                money(x.inrMinor ?? x.amountMinor),
              ),
          ]),
        card('Bank fees and charges', key: const Key('review_fees'), [
          if (r.fees.isEmpty)
            Text(t('None found'))
          else ...[
            line(t('Total'), money(r.feesTotal)),
            for (final x in r.fees)
              line(
                x.merchant ?? x.bankName,
                money(x.inrMinor ?? x.amountMinor),
              ),
          ],
        ]),
      ];
}
