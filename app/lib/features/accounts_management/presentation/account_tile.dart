import 'package:flutter/material.dart' hide Text;
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/categorization/domain/brand_logos.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/brand_logo.dart';
import 'package:hisaab/shared/widgets/card_badge.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';
import 'package:parser_core/parser_core.dart';

/// Readable type name.
String accountTypeLabel(AccountType t) => switch (t) {
      AccountType.nre => 'NRE',
      AccountType.nro => 'NRO',
      AccountType.fd => 'FD',
      AccountType.rd => 'RD',
      AccountType.ppf => 'PPF',
      AccountType.creditCard => 'Credit card',
      AccountType.debitCard => 'Debit card',
      AccountType.prepaidCard => 'Prepaid card',
      _ => '${t.name[0].toUpperCase()}${t.name.substring(1)}',
    };

AppIcon _badge(Account a) => switch (a.accountType) {
      AccountType.wallet || AccountType.prepaidCard => AppIcons.wallet,
      AccountType.creditCard => AppIcons.cards,
      _ => a.kind == AccountKind.card ? AppIcons.cards : AppIcons.accounts,
    };

String _source(Account a) =>
    a.manualBalanceMinor != null && a.latestBalanceMinor == null
        ? 'Manual'
        : a.latestBalanceMinor != null || a.availableLimitMinor != null
            ? 'Synced'
            : 'No balance yet';

/// One account row: label, type, balance (`~` when estimated, FR-13-07).
class AccountTile extends StatelessWidget {
  const AccountTile({
    required this.item,
    required this.masked,
    this.onTap,
    this.cardDueMinor,
    this.usedPercent,
    super.key,
  });

  /// Credit card due (paise); shown instead of the limit left.
  final int? cardDueMinor;

  /// Credit card limit used, 0..100.
  final int? usedPercent;

  final AccountWithActivity item;
  final bool masked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = item.account;
    final bal = item.currentBalanceMinor;
    final isCard = a.kind == AccountKind.card;
    final tap = cardTapColors(context, bankColor(a.bankName));
    return InkWell(
      key: Key('account_${a.id}'),
      splashColor: tap.splash,
      highlightColor: tap.highlight,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (isCard)
              CardBadge(
                key: Key('account_avatar_${a.id}'),
                bankName: a.bankName,
                network: a.cardNetwork?.name,
                colorArgb: a.colorArgb,
                size: 32,
              )
            else if (a.colorArgb == null && BrandLogos.bank(a.bankName) != null)
              BrandLogo(
                key: Key('account_avatar_${a.id}'),
                logoKey: BrandLogos.bank(a.bankName),
                label: a.bankName,
                size: 32,
              )
            else if (a.colorArgb == null)
              IconBadge(
                _badge(a),
                key: Key('account_avatar_${a.id}'),
                size: 36,
              )
            else
              CircleAvatar(
                key: Key('account_avatar_${a.id}'),
                radius: 16,
                backgroundColor: Color(a.colorArgb!),
                child: Text(
                  a.bankName.characters.first.toUpperCase(),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label, style: theme.textTheme.bodyLarge),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          a.accountType == null
                              ? (isCard ? 'Card' : 'Account')
                              : accountTypeLabel(a.accountType!),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          ' · ${_source(a)}'
                          '${usedPercent == null ? '' : ' · $usedPercent% used'}',
                          key: Key('account_source_${a.id}'),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  cardDueMinor != null
                      ? formatAmount(cardDueMinor!, masked: masked)
                      : bal == null
                          ? '-'
                          : '${item.balanceIsEstimated ? '~' : ''}'
                              '${formatAmount(bal, masked: masked)}',
                  key: Key('account_balance_${a.id}'),
                  style: theme.textTheme.bodyLarge,
                ),
                if (cardDueMinor != null)
                  Text(t('due'), style: theme.textTheme.bodySmall)
                else if (isCard && bal != null)
                  Text(t('limit left'), style: theme.textTheme.bodySmall),
                Container(
                  key: Key(
                    a.usage == AccountUsage.business
                        ? 'account_business_${a.id}'
                        : 'account_personal_${a.id}',
                  ),
                  margin: const EdgeInsets.only(top: 3),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: a.usage == AccountUsage.business
                        ? theme.colorScheme.tertiaryContainer
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    a.usage == AccountUsage.business ? 'Business' : 'Personal',
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
