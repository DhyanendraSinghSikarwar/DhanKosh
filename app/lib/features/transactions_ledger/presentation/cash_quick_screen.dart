import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';
import 'package:parser_core/parser_core.dart';

/// Cash spend in two taps: type the amount, tap what it was for (FR-08-35).
class CashQuickScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const CashQuickScreen({super.key});

  /// The choices offered.
  static const List<Category> categories = [
    Category.food,
    Category.groceries,
    Category.transport,
    Category.shopping,
    Category.health,
    Category.bills,
    Category.other,
  ];

  @override
  ConsumerState<CashQuickScreen> createState() => _CashState();
}

class _CashState extends ConsumerState<CashQuickScreen> {
  final _amount = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(Category category) async {
    final money = parseMoney(_amount.text);
    if (money == null || money.minor <= 0) {
      setState(() => _error = t('Enter an amount'));
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(transactionRepositoryProvider).addManual(
          amountMinor: money.minor,
          type: TransactionType.debit,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          merchant: 'Cash',
          category: category,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('Transaction added'))));
    context.canPop() ? context.pop() : context.go('/transactions');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t('Cash spend'))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              key: const Key('cash_amount'),
              controller: _amount,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: Theme.of(context).textTheme.headlineMedium,
              decoration: InputDecoration(
                labelText: t('Amount'),
                prefixText: '₹ ',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in CashQuickScreen.categories)
                  ActionChip(
                    key: Key('cash_${c.name}'),
                    label: Text(c.label),
                    onPressed: _saving ? null : () => _save(c),
                  ),
              ],
            ),
          ],
        ),
      );
}
