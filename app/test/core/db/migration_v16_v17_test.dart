import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/core/db/app_database.dart';

import '../../support/v4_schema.dart';

void main() {
  test('v16 database upgrades to v17, contribution table usable', () async {
    final dir = Directory.systemTemp.createTempSync('hisaab_mig17');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/h.db');
    final seed = AppDatabase(NativeDatabase(file));
    await dropV17(seed);
    await seed.customStatement('PRAGMA user_version = 16');
    await seed.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await db.into(db.holdingContributions).insert(
          HoldingContributionsCompanion.insert(
            identifier: 'NPS:1156',
            month: '2026-09',
            amountMinor: 940900,
            at: 1,
            claimKey: 'k',
          ),
        );
    expect(await db.select(db.holdingContributions).get(), hasLength(1));
  });
}
