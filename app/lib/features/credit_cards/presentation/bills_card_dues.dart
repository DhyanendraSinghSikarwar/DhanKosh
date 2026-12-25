import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/home_cards_providers.dart';
import 'package:hisaab/app/di/phase3_providers.dart';
import 'package:hisaab/features/credit_cards/domain/card_day.dart';
import 'package:hisaab/features/credit_cards/presentation/card_due_format.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/mock_kit.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Card dues of the month (or one day) shown on the Bills calendar page,
/// with Mark paid (FR-14-28). [month] is the first day of the month (UTC);
/// [day] narrows to one date.
class BillsCardDues extends ConsumerWidget {
  /// Creates the section.
  const BillsCardDues({required this.month, this.day, super.key});

  /// First day of the shown month (UTC).
  final DateTime month;

  /// Selected day, if any.
  final DateTime? day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    final rows = <({DateTime date, int id, String name, int owed, bool paid})>[
      for (final v in ref.watch(homeCardsProvider))
        if (v.card.dueDay != null && (v.dueMinor > 0 || v.card.paid))
          (
            date: DateTime.utc(1970).add(Duration(days: v.card.dueDay!)),
            id: v.card.id,
            name: v.card.name,
            owed: v.card.paid ? v.card.billedMinor ?? 0 : v.dueMinor,
            paid: v.card.paid,
          ),
    ].where((r) {
      if (r.date.year != month.year || r.date.month != month.month) {
        return false;
      }
      return day == null || r.date.day == day!.day;
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final today = CardDay.ofMs(DateTime.now().millisecondsSinceEpoch);
    // FR-14-38: the next statement of each card with the spend so far.
    final statements = [
      for (final v in ref.watch(homeCardsProvider))
        if (v.card.position.statementDay != null)
          (
            day: CardDay.nextWithDom(
              CardDay.dayOfMonth(v.card.position.statementDay!),
              today,
            ),
            id: v.card.id,
            name: v.card.name,
            unbilled: v.card.unbilledMinor ?? 0,
          ),
    ].where((r) {
      final date = DateTime.utc(1970).add(Duration(days: r.day));
      if (date.year != month.year || date.month != month.month) return false;
      return day == null || date.day == day!.day;
    }).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    if (rows.isEmpty && statements.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: const Key('bills_card_dues'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (final (i, r) in statements.indexed)
            IconAmountRow(
              key: Key('bills_card_statement_${r.id}'),
              icon: AppIcons.cards,
              divider: i < statements.length - 1 || rows.isNotEmpty,
              title: t('{name} statement', args: {'name': r.name}),
              subtitle: '${t('Unbilled so far')} · ${cardDate(r.day)}',
              amount: cardWhole(r.unbilled, masked: masked),
            ),
          for (final (i, r) in rows.indexed)
            IconAmountRow(
              key: Key('bills_card_due_${r.id}'),
              icon: AppIcons.cards,
              divider: i < rows.length - 1,
              title: t('{name} card bill', args: {'name': r.name}),
              subtitle: '${r.paid ? 'Paid' : 'Due'} · '
                  '${cardDate(r.date.difference(DateTime.utc(1970)).inDays)}',
              amount: cardWhole(r.owed, masked: masked),
              trailing: r.paid
                  ? const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.check_circle_outline, size: 18),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ActionChip(
                        key: Key('bills_card_paid_${r.id}'),
                        label: Text(t('Mark paid')),
                        labelStyle: const TextStyle(fontSize: 11),
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            ref.read(cardDueActionsProvider).markPaid(
                                  ref
                                      .read(homeCardsProvider)
                                      .firstWhere((v) => v.card.id == r.id)
                                      .card,
                                ),
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}
