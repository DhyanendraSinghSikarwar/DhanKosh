import 'package:flutter/material.dart' hide Text;
import 'package:hisaab/features/credit_cards/domain/card_models.dart';
import 'package:hisaab/features/credit_cards/presentation/card_due_format.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// All cards together: bills to pay, unbilled, total owed and limit left
/// (FR-14-37).
class CardTotals extends StatelessWidget {
  /// Creates the summary.
  const CardTotals({required this.cards, required this.masked, super.key});

  /// Cards shown.
  final List<CardLimit> cards;

  /// Hide amounts.
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var billed = 0;
    var unbilled = 0;
    var total = 0;
    int? left;
    for (final c in cards) {
      billed += c.owedMinor;
      unbilled += c.unbilledMinor ?? 0;
      total += c.totalOwedMinor;
      final l = c.limitLeftMinor;
      if (l != null) left = (left ?? 0) + l;
    }
    Widget line(String label, int minor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(child: Text(t(label))),
              Text(
                cardMoney(minor, masked: masked),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
        );
    return AppCard(
      key: const Key('card_totals'),
      child: Column(
        children: [
          line('Bills to pay', billed),
          line('Unbilled', unbilled),
          line('Total owed', total),
          if (left != null) line('Limit left', left),
        ],
      ),
    );
  }
}
