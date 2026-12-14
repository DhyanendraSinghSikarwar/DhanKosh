import 'package:hisaab/core/db/app_database.dart';

/// Drops everything added in schema v4 and later so a test can fake a v3
/// file.
Future<void> dropV4(AppDatabase db) async {
  await dropV5(db);
  for (final t in [
    'budgets',
    'recurring',
    'forex_rates',
    'loan_link_rows',
    'loan_dismissal_rows',
    'alerted_keys',
    'card_due_reminder_state',
    'balance_notice_days',
  ]) {
    await db.customStatement('DROP TABLE $t');
  }
  await db.customStatement('DROP TRIGGER IF EXISTS transactions_inr_insert');
  await db.customStatement('DROP TRIGGER IF EXISTS transactions_inr_update');
}

/// Drops everything added in schema v5 so a test can fake a v4 file.
Future<void> dropV5(AppDatabase db) async {
  await dropV6(db);
  await db.customStatement('DROP INDEX IF EXISTS activity_entries_at');
  await db.customStatement('DROP TABLE activity_entries');
}

/// Drops everything added in schema v6 so a test can fake a v5 file.
Future<void> dropV6(AppDatabase db) async {
  await dropV7(db);
  for (final t in ['sips', 'mf_orders', 'goals', 'goal_contributions']) {
    await db.customStatement('DROP TABLE $t');
  }
}

/// Drops everything added in schema v7 so a test can fake a v6 file.
Future<void> dropV7(AppDatabase db) async {
  await dropV8(db);
  for (final t in ['unrecognised_messages', 'sender_prefs']) {
    await db.customStatement('DROP TABLE $t');
  }
}

/// Drops everything added in schema v8 so a test can fake a v7 file.
Future<void> dropV8(AppDatabase db) async {
  await dropV9(db);
  await db.customStatement('DROP TABLE ignored_accounts');
}

/// Drops everything added in schema v9 so a test can fake a v8 file.
Future<void> dropV9(AppDatabase db) async {
  await dropV10(db);
  await db.customStatement('ALTER TABLE transactions DROP COLUMN excluded');
}

/// Drops everything added in schema v10 so a test can fake a v9 file.
Future<void> dropV10(AppDatabase db) async {
  await dropV11(db);
  await db.customStatement('DROP TABLE merchant_aliases');
}

/// Drops everything added in schema v11 so a test can fake a v10 file.
Future<void> dropV11(AppDatabase db) async {
  await dropV12(db);
  await db
      .customStatement('ALTER TABLE accounts DROP COLUMN low_balance_minor');
}

/// Drops everything added in schema v12 so a test can fake a v11 file.
Future<void> dropV12(AppDatabase db) async {
  await dropV13(db);
  await db.customStatement('DROP TABLE transaction_tags');
  await db.customStatement('DROP TABLE tags');
}

/// Drops everything added in schema v13 so a test can fake a v12 file.
Future<void> dropV13(AppDatabase db) async {
  await dropV14(db);
  await db.customStatement('ALTER TABLE recurring DROP COLUMN auto_post');
}

/// Drops everything added in schema v14 so a test can fake a v13 file.
Future<void> dropV14(AppDatabase db) async {
  await dropV15(db);
  await db.customStatement('ALTER TABLE transactions DROP COLUMN receipt');
}

/// Drops everything added in schema v15 so a test can fake a v14 file.
Future<void> dropV15(AppDatabase db) async {
  await dropV16(db);
  for (final t in [
    'tx_parts',
    'person_entries',
    'people',
    'tx_group_members',
    'tx_groups',
  ]) {
    await db.customStatement('DROP TABLE $t');
  }
}

Future<void> dropV16(AppDatabase db) async {
  await dropV17(db);
  await db.customStatement('ALTER TABLE transactions DROP COLUMN transfer_dir');
}

Future<void> dropV17(AppDatabase db) async {
  await db.customStatement('DROP TABLE holding_contributions');
}
