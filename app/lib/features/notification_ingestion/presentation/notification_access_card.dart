import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/notification_ingestion/domain/entities/payment_app.dart';
import 'package:hisaab/features/notification_ingestion/domain/usecases/notification_engine.dart';
import 'package:hisaab/features/notification_ingestion/presentation/notification_providers.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

/// Data source "Payment-app notifications": status, switch, access settings
/// and watched apps (FR-04-16, US-04-02).
class NotificationAccessCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const NotificationAccessCard({super.key});

  @override
  ConsumerState<NotificationAccessCard> createState() => _State();
}

class _State extends ConsumerState<NotificationAccessCard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(notificationStatusProvider.notifier).refresh());
    }
  }

  static String _ago(int ms) {
    final d =
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  /// One line that tells a missing payment from a dead listener (FR-04-22).
  static String? _health(NotificationSourceStatus s) {
    if (s.state != NotificationState.on) return null;
    final h = s.health;
    final parts = <String>[
      if (!h.connected)
        'Waiting for Android to connect. If this stays, turn access off and on.'
      else if (h.lastReadAt > 0)
        'Last payment notification read ${_ago(h.lastReadAt)}.'
      else
        'Listening. No payment notification read yet.',
      if (h.queued > 0) '${h.queued} waiting to be added.',
    ];
    return parts.join(' ');
  }

  static String _label(NotificationState s) => switch (s) {
        NotificationState.on => 'On',
        NotificationState.needsAccess => 'Needs access',
        NotificationState.off => 'Off',
      };

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(notificationStatusProvider).value ??
        const NotificationSourceStatus();
    final n = ref.read(notificationStatusProvider.notifier);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('Payment-app notifications'),
                  style: text.titleMedium,
                ),
              ),
              Text(
                _label(s.state),
                key: const Key('notif-status'),
                style: text.labelMedium,
              ),
            ],
          ),
          SwitchListTile(
            key: const Key('notif-enabled'),
            contentPadding: EdgeInsets.zero,
            title: Text(t('Read payment-app notifications')),
            value: s.enabled,
            onChanged: (v) => unawaited(n.setEnabled(enabled: v)),
          ),
          if (s.enabled && !s.hasAccess) ...[
            FilledButton.tonal(
              key: const Key('notif-open-settings'),
              onPressed: () => unawaited(n.openAccessSettings()),
              child: Text(t('Open access settings')),
            ),
            if (s.showRestrictedHint) ...[
              const SizedBox(height: 8),
              Text(
                t('If access is greyed out: App info, menu, Allow restricted settings.'),
                key: const Key('notif-restricted-hint'),
                style: text.bodySmall,
              ),
            ],
          ],
          if (_health(s) case final line?) ...[
            const SizedBox(height: 4),
            Text(
              line,
              key: const Key('notif-health'),
              style: text.bodySmall,
            ),
          ],
          if (!s.enabled) ...[
            const SizedBox(height: 8),
            Text(
              t('Off: UPI payments without a bank SMS are not tracked.'),
              key: const Key('notif-off-warning'),
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          ListTile(
            key: const Key('notif-apps'),
            contentPadding: EdgeInsets.zero,
            title: Text(t('Watched apps')),
            subtitle: Text(
              t(
                '{length} payment and bank apps. Add any other app that notifies you.',
                args: {'length': PaymentApps.all.length},
              ),
              style: text.bodySmall,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/watched-apps'),
          ),
        ],
      ),
    );
  }
}
