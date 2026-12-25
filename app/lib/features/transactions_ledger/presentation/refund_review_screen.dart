import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/refund_providers.dart';
import 'package:hisaab/core/money/money.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/ui/app_dates.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/empty_state.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Asks whether each found spend and refund belong together (FR-08-34).
class RefundReviewScreen extends ConsumerWidget {
  /// Creates the screen.
  const RefundReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pairs = ref.watch(refundPairsProvider).value ?? const [];
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    final answer = ref.read(refundAnswerProvider);
    final theme = Theme.of(context);

    Widget side(String label, LedgerTx x) => InkWell(
          onTap: () => context.push('/transaction/${x.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t(label), style: theme.textTheme.labelMedium),
                      Text(x.title, style: theme.textTheme.titleSmall),
                      Text(
                        '${AppDates.format(DateTime.fromMillisecondsSinceEpoch(x.timestamp))} · ${x.bankName}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  formatMoney(Money(x.amountMinor), masked: masked),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(t('Refunds to check'))),
      body: pairs.isEmpty
          ? EmptyState(
              key: const Key('refunds_empty'),
              icon: Icons.check_circle_outline,
              title: t('Nothing to review'),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(t('Yes leaves both out of spend, income and budgets.')),
                const SizedBox(height: 12),
                for (final p in pairs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: AppCard(
                      key: Key('refund_${p.spend.id}_${p.refund.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          side('Spend', p.spend),
                          const Divider(),
                          side('Refund', p.refund),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                key: const Key('refund_no'),
                                onPressed: () =>
                                    unawaited(answer(p, match: false)),
                                child: Text(t('Not a match')),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                key: const Key('refund_yes'),
                                onPressed: () =>
                                    unawaited(answer(p, match: true)),
                                child: Text(t('Yes, remove both')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
