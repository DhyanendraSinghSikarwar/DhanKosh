import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/shared/widgets/app_icons.dart';
import 'package:hisaab/shared/widgets/settings_row.dart';

/// More-tab entry to IPO and insurance (F-42), composed in `app/router.dart`.
class TrackerTile extends StatelessWidget {
  /// Creates the tile.
  const TrackerTile({super.key});

  @override
  Widget build(BuildContext context) => SettingsRow(
        key: const Key('tracker-tile'),
        badge: AppIcons.loans,
        title: t('IPO and insurance'),
        subtitle: 'Applications, policies and renewals',
        onTap: () => context.push('/tracker'),
      );
}
