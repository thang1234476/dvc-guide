import 'package:dvc_guide_mobile/core/constants/app_constants.dart';
import 'package:dvc_guide_mobile/core/network/api_client.dart';
import 'package:dvc_guide_mobile/core/providers/shared_preferences_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/auth_repository_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/locality_repository.dart';
import 'api_locality_repository.dart';
import 'mock_locality_repository.dart';

final localityRepositoryProvider = Provider<LocalityRepository>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  final prefs = ref.watch(sharedPreferencesProvider);

  if (AppConstants.useMockAuth || authRepo is MockAuthRepository) {
    return MockLocalityRepository(authRepo: authRepo, prefs: prefs);
  }

  return ApiLocalityRepository(
    dio: ref.watch(apiClientProvider),
    prefs: prefs,
  );
});
