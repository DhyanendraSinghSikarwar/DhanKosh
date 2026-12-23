import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/alerts_providers.dart';
import 'package:hisaab/features/alerts_reminders/presentation/change_category_screen.dart';

/// Route `extra` set only on the notification-tap path (FR-21-36). A link
/// from outside the app cannot set it.
const notificationTap = 'notification-tap';

/// Opened by a notification button (`/alert-action?a=...`): runs the action
/// once, then returns home (FR-21-03, FR-21-10).
class AlertActionScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [query].
  const AlertActionScreen({
    required this.query,
    this.trusted = false,
    super.key,
  });

  /// Route query parameters.
  final Map<String, String> query;

  /// True when a tapped notification opened the route; otherwise no action
  /// runs (FR-21-36).
  final bool trusted;

  @override
  ConsumerState<AlertActionScreen> createState() => _AlertActionScreenState();
}

class _AlertActionScreenState extends ConsumerState<AlertActionScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.query['a'] == 'unrecOpen') {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.go('/review/unrecognised'),
      );
    } else if (widget.query['a'] != 'more') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _run());
    }
  }

  Future<void> _run() async {
    if (widget.trusted) {
      try {
        await ref.read(alertActionHandlerProvider).handle(widget.query);
      } on Object {
        // A failed action just returns home.
      }
    }
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.query['a'] == 'more') {
      return ChangeCategoryScreen(
        txId: int.tryParse(widget.query['txId'] ?? '') ?? 0,
      );
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
