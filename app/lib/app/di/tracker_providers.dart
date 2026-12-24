import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/features/ipo_insurance/data/tracker_repository_impl.dart';
import 'package:hisaab/features/ipo_insurance/domain/tracker.dart';

/// IPO and insurance store (F-42).
final trackerRepositoryProvider = Provider<TrackerRepository>(
  (ref) => TrackerRepositoryImpl(ref.watch(settingsRepositoryProvider)),
);

/// Applications, newest first.
final ipoApplicationsProvider = StreamProvider<List<IpoApplication>>(
  (ref) => ref.watch(trackerRepositoryProvider).watchIpos(),
);

/// Policies, soonest due first.
final insurancePoliciesProvider = StreamProvider<List<InsurancePolicy>>(
  (ref) => ref.watch(trackerRepositoryProvider).watchPolicies(),
);
