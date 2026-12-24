import 'dart:convert';

import 'package:hisaab/features/ipo_insurance/domain/tracker.dart';
import 'package:hisaab/features/settings_data_sources/domain/setting_key.dart';
import 'package:hisaab/features/settings_data_sources/domain/settings_repository.dart';
import 'package:parser_core/parser_core.dart';

/// [TrackerRepository] as two JSON lists in the encrypted settings table.
class TrackerRepositoryImpl implements TrackerRepository {
  /// Creates the store.
  const TrackerRepositoryImpl(this._settings);

  final SettingsRepository _settings;

  static const _ipos = SettingKey<String>('ipo_applications', '');
  static const _policies = SettingKey<String>('insurance_policies', '');

  static List<T> _decode<T>(
    String raw,
    T Function(Map<String, Object?>) read,
  ) {
    if (raw.isEmpty) return [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          read((e as Map).cast<String, Object?>()),
      ];
    } on Object {
      return [];
    }
  }

  Future<List<IpoApplication>> _readIpos() async =>
      _decode(await _settings.read(_ipos), IpoApplication.fromJson);

  Future<List<InsurancePolicy>> _readPolicies() async =>
      _decode(await _settings.read(_policies), InsurancePolicy.fromJson);

  static List<IpoApplication> _byTime(List<IpoApplication> l) =>
      l..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  static List<InsurancePolicy> _byDue(List<InsurancePolicy> l) => l
    ..sort(
      (a, b) => (a.dueEpochDay ?? 1 << 30).compareTo(b.dueEpochDay ?? 1 << 30),
    );

  @override
  Stream<List<IpoApplication>> watchIpos() => _settings
      .watch(_ipos)
      .map((raw) => _byTime(_decode(raw, IpoApplication.fromJson)));

  @override
  Stream<List<InsurancePolicy>> watchPolicies() => _settings
      .watch(_policies)
      .map((raw) => _byDue(_decode(raw, InsurancePolicy.fromJson)));

  Future<bool> _save<T>(
    SettingKey<String> key,
    List<T> items,
    Map<String, Object?> Function(T) write,
  ) async {
    final next = jsonEncode([for (final i in items) write(i)]);
    if (next == await _settings.read(key)) return false;
    await _settings.write(key, next);
    return true;
  }

  @override
  Future<bool> capture(String body, String sender, int receivedAt) async {
    var changed = false;
    final ipo = IpoParser.parse(body, receivedAt);
    if (ipo != null) {
      final apps = await _readIpos();
      final next = applyIpo(apps, ipo);
      if (!identical(next, apps)) {
        changed = await _save(_ipos, next, (a) => a.toJson());
      }
    }
    final policy = InsuranceParser.parse(body, sender, receivedAt);
    if (policy != null) {
      changed = await _save(
            _policies,
            applyPolicy(await _readPolicies(), policy),
            (p) => p.toJson(),
          ) ||
          changed;
    }
    return changed;
  }

  @override
  Future<void> removeIpo(IpoApplication app) async {
    final apps = await _readIpos()
      ..removeWhere(
        (a) => a.company == app.company && a.updatedAt == app.updatedAt,
      );
    await _save(_ipos, apps, (a) => a.toJson());
  }

  @override
  Future<void> removePolicy(InsurancePolicy policy) async {
    final all = await _readPolicies()
      ..removeWhere(
        (p) =>
            p.insurer == policy.insurer && p.policyLast4 == policy.policyLast4,
      );
    await _save(_policies, all, (p) => p.toJson());
  }
}
