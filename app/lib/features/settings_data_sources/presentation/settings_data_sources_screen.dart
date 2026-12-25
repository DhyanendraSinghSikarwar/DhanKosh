import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/portfolio_providers.dart';
import 'package:hisaab/app/di/scope_providers.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/portfolio/domain/net_worth.dart' show Book;
import 'package:hisaab/features/settings_data_sources/presentation/bank_sms_card.dart'
    show hideAmountsKey, setHideAmounts;
import 'package:hisaab/features/settings_data_sources/presentation/capture_rows.dart';
import 'package:hisaab/features/settings_data_sources/presentation/settings_providers.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/app_dropdown.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/profile_avatar.dart';
import 'package:hisaab/shared/widgets/settings_row.dart';
import 'package:hisaab/shared/widgets/settings_section.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// More tab: data sources, privacy and developer tools (F-26).
class SettingsDataSourcesScreen extends ConsumerWidget {
  /// Creates the screen.
  const SettingsDataSourcesScreen({
    this.simple = false,
    this.notificationCard,
    this.statementsTile,
    this.billsTile,
    this.goalsTile,
    this.loansTile,
    this.alertsTile,
    this.forexTile,
    this.backupTile,
    this.taxTile,
    this.rulesTile,
    this.groupsTile,
    this.peopleTile,
    this.trackerTile,
    this.reviewTile,
    this.securityTile,
    this.activityTile,
    this.neutralPayeesTile,
    this.unrecognisedTile,
    this.customiseTile,
    this.languageTile,
    this.newsTile,
    this.supportTile,
    this.updatesTile,
    this.diagnosticLogTile,
    super.key,
  });

  /// Payment-app notifications card (F-04), composed in `app/router.dart`.
  final Widget? notificationCard;

  /// Statements entry (F-05), composed in `app/router.dart`.
  final Widget? statementsTile;

  /// Bills & insurance entry (F-12), composed in `app/router.dart`.
  final Widget? billsTile;

  /// Goals & salary plan entry (F-36), composed in `app/router.dart`.
  final Widget? goalsTile;

  /// Loans entry (F-15), composed in `app/router.dart`.
  final Widget? loansTile;

  /// Alerts entry (F-21), composed in `app/router.dart`.
  final Widget? alertsTile;

  /// Forex rates entry (F-23), composed in `app/router.dart`.
  final Widget? forexTile;

  /// Backup & Export entry (F-24), composed in `app/router.dart`.
  final Widget? backupTile;

  /// Tax Centre entry (F-19), composed in `app/router.dart`.
  final Widget? taxTile;

  /// Rules entry (F-09), composed in `app/router.dart`.
  final Widget? rulesTile;

  /// Groups of transactions (F-39).
  final Widget? groupsTile;

  /// People and splits (F-40).
  final Widget? peopleTile;

  /// IPO and insurance (F-42).
  final Widget? trackerTile;

  /// Monthly review (FR-18-31).
  final Widget? reviewTile;

  /// Security & privacy entry (F-25), embedded by the app.
  final Widget? securityTile;

  /// Activity log entry (F-22), embedded by the app.
  final Widget? activityTile;

  /// Payees not counted as spend or income (FR-08-32).
  final Widget? neutralPayeesTile;

  /// Unrecognised messages entry (F-38), composed in `app/router.dart`.
  final Widget? unrecognisedTile;

  /// Customise entry (F-28), composed in `app/router.dart`.
  final Widget? customiseTile;

  /// Language entry (F-29), composed in `app/router.dart`.
  final Widget? languageTile;

  /// Market news entry (F-31), composed in `app/router.dart`.
  final Widget? newsTile;

  /// Support entry (F-31), only composed when configured.
  final Widget? supportTile;

  /// About and updates entry (F-31), composed in `app/router.dart`.
  final Widget? updatesTile;

  /// Diagnostic log entry (F-35), composed in `app/router.dart`.
  final Widget? diagnosticLogTile;

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Clear all data?')),
        content: Text(t('Deletes every transaction and account.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('Cancel')),
          ),
          FilledButton(
            key: const Key('clear-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('Clear')),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await ref.read(developerActionsProvider.notifier).clearAll();
    }
  }

  static String _bookLabel(Book b) => switch (b) {
        Book.personal => 'Personal',
        Book.business => 'Business',
        Book.all => 'All books',
      };

  /// Hides the rows most people never need (FR-28-34).
  final bool simple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final hide = ref.watch(hideAmountsProvider).value ?? true;
    final dev = ref.watch(developerToolsProvider).value ?? true;
    final status = ref.watch(developerActionsProvider);
    final book = ref.watch(bookProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t('More'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _ProfileCard(onTap: () => context.push('/profile')),
          const SmsAccessBanner(),
          SettingsSection(
            title: t('Book and accounts'),
            children: [
              SettingsRow(
                key: const Key('book-row'),
                badge: AppIcons.book,
                title: t('Book'),
                subtitle: t('Applies to every tab'),
                trailing: AppDropdown<Book>(
                  key: const Key('book-dropdown'),
                  value: book,
                  options: Book.values,
                  labelOf: _bookLabel,
                  dense: true,
                  onChanged: (b) => ref.read(bookProvider.notifier).set(b),
                ),
              ),
              SettingsRow(
                key: const Key('accounts-row'),
                badge: AppIcons.accounts,
                title: t('Accounts'),
                subtitle: t('Banks, wallets and cards'),
                onTap: () => context.push('/accounts'),
              ),
            ],
          ),
          SettingsSection(
            title: t('Capture'),
            children: [
              const BankSmsRow(),
              const PasteSmsRow(),
              const HistoryDaysRow(),
              if (!simple)
                SettingsRow(
                  key: const Key('senders-tile'),
                  badge: AppIcons.senders,
                  title: t('Bank senders'),
                  subtitle: t('SMS ids and mail domains'),
                  onTap: () => context.push('/settings/senders'),
                ),
              SettingsRow(
                key: const Key('email-tile'),
                badge: AppIcons.email,
                title: t('Email'),
                subtitle: t('Mailboxes and app passwords'),
                onTap: () => context.push('/settings/email'),
              ),
              if (notificationCard != null)
                NotificationAccessRow(card: notificationCard!),
              if (statementsTile != null) statementsTile!,
            ],
          ),
          SettingsSection(
            title: t('Money tools'),
            children: [
              if (billsTile != null) billsTile!,
              if (goalsTile != null) goalsTile!,
              if (loansTile != null) loansTile!,
              if (!simple && taxTile != null) taxTile!,
              if (!simple && rulesTile != null) rulesTile!,
              if (!simple && groupsTile != null) groupsTile!,
              if (!simple && peopleTile != null) peopleTile!,
              if (reviewTile != null) reviewTile!,
              if (!simple && trackerTile != null) trackerTile!,
              if (!simple && forexTile != null) forexTile!,
              if (!simple && newsTile != null) newsTile!,
            ],
          ),
          SettingsSection(
            title: t('Alerts and activity'),
            children: [
              if (alertsTile != null) alertsTile!,
              if (!simple && neutralPayeesTile != null) neutralPayeesTile!,
              if (activityTile != null) activityTile!,
              if (unrecognisedTile != null) unrecognisedTile!,
              if (!simple && diagnosticLogTile != null) diagnosticLogTile!,
            ],
          ),
          SettingsSection(
            title: t('Appearance'),
            children: [
              if (customiseTile != null) customiseTile!,
              if (languageTile != null) languageTile!,
            ],
          ),
          SettingsSection(
            title: t('Privacy and security'),
            children: [
              if (securityTile != null) securityTile!,
              SettingsRow(
                badge: AppIcons.hideAmounts,
                title: t('Hide amounts'),
                subtitle: t('Mask every number in the app'),
                onTap: () => setHideAmounts(ref, value: !hide),
                trailing: Switch(
                  key: hideAmountsKey,
                  value: hide,
                  onChanged: (v) => setHideAmounts(ref, value: v),
                ),
              ),
            ],
          ),
          SettingsSection(
            title: t('Data'),
            children: [
              if (backupTile != null) backupTile!,
              if (dev) ...[
                SettingsRow(
                  key: const Key('add-sample'),
                  badge: AppIcons.sample,
                  title: t('Add sample data'),
                  subtitle: t('Dummy rows to try the app'),
                  onTap: () => ref
                      .read(developerActionsProvider.notifier)
                      .addSampleData(),
                ),
                SettingsRow(
                  key: const Key('clear-all'),
                  badge: AppIcons.erase,
                  title: t('Clear all data'),
                  subtitle: t('Deletes every transaction and account'),
                  destructive: true,
                  onTap: () => _confirmClear(context, ref),
                ),
              ],
            ],
          ),
          if (dev && status != null) ...[
            const SizedBox(height: 8),
            Text(status, key: const Key('dev-status'), style: text.bodySmall),
          ],
          SettingsSection(
            title: t('About'),
            children: [
              if (supportTile != null) supportTile!,
              if (updatesTile != null) updatesTile!,
            ],
          ),
        ],
      ),
    );
  }
}

/// Profile card at the top of More: avatar, name and a one-line hint.
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = ref.watch(profileDataProvider).value;
    final name = p?.name?.trim();
    return AppCard(
      key: const Key('profile-tile'),
      onTap: onTap,
      child: Row(
        children: [
          ProfileAvatar(name: name, photoPath: p?.photoPath, radius: 23),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null || name.isEmpty ? 'Profile' : name,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  t('Profile, photo, alternate names'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
