import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/app/di/security_providers.dart';
import 'package:hisaab/features/security_privacy/domain/shake_detector.dart';
import 'package:hisaab/features/settings_data_sources/domain/setting_key.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// While the app is open and "Shake to hide" is on, shaking the phone hides
/// or shows amounts (FR-25-27). Listens to the accelerometer only then, so it
/// costs nothing when off or in the background.
class ShakeHide extends ConsumerStatefulWidget {
  /// Wraps [child].
  const ShakeHide({required this.child, super.key});

  /// The app.
  final Widget child;

  @override
  ConsumerState<ShakeHide> createState() => _ShakeHideState();
}

class _ShakeHideState extends ConsumerState<ShakeHide>
    with WidgetsBindingObserver {
  StreamSubscription<AccelerometerEvent>? _sub;
  final _detector = ShakeDetector();
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync(ref.read(shakeToHideProvider).value ?? false);
  }

  void _sync(bool on) {
    final want = on && _foreground && _supported;
    if (want && _sub == null) {
      try {
        _sub = accelerometerEventStream(
          samplingPeriod: SensorInterval.gameInterval,
        ).listen(_onEvent, onError: (Object _) {});
      } on Object {
        _sub = null;
      }
    } else if (!want && _sub != null) {
      unawaited(_sub!.cancel());
      _sub = null;
    }
  }

  static bool get _supported {
    try {
      return Platform.isAndroid;
    } on Object {
      return false;
    }
  }

  void _onEvent(AccelerometerEvent e) {
    if (!_detector.add(e.x, e.y, e.z, DateTime.now().millisecondsSinceEpoch)) {
      return;
    }
    unawaited(_toggle());
  }

  Future<void> _toggle() async {
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final hidden = await repo.read(SettingKeys.hideAmounts);
      await repo.write(SettingKeys.hideAmounts, !hidden);
      await HapticFeedback.mediumImpact();
    } on Object {
      // A failed toggle is not worth a message.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(shakeToHideProvider, (_, next) => _sync(next.value ?? false));
    return widget.child;
  }
}
