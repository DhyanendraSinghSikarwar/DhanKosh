import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/features/transactions_ledger/domain/neutral_payees.dart';

/// Payees kept out of spend and income (FR-08-32), live.
final neutralPayeesProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(neutralPayeesKey),
);
