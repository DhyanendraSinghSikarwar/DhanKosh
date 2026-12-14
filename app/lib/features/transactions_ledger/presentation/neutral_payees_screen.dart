import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/neutral_payees_providers.dart';
import 'package:hisaab/app/di/pipeline_providers.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/transactions_ledger/domain/neutral_payees.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/empty_state.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Payees that are neither spend nor income (FR-08-32): family, your own
/// account at another bank, anyone you send money to and get it back from.
/// Their payments move the balance and are listed as transfers.
class NeutralPayeesScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const NeutralPayeesScreen({super.key});

  @override
  ConsumerState<NeutralPayeesScreen> createState() => _State();
}

class _State extends ConsumerState<NeutralPayeesScreen> {
  String? _me;

  @override
  void initState() {
    super.initState();
    unawaited(_addMe());
  }

  /// The user's own name is always on the list: money sent to oneself at
  /// another bank is not spend (FR-08-32).
  Future<void> _addMe() async {
    try {
      final name = (await ref.read(profileRepositoryProvider).read()).name;
      if (name == null || NeutralPayees.keyOf(name).isEmpty) return;
      final key = NeutralPayees.keyOf(name);
      if (mounted) setState(() => _me = key);
      final have =
          await ref.read(settingsRepositoryProvider).read(neutralPayeesKey);
      if (!have.contains(key)) {
        await ref.read(transactionRepositoryProvider).markPayeeNeutral(name);
      }
    } on Object {
      // No profile yet: nothing to add.
    }
  }

  Future<void> _add() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('Add payee')),
        content: TextField(
          key: const Key('neutral-name'),
          controller: c,
          autofocus: true,
          decoration: InputDecoration(
            labelText: t('Name or UPI id'),
            helperText: t('Payments to and from them are not counted'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(t('Cancel')),
          ),
          FilledButton(
            key: const Key('neutral-add-ok'),
            onPressed: () => Navigator.pop(d, c.text),
            child: Text(t('Add')),
          ),
        ],
      ),
    );
    c.dispose();
    if (name == null || NeutralPayees.keyOf(name).isEmpty) return;
    final n =
        await ref.read(transactionRepositoryProvider).markPayeeNeutral(name);
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$n earlier payments updated')));
    }
  }

  Future<void> _remove(String key) =>
      ref.read(transactionRepositoryProvider).unmarkPayeeNeutral(key);

  @override
  Widget build(BuildContext context) {
    final entries = (ref.watch(neutralPayeesProvider).value ?? const <String>{})
        .toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(title: Text(t('Payees not counted'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('neutral-add'),
        icon: const Icon(Icons.person_add_alt),
        label: Text(t('Add payee')),
        onPressed: _add,
      ),
      body: entries.isEmpty
          ? EmptyState(
              icon: Icons.swap_horiz,
              title: t('No payees yet'),
              hint: t('Add family or your own other account'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                AppCard(
                  child: Column(
                    children: [
                      for (final e in entries)
                        ListTile(
                          key: Key('neutral-$e'),
                          leading: Icon(
                            e == _me ? Icons.person : Icons.swap_horiz,
                          ),
                          title: Text(e),
                          subtitle: e == _me ? Text(t('You')) : null,
                          trailing: IconButton(
                            tooltip: t('Remove'),
                            icon: const Icon(Icons.close),
                            onPressed: () => _remove(e),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
