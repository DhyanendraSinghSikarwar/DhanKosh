import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/tracker_providers.dart';
import 'package:hisaab/core/money/money.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/ipo_insurance/domain/tracker.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/ui/app_dates.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/empty_state.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';
import 'package:parser_core/parser_core.dart' show IpoStage, PolicyKind;

/// IPO applications and insurance policies read from messages (F-42).
class TrackerScreen extends ConsumerWidget {
  /// Creates the screen.
  const TrackerScreen({super.key});

  static String _stage(IpoApplication a) => switch (a.stage) {
        IpoStage.applied => 'Applied, amount blocked',
        IpoStage.released => 'Amount released',
        IpoStage.notAllotted => 'Not allotted',
        IpoStage.allotted =>
          a.shares == null ? 'Allotted' : 'Allotted ${a.shares} shares',
      };

  static String _kind(PolicyKind k) => switch (k) {
        PolicyKind.health => 'Health',
        PolicyKind.life => 'Life',
        PolicyKind.motor => 'Vehicle',
        PolicyKind.other => 'Insurance',
      };

  static String _date(int ms) => AppDates.format(
        DateTime.fromMillisecondsSinceEpoch(ms),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ipos = ref.watch(ipoApplicationsProvider).value ?? const [];
    final policies = ref.watch(insurancePoliciesProvider).value ?? const [];
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    final theme = Theme.of(context);
    String money(int minor) => formatMoney(Money(minor), masked: masked);

    Widget card({
      required Key key,
      required String title,
      required String subtitle,
      required VoidCallback onRemove,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            key: key,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: t('Remove'),
                  icon: const Icon(Icons.close),
                  onPressed: onRemove,
                ),
              ],
            ),
          ),
        );

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(t(text), style: theme.textTheme.titleMedium),
        );

    final repo = ref.read(trackerRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t('IPO and insurance'))),
      body: ipos.isEmpty && policies.isEmpty
          ? EmptyState(
              key: const Key('tracker_empty'),
              icon: Icons.inbox_outlined,
              title: t('Nothing found yet'),
              hint: t('Filled from IPO and insurer SMS and email.'),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (ipos.isNotEmpty) heading('IPO applications'),
                for (final a in ipos)
                  card(
                    key: Key('ipo_${a.company}_${a.updatedAt}'),
                    title: a.company.isEmpty ? 'IPO' : a.company,
                    subtitle: [
                      _stage(a),
                      if (a.amountMinor != null) money(a.amountMinor!),
                      _date(a.updatedAt),
                    ].join(' · '),
                    onRemove: () => unawaited(repo.removeIpo(a)),
                  ),
                if (policies.isNotEmpty) heading('Insurance policies'),
                for (final p in policies)
                  card(
                    key: Key('policy_${p.insurer}_${p.policyLast4}'),
                    title: '${p.insurer} ••${p.policyLast4}',
                    subtitle: [
                      _kind(p.kind),
                      if (p.sumInsuredMinor != null)
                        'Cover ${money(p.sumInsuredMinor!)}',
                      if (p.premiumMinor != null)
                        'Premium ${money(p.premiumMinor!)}',
                      if (p.dueEpochDay != null)
                        'Due ${_date(p.dueEpochDay! * 86400000)}',
                    ].join(' · '),
                    onRemove: () => unawaited(repo.removePolicy(p)),
                  ),
              ],
            ),
    );
  }
}
