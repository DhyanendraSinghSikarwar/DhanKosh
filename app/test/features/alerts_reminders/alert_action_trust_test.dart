import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/alerts_providers.dart';
import 'package:hisaab/features/alerts_reminders/domain/alert_action_handler.dart';
import 'package:hisaab/features/alerts_reminders/presentation/alert_action_screen.dart';

class _Handler implements AlertActionHandler {
  final List<Map<String, String>> calls = [];

  @override
  Future<bool> handle(Map<String, String> query) async {
    calls.add(query);
    return true;
  }
}

Future<_Handler> _open(WidgetTester tester, {required bool trusted}) async {
  final handler = _Handler();
  final router = GoRouter(
    initialLocation: '/go',
    routes: [
      GoRoute(
        path: '/go',
        builder: (_, __) => AlertActionScreen(
          query: const {'a': 'notExpense', 'txId': '1'},
          trusted: trusted,
        ),
      ),
      GoRoute(path: '/home', builder: (_, __) => const Text('home')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [alertActionHandlerProvider.overrideWithValue(handler)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('home'), findsOneWidget);
  return handler;
}

void main() {
  testWidgets('a link runs no action (FR-21-36)', (tester) async {
    expect((await _open(tester, trusted: false)).calls, isEmpty);
  });

  testWidgets('a notification tap runs the action (FR-21-36)', (tester) async {
    expect((await _open(tester, trusted: true)).calls, hasLength(1));
  });
}
