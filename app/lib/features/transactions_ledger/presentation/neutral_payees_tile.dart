import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/settings_row.dart';

/// More-tab entry to the payees that are not counted (FR-08-32).
class NeutralPayeesTile extends StatelessWidget {
  /// Creates the tile.
  const NeutralPayeesTile({super.key});

  @override
  Widget build(BuildContext context) => SettingsRow(
        key: const Key('neutral-payees-tile'),
        badge: AppIcons.loans,
        title: t('Payees not counted'),
        subtitle: t('Family and your own other accounts'),
        onTap: () => context.push('/payees-not-counted'),
      );
}
