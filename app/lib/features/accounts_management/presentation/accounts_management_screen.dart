import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/accounts_providers.dart';
import 'package:hisaab/app/di/cards_providers.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/app/di/scope_providers.dart';
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/accounts_management/domain/restore_missing.dart';
import 'package:hisaab/features/accounts_management/presentation/account_providers.dart';
import 'package:hisaab/features/accounts_management/presentation/account_suggestions.dart';
import 'package:hisaab/features/accounts_management/presentation/account_tile.dart';
import 'package:hisaab/features/accounts_management/presentation/add_account_sheet.dart';
import 'package:hisaab/features/credit_cards/domain/card_models.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/portfolio/domain/net_worth.dart' show Book;
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/empty_state.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';
import 'package:parser_core/parser_core.dart';

/// Accounts list (route `/accounts`): FR-13-04 (sections, Phase 1), FR-13-05
/// (add), FR-13-10 (hidden section).
class AccountsManagementScreen extends ConsumerWidget {
  const AccountsManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(removeWrongAccountsProvider);
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    final list = ref.watch(accountsWithActivityProvider);
    final hidden = ref.watch(hiddenAccountsProvider).value ?? const [];
    final ignored = ref.watch(ignoredAccountsProvider).value ?? const [];
    final book = ref.watch(bookProvider);
    final cardInfo = {
      for (final c
          in ref.watch(activeCardsProvider).value ?? const <CardLimit>[])
        c.id: c,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Accounts')),
        actions: [
          TextButton.icon(
            key: const Key('accounts_add'),
            onPressed: () => showAddAccountSheet(context),
            icon: const Icon(Icons.add),
            label: Text(t('Add')),
          ),
          PopupMenuButton<int>(
            key: const Key('accounts_menu'),
            onSelected: (_) async {
              final n = await restoreMissingAccounts(
                ref.read(accountAdminRepositoryProvider),
                ref.read(transactionRepositoryProvider),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Restored $n accounts')),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 0,
                child: Text(t('Restore missing accounts')),
              ),
            ],
          ),
        ],
      ),
      body: list.when(
        loading: () => Center(child: Text(t('Loading…'))),
        error: (e, _) => const Center(child: Text("Couldn't load accounts")),
        data: (items) {
          if (items.isEmpty && hidden.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_outlined,
              title: t('No accounts yet'),
              hint: t('Add one, or read your SMS.'),
            );
          }
          final shown = items.where((a) => _inBook(a.account, book)).toList();
          final cards =
              shown.where((a) => a.account.kind == AccountKind.card).toList();
          bool isCredit(Account a) =>
              a.accountType != AccountType.debitCard &&
              a.accountType != AccountType.prepaidCard;
          final credit = cards.where((a) => isCredit(a.account)).toList();
          final others = shown
              .where(
                (a) =>
                    a.account.kind == AccountKind.account ||
                    !isCredit(a.account),
              )
              .toList();
          bool isWallet(Account a) =>
              a.accountType == AccountType.wallet ||
              a.accountType == AccountType.prepaidCard;
          final banks = others.where((a) => !isWallet(a.account));
          final wallets = others.where((a) => isWallet(a.account));
          final total = shown
              .where((a) => a.account.isLiquid)
              .fold<int>(0, (s, a) => s + (a.currentBalanceMinor ?? 0));
          final dues = credit.fold<int>(
            0,
            (s, a) => s + (cardInfo[a.account.id]?.totalOwedMinor ?? 0),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _Header(
                total: total,
                dues: dues,
                accounts: others.length,
                cards: credit.length,
                book: book,
                masked: masked,
              ),
              AccountSuggestions(items),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t('No accounts in this book yet.')),
                ),
              _Section('Bank accounts', banks, masked: masked),
              _Section('Cash and wallets', wallets, masked: masked),
              _Section(
                'Credit cards',
                credit,
                masked: masked,
                cardInfo: cardInfo,
              ),
              if (hidden.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t('Hidden ({length})', args: {'length': hidden.length}),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final a in hidden)
                  ListTile(
                    key: Key('hidden_${a.id}'),
                    title: Text(a.label),
                    trailing: TextButton(
                      onPressed: () => ref
                          .read(accountRepositoryProvider)
                          .setHidden(a.id, hidden: false),
                      child: Text(t('Show again')),
                    ),
                  ),
              ],
              if (ignored.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t('Ignored ({length})', args: {'length': ignored.length}),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final i in ignored)
                  ListTile(
                    key: Key('ignored_${i.bankName}_${i.last4}'),
                    title: Text('${i.bankName} ••${i.last4}'),
                    subtitle: Text(t('Messages for it are dropped.')),
                    trailing: TextButton(
                      onPressed: () async {
                        await ref
                            .read(accountAdminRepositoryProvider)
                            .unignore(i.bankName, i.last4);
                        ref.invalidate(ignoredAccountsProvider);
                      },
                      child: Text(t('Stop ignoring')),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
    this.title,
    this.items, {
    required this.masked,
    this.cardInfo = const {},
  });

  final Map<int, CardLimit> cardInfo;

  final String title;
  final Iterable<AccountWithActivity> items;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(
            title,
            key: Key('accounts_section_$title'),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (final (i, a) in items.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                AccountTile(
                  item: a,
                  masked: masked,
                  cardDueMinor: a.account.kind == AccountKind.card
                      ? cardInfo[a.account.id]?.totalOwedMinor ?? 0
                      : null,
                  usedPercent: _used(cardInfo[a.account.id]),
                  onTap: () => a.account.kind == AccountKind.card &&
                          a.account.accountType != AccountType.debitCard &&
                          a.account.accountType != AccountType.prepaidCard
                      ? _openCard(context, a.account.id)
                      : context.push('/accounts/${a.account.id}'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

bool _inBook(Account a, Book b) => switch (b) {
      Book.all => true,
      Book.personal => a.usage == AccountUsage.personal,
      Book.business => a.usage == AccountUsage.business,
    };

int? _used(CardLimit? c) {
  final limit = c?.limitMinor;
  final left = c?.limitLeftMinor;
  if (limit == null || limit <= 0 || left == null) return null;
  return ((limit - left) * 100 / limit).round().clamp(0, 100);
}

/// Opens the card detail (`/cards/<id>`); falls back to the cards list when
/// that route is not registered.
void _openCard(BuildContext context, int id) {
  final router = GoRouter.of(context);
  final match = router.configuration.findMatch(Uri.parse('/cards/$id'));
  unawaited(router.push(match.isError ? '/cards' : '/cards/$id'));
}

class _Header extends StatelessWidget {
  const _Header({
    required this.total,
    required this.dues,
    required this.accounts,
    required this.cards,
    required this.book,
    required this.masked,
  });

  final int total;
  final int dues;
  final int accounts;
  final int cards;
  final Book book;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = switch (book) {
      Book.personal => 'Personal',
      Book.business => 'Business',
      Book.all => 'All books',
    };
    return AppCard(
      key: const Key('accounts_header'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Balance across accounts'),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      formatAmount(total, masked: masked),
                      key: const Key('accounts_total'),
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(t('Card dues'), style: theme.textTheme.bodySmall),
                  Text(
                    formatAmount(dues, masked: masked),
                    key: const Key('accounts_dues'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t(
              '{accounts} accounts · {cards} cards · {label}',
              args: {'accounts': accounts, 'cards': cards, 'label': label},
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
