import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/settings_row.dart';

/// More-tab entry to the monthly review, composed in `app/router.dart`.
class MonthlyReviewTile extends StatelessWidget {
  /// Creates the tile.
  const MonthlyReviewTile({super.key});

  @override
  Widget build(BuildContext context) => SettingsRow(
        key: const Key('monthly-review-tile'),
        badge: AppIcons.loans,
        title: t('Monthly review'),
        subtitle: 'Totals, biggest payments and bank fees',
        onTap: () => context.push('/monthly-review'),
      );
}
