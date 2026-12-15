import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';

final targetsRepositoryProvider = Provider<TargetsRepository>((ref) {
  return TargetsRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
  );
});

final targetsListProvider = FutureProvider<List<TargetOut>>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const [];
  }
  return ref.read(targetsRepositoryProvider).listTargets();
});
