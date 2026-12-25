import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kProfileMode, kReleaseMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/pipeline_providers.dart';
import 'package:hisaab/app/di/unrecognised_providers.dart';
import 'package:hisaab/app/di/updates_providers.dart';
import 'package:hisaab/app/router.dart';
import 'package:hisaab/core/platform_channels/background_channel.dart';
import 'package:hisaab/core/platform_channels/background_tasks.dart';
import 'package:hisaab/core/platform_channels/notifications_channel.dart';
import 'package:hisaab/features/news_support_updates/presentation/update_prompt_sheet.dart';
import 'package:hisaab/features/news_support_updates/presentation/whats_new_sheet.dart';
import 'package:hisaab/features/sms_ingestion/domain/nightly_schedule.dart';
import 'package:hisaab/shared/log/app_logger.dart';
import 'package:hisaab/shared/log/log_models.dart';
import 'package:home_widget/home_widget.dart';

/// On start and every resume: refreshes the home-screen widget (FR-30-08,
/// FR-30-09) and runs the daily update check (FR-31-18). Never throws.
class StartupTasks extends ConsumerStatefulWidget {
  /// Wraps [child].
  const StartupTasks({required this.child, super.key});

  /// The app.
  final Widget child;

  @override
  ConsumerState<StartupTasks> createState() => _StartupTasksState();
}

class _StartupTasksState extends ConsumerState<StartupTasks>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_logStart('app.start'));
      _run();
      unawaited(_startUpdateChores());
      unawaited(_rereadUnrecognised());
    });
  }

  /// FR-35-23: version, build mode and OS only.
  Future<void> _logStart(String code) async {
    var sdk = 0;
    if (Platform.isAndroid) {
      try {
        sdk = await const NotificationsChannel().sdkInt();
      } on Object {
        sdk = 0;
      }
    }
    AppLog.instance.info(
      LogCategory.app,
      code,
      fields: {
        'version': appVersion,
        'mode': kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug'),
        'os': Platform.operatingSystem,
        'sdk': sdk,
      },
    );
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_logStart('app.resume'));
      _run();
    }
  }

  void _run() {
    if (!mounted) return;
    try {
      _startWidget();
      if (Platform.isAndroid) {
        // FR-03-17: the nightly mail sync does not depend on SMS access.
        unawaited(ref.read(smsEngineProvider).ensureNightly());
      }
      unawaited(_offerUpdate());
      unawaited(_scheduleBillReminders());
    } on Object {
      // Background chores never break the app.
    }
  }

  /// The version already offered since the app was started.
  String? _offered;

  /// FR-31-37: a newer version is offered as soon as the app is opened.
  Future<void> _offerUpdate() async {
    try {
      // Nothing is offered over onboarding.
      if (await ref.read(onboardingGateProvider.future) || !mounted) return;
      final updates = ref.read(updateControllerProvider.notifier);
      final release = await updates.checkOnOpen();
      if (release == null || release.version == _offered || !mounted) return;
      final router = ref.read(routerProvider);
      final ctx = router.routerDelegate.navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      _offered = release.version;
      if (!await UpdatePromptSheet.show(ctx, release.version) || !mounted) {
        return;
      }
      unawaited(router.push<void>('/settings/updates'));
      unawaited(updates.install(release));
    } on Object {
      // The check never breaks the app.
    }
  }

  /// Keeps the daily 09:00 job that runs the alert check, for bill reminders
  /// (FR-21-30). A job already queued is kept, so this is cheap and safe.
  Future<void> _scheduleBillReminders() async {
    if (!Platform.isAndroid) return;
    try {
      await const BackgroundChannel().schedulePeriodic(
        uniqueName: BackgroundTasks.billRemindersUnique,
        task: BackgroundTasks.alertsCheck,
        intervalMinutes: Duration.minutesPerDay,
        initialDelayMinutes:
            nextNightlyDelay(DateTime.now(), hour: 9, minute: 0).inMinutes,
        requiresBatteryNotLow: false,
      );
    } on Object {
      // Reminders then wait for the next time the app is opened.
    }
  }

  /// Once per start, Android only (FR-38-16).
  Future<void> _rereadUnrecognised() async {
    if (!Platform.isAndroid || !mounted) return;
    try {
      await ref.read(rereadUnrecognisedProvider)();
    } on Object {
      // The list is read again at the next start.
    }
  }

  /// Once per start, Android only: removes stale downloads (FR-31-22) and
  /// shows What's new after an update (FR-31-36). Never blocks or throws.
  Future<void> _startUpdateChores() async {
    if (!Platform.isAndroid || !mounted) return;
    try {
      await ref.read(updateInstallerProvider).cleanStale();
      // What's new waits for onboarding: there is nothing to show before.
      final gate = await ref.read(onboardingGateProvider.future);
      if (gate || !mounted) return;
      final w = await ref.read(whatsNewServiceProvider).prepare();
      final ctx =
          ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;
      if (w == null || ctx == null || !ctx.mounted) return;
      await WhatsNewSheet.show(ctx, version: w.version, points: w.points);
    } on Object {
      // Update chores never break the app.
    }
  }

  /// Re-subscribes so day and month boundaries roll over (FR-30-04). Waits
  /// for onboarding to finish: there is nothing to show before that.
  void _startWidget() {
    // The widget exists on Android only (also keeps host tests timer-free).
    if (!Platform.isAndroid) return;
    final gate = ref.read(onboardingGateProvider);
    if (gate.hasValue && !gate.requireValue) {
      ref.read(widgetSyncProvider).start();
      ref.read(extraWidgetSyncProvider).start();
      _listenWidgetTaps();
    }
  }

  StreamSubscription<Uri?>? _taps;

  /// A tap on a widget opens its screen (FR-30-16): only the screens the
  /// widgets name, with Home underneath.
  void _listenWidgetTaps() {
    if (_taps != null) return;
    const allowed = {'/accounts', '/budgets', '/bills', '/transactions/add'};
    void open(Uri? uri) {
      if (uri == null || !mounted) return;
      final path = uri.path;
      if (!allowed.contains(path)) return;
      openWithBack(ref.read(routerProvider), path);
    }

    try {
      unawaited(HomeWidget.initiallyLaunchedFromHomeWidget().then(open));
      _taps = HomeWidget.widgetClicked.listen(open, onError: (Object _) {});
    } on Object {
      // No native side (tests, desktop).
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(onboardingGateProvider, (_, next) {
      if (next.hasValue && !next.requireValue) _startWidget();
    });
    return widget.child;
  }
}
