// Riverpod's autoDispose provider types are not worth spelling out.
// ignore_for_file: specify_nonobvious_property_types
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/core/money/money_formatter.dart';
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/transactions_ledger/domain/add_draft.dart';
import 'package:hisaab/features/transactions_ledger/domain/ingest.dart';
import 'package:hisaab/features/transactions_ledger/domain/screenshot_fill.dart';
import 'package:hisaab/features/transactions_ledger/presentation/ocr_fill_card.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/section_label.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';
import 'package:parser_core/parser_core.dart';

final _accountsProvider = StreamProvider.autoDispose<List<Account>>(
  (ref) => ref.watch(accountRepositoryProvider).watchVisible(),
);

/// Manual entry: Spent / Received, amount, payee, account, category, date,
/// reference, note (FR-08-11; Transfer deferred; screenshot fill FR-08-12).
class AddTransactionScreen extends ConsumerStatefulWidget {
  /// Creates the screen, optionally pre-filled from [draft].
  const AddTransactionScreen({this.draft, super.key});

  /// What to pre-fill, or null for a blank form.
  final AddDraft? draft;

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddState();
}

class _AddState extends ConsumerState<AddTransactionScreen> {
  final _amount = TextEditingController();
  final _payee = TextEditingController();
  final _ref = TextEditingController();
  final _note = TextEditingController();
  TransactionType _type = TransactionType.debit;
  Category _category = Category.other;
  int? _accountId;
  int? _toAccountId;
  DateTime _when = DateTime.now();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    if (d == null) return;
    final minor = d.amountMinor;
    if (minor != null) {
      final paise = (minor % 100).toString().padLeft(2, '0');
      _amount.text =
          minor % 100 == 0 ? '${minor ~/ 100}' : '${minor ~/ 100}.$paise';
    }
    if (d.type != null) _type = d.type!;
    if (d.merchant != null) _payee.text = d.merchant!;
    if (d.reference != null) _ref.text = d.reference!;
    if (d.note != null) _note.text = d.note!;
    if (d.category != null) _category = d.category!;
    _accountId = d.accountId;
    if (d.when != null) _when = d.when!;
  }

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    _ref.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Puts a screenshot draft in the fields for review (FR-08-12).
  void _applyFill(ScreenshotFill fill) {
    final d = fill.draft;
    if (d == null) return;
    setState(() {
      final minor = d.amountMinor;
      if (minor != null) {
        final paise = (minor % 100).toString().padLeft(2, '0');
        _amount.text =
            minor % 100 == 0 ? '${minor ~/ 100}' : '${minor ~/ 100}.$paise';
      }
      _type = d.type == TransactionType.credit
          ? TransactionType.credit
          : TransactionType.debit;
      if (d.merchant != null) _payee.text = d.merchant!;
      if (d.reference != null) _ref.text = d.reference!;
      _category = d.category;
      _accountId = fill.accountId;
      _when = DateTime.fromMillisecondsSinceEpoch(d.time);
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(() => _when = DateTime(d.year, d.month, d.day, 12));
    }
  }

  Future<void> _save() async {
    final money = parseMoney(_amount.text);
    if (money == null || money.minor <= 0) {
      setState(() => _error = 'Enter an amount');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    String clean(TextEditingController c) => c.text.trim();
    // FR-08-25: own transfer writes both legs through the ledger repository.
    if (_type == TransactionType.transfer) {
      if (_accountId == null && _toAccountId == null ||
          _accountId == _toAccountId) {
        setState(() {
          _error = 'Pick two different accounts';
          _saving = false;
        });
        return;
      }
      await ref.read(transactionRepositoryProvider).addOwnTransfer(
            fromAccountId: _accountId,
            toAccountId: _toAccountId,
            amountMinor: money.minor,
            timestamp: _when.millisecondsSinceEpoch,
            note: clean(_note).isEmpty ? null : clean(_note),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('Transfer added'))));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/transactions');
      }
      return;
    }
    final onConfirm = widget.draft?.onConfirm;
    final result = onConfirm != null
        ? await onConfirm(
            AddFormValues(
              amountMinor: money.minor,
              type: _type,
              timestamp: _when.millisecondsSinceEpoch,
              accountId: _accountId,
              merchant: clean(_payee).isEmpty ? null : clean(_payee),
              category: _category,
              reference: clean(_ref).isEmpty ? null : clean(_ref),
              note: clean(_note).isEmpty ? null : clean(_note),
            ),
          )
        : await ref.read(transactionRepositoryProvider).addManual(
              amountMinor: money.minor,
              type: _type,
              timestamp: _when.millisecondsSinceEpoch,
              accountId: _accountId,
              merchant: clean(_payee).isEmpty ? null : clean(_payee),
              category: _category,
              reference: clean(_ref).isEmpty ? null : clean(_ref),
              note: clean(_note).isEmpty ? null : clean(_note),
            );
    if (!mounted) return;
    final msg = switch (result.outcome) {
      IngestOutcome.merged => 'Merged with an existing transaction',
      IngestOutcome.flagged => 'Saved, needs review',
      _ => 'Transaction added',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/transactions');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(_accountsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(widget.draft?.heading ?? 'Add transaction')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (widget.draft?.sourceText case final text?)
            AppCard(
              key: const Key('add_source_text'),
              child: Text(
                text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          OcrFillCard(accounts: accounts, onFill: _applyFill),
          const SectionLabel(
            'Amount',
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
          ),
          AppCard(
            child: Column(
              children: [
                SegmentedButton<TransactionType>(
                  key: const Key('add_type'),
                  segments: [
                    ButtonSegment(
                      value: TransactionType.debit,
                      label: Text(t('Spent')),
                    ),
                    ButtonSegment(
                      value: TransactionType.credit,
                      label: Text(t('Received')),
                    ),
                    ButtonSegment(
                      value: TransactionType.transfer,
                      label: Text(t('Transfer')),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('add_amount'),
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: t('Amount'),
                    prefixText: '₹ ',
                    errorText: _error,
                  ),
                ),
              ],
            ),
          ),
          const SectionLabel(
            'Details',
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
          ),
          AppCard(
            child: Column(
              children: [
                if (_type != TransactionType.transfer) ...[
                  TextField(
                    key: const Key('add_payee'),
                    controller: _payee,
                    decoration: InputDecoration(labelText: t('Payee')),
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<int?>(
                  key: const Key('add_account'),
                  initialValue: _accountId,
                  decoration: InputDecoration(
                    labelText:
                        _type == TransactionType.transfer ? 'From' : 'Account',
                  ),
                  items: [
                    DropdownMenuItem<int?>(child: Text(t('None'))),
                    for (final a in accounts)
                      DropdownMenuItem<int?>(value: a.id, child: Text(a.label)),
                  ],
                  onChanged: (v) => setState(() => _accountId = v),
                ),
                if (_type == TransactionType.transfer) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    key: const Key('add_to_account'),
                    initialValue: _toAccountId,
                    decoration: InputDecoration(labelText: t('To')),
                    items: [
                      DropdownMenuItem<int?>(child: Text(t('None'))),
                      for (final a in accounts)
                        DropdownMenuItem<int?>(
                          value: a.id,
                          child: Text(a.label),
                        ),
                    ],
                    onChanged: (v) => setState(() => _toAccountId = v),
                  ),
                ],
                if (_type != TransactionType.transfer) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Category>(
                    key: const Key('add_category'),
                    initialValue: _category,
                    decoration: InputDecoration(labelText: t('Category')),
                    items: [
                      for (final c in Category.values)
                        DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (v) =>
                        setState(() => _category = v ?? Category.other),
                  ),
                ],
                const SizedBox(height: 12),
                ListTile(
                  key: const Key('add_date'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Date')),
                  trailing: Text('${_when.day}/${_when.month}/${_when.year}'),
                  onTap: _pickDate,
                ),
                TextField(
                  key: const Key('add_reference'),
                  controller: _ref,
                  decoration: InputDecoration(labelText: t('Reference')),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('add_note'),
                  controller: _note,
                  decoration: InputDecoration(labelText: t('Note')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('add_save'),
            style: FilledButton.styleFrom(
              backgroundColor: AppIcons.mint,
              foregroundColor: const Color(0xFF06220F),
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _saving ? null : _save,
            child: Text(t('Save')),
          ),
        ],
      ),
    );
  }
}
