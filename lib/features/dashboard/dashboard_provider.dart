import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => const DashboardRepository(),
);

final dashboardProvider = FutureProvider<DashboardSnapshot>((ref) async {
  return ref.read(dashboardRepositoryProvider).fetch();
});
