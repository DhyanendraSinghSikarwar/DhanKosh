import 'dart:async';

import 'package:hisaab/features/activity_log/domain/activity_logger.dart';
import 'package:hisaab/features/activity_log/domain/entities/activity_entry.dart';
import 'package:hisaab/features/notification_ingestion/domain/entities/app_notification.dart';
import 'package:hisaab/features/notification_ingestion/domain/entities/payment_app.dart';
import 'package:hisaab/features/notification_ingestion/domain/notification_ports.dart';
import 'package:hisaab/features/notification_ingestion/domain/usecases/handle_app_notification.dart';
import 'package:hisaab/features/sms_ingestion/domain/entities/sms_scan.dart';
import 'package:hisaab/shared/log/app_logger.dart';
import 'package:hisaab/shared/log/log_models.dart';

/// On, Needs access or Off (FR-04-16).
enum NotificationState {
  /// Switch on and access granted.
  on,

  /// Switch on, access missing.
  needsAccess,

  /// Switch off.
  off,
}

/// Switch and access, as the card shows them.
class NotificationSourceStatus {
  /// Creates a status.
  const NotificationSourceStatus({
    this.enabled = false,
    this.hasAccess = false,
    this.sdkInt = 0,
    this.health = const NotificationHealth(),
  });

  /// `app_notifications`.
  final bool enabled;

  /// System notification access.
  final bool hasAccess;

  /// Android API level; 0 when unknown.
  final int sdkInt;

  /// Listener bind state and counts (FR-04-22).
  final NotificationHealth health;

  /// Derived state.
  NotificationState get state => !enabled
      ? NotificationState.off
      : hasAccess
          ? NotificationState.on
          : NotificationState.needsAccess;

  /// Android 13+ sideloads may need "Allow restricted settings" (memory 04).
  bool get showRestrictedHint => sdkInt >= 33 && !hasAccess;
}

/// Notification lifecycle: configure native, drain what queued while Dart was
/// away, stream new ones (FR-04-01, FR-04-02, FR-04-16). Mirrors SmsEngine.
class NotificationEngine {
  /// Creates the engine.
  NotificationEngine({
    required NotificationSource source,
    required NotificationSettingsRepository settings,
    required WatchedAppsRepository watched,
    required HandleAppNotification handle,
    void Function(NotificationResult result)? onResult,
    ActivityLogger? activity,
  })  : _activity = activity,
        _source = source,
        _settings = settings,
        _watched = watched,
        _handle = handle,
        _onResult = onResult;

  final NotificationSource _source;
  final NotificationSettingsRepository _settings;
  final WatchedAppsRepository _watched;
  final HandleAppNotification _handle;
  final void Function(NotificationResult)? _onResult;
  final ActivityLogger? _activity;

  StreamSubscription<AppNotification>? _sub;

  /// True while subscribed.
  bool get running => _sub != null;

  /// Call at launch and on resume. Never throws.
  Future<void> start() async {
    try {
      await configure();
      await _sub?.cancel();
      _sub = _source.live.listen(
        (n) => unawaited(_handleAndAck([n])),
        onError: (Object _) {},
      );
      await drain();
    } on Object catch (e) {
      // Native side missing (tests, non-Android).
      AppLog.instance.warn(
        LogCategory.notifications,
        'engine.start_failed',
        fields: errorFields(e),
      );
    }
  }

  /// Pushes the switch and the effective allow-list to native (FR-04-19).
  Future<void> configure() async => await _source.configure(
        enabled: await _settings.isEnabled(),
        packages: PaymentApps.effectivePackages(await _watched.load()),
      );

  /// The user's own watched-app choices (FR-04-19).
  Future<WatchedApps> watchedApps() => _watched.load();

  /// Apps that posted notifications but are not watched; empty when the
  /// native side is missing (FR-04-20).
  Future<List<UnwatchedApp>> seenApps() async {
    try {
      return await _source.seenApps();
    } on Object {
      return const [];
    }
  }

  /// Switches a built-in app on or off and reconfigures native (FR-04-19).
  Future<void> setBuiltIn(String packageName, {required bool watched}) async {
    await _watched.setBuiltIn(packageName, watched: watched);
    await _reconfigure();
  }

  /// Starts reading an app the built-in list does not know (FR-04-20).
  Future<void> addApp(String packageName, String label) async {
    await _watched.addExtra(packageName, label);
    await _reconfigure();
  }

  /// Stops reading an app the user added (FR-04-20).
  Future<void> removeApp(String packageName) async {
    await _watched.removeExtra(packageName);
    await _reconfigure();
  }

  /// Clears the seen-apps list (FR-04-20).
  Future<void> forgetSeen() async {
    try {
      await _source.forgetSeen();
    } on Object {
      // Native side missing.
    }
  }

  Future<void> _reconfigure() async {
    try {
      await configure();
    } on Object {
      // Native side missing.
    }
  }

  /// Ingests notifications queued natively. Never throws.
  Future<void> drain() async {
    try {
      await _handleAndAck(await _source.drainPending());
    } on Object {
      // Native side missing.
    }
  }

  /// Acknowledges only what was stored; a failure stays queued (FR-04-24).
  Future<void> _handleAndAck(List<AppNotification> items) async {
    final stored = <AppNotification>[];
    for (final n in items) {
      if (await _safe(n)) stored.add(n);
    }
    if (stored.isEmpty) return;
    try {
      await _source.ack(stored);
    } on Object {
      // Read again next time; ingest is idempotent.
    }
  }

  /// Persists the switch and reconfigures native (FR-04-02).
  Future<void> setEnabled({required bool enabled}) async {
    await _settings.setEnabled(enabled: enabled);
    await _reconfigure();
  }

  /// Current switch and access; never throws.
  Future<NotificationSourceStatus> status() async {
    final enabled = await _settings.isEnabled();
    try {
      return NotificationSourceStatus(
        enabled: enabled,
        hasAccess: await _source.hasAccess(),
        sdkInt: await _source.sdkInt(),
        health: await _healthOrEmpty(),
      );
    } on Object {
      return NotificationSourceStatus(enabled: enabled);
    }
  }

  Future<NotificationHealth> _healthOrEmpty() async {
    try {
      return await _source.health();
    } on Object {
      return const NotificationHealth();
    }
  }

  /// Opens system settings; false when unavailable.
  Future<bool> openAccessSettings() async {
    try {
      await _source.openAccessSettings();
      return true;
    } on Object {
      return false;
    }
  }

  /// Stops listening.
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  Future<bool> _safe(AppNotification n) async {
    try {
      final started = DateTime.now();
      final r = await _handle(n);
      _onResult?.call(r);
      AppLog.instance.info(
        LogCategory.notifications,
        'notif.handled',
        fields: {'outcome': r.outcome?.name, 'skip': r.skip?.name},
      );
      await _record(r, started);
      return true;
    } on Object catch (e) {
      // One bad notification never stops the engine.
      AppLog.instance.error(
        LogCategory.notifications,
        'notif.failed',
        fields: errorFields(e),
      );
      return false;
    }
  }

  /// FR-22-01: one live entry per payment-app notification, counts only.
  /// Unwatched, summary, empty and switched-off ones are not logged.
  Future<void> _record(NotificationResult r, DateTime started) async {
    final skip = r.skip;
    if (skip != null &&
        skip != NotificationSkip.parser &&
        skip != NotificationSkip.chat) {
      return;
    }
    final o = r.outcome;
    await _activity?.record(
      ActivityEntry(
        at: started,
        source: ActivitySource.notifications,
        read: 1,
        relevant: skip == null ? 1 : 0,
        added: o == IngestOutcome.inserted ? 1 : 0,
        merged: o == IngestOutcome.merged ? 1 : 0,
        review: o == IngestOutcome.flagged ? 1 : 0,
        skipped: skip != null || o == IngestOutcome.skipped ? 1 : 0,
        millis: DateTime.now().difference(started).inMilliseconds,
        note: skip == null ? null : (r.reason ?? skip.text),
      ),
    );
  }
}
