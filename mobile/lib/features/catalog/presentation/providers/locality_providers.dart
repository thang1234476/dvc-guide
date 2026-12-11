import 'package:dvc_guide_mobile/core/constants/app_strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/locality_model.dart';
import '../../data/repositories/locality_repository_provider.dart';

class ProvincesNotifier extends AsyncNotifier<List<Locality>> {
  @override
  Future<List<Locality>> build() {
    return ref.watch(localityRepositoryProvider).getProvinces();
  }

  Future<void> retry() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(localityRepositoryProvider).getProvinces(forceRefresh: true),
    );
  }
}

final provincesProvider =
    AsyncNotifierProvider<ProvincesNotifier, List<Locality>>(
  ProvincesNotifier.new,
);

final communesByProvinceProvider =
    FutureProvider.autoDispose.family<List<Locality>, int>((ref, provinceId) {
  return ref.watch(localityRepositoryProvider).getCommunes(provinceId);
});

final cachedLocalitySelectionProvider =
    FutureProvider.autoDispose.family<LocalitySelection?, int>((ref, id) {
  return ref.watch(localityRepositoryProvider).getCachedSelection(id);
});

final resolvedLocalityProvider = Provider.autoDispose
    .family<AsyncValue<ResolvedLocality?>, int?>((ref, localityId) {
  if (localityId == null) {
    return const AsyncData(null);
  }

  final provincesAsync = ref.watch(provincesProvider);
  final cachedAsync = ref.watch(cachedLocalitySelectionProvider(localityId));

  if (provincesAsync.hasValue) {
    final provinces = provincesAsync.requireValue;
    for (final province in provinces) {
      if (province.id == localityId) {
        return AsyncData(
          ResolvedLocality(
            id: province.id,
            label: province.name,
            isFallback: false,
            provinceId: province.id,
          ),
        );
      }
    }
    if (cachedAsync.isLoading && !cachedAsync.hasValue) {
      return const AsyncLoading();
    }
    final cached = cachedAsync.valueOrNull;
    if (cached != null) {
      return AsyncData(
        ResolvedLocality(
          id: cached.id,
          label: cached.displayLabel,
          isFallback: false,
          provinceId: cached.parentId ?? cached.id,
        ),
      );
    }
    return AsyncData(
      ResolvedLocality(
        id: localityId,
        label: AppStrings.selectedLocationFallback,
        isFallback: true,
        provinceId: null,
      ),
    );
  }

  if (provincesAsync.hasError) {
    final cached = cachedAsync.valueOrNull;
    if (cached != null) {
      return AsyncData(
        ResolvedLocality(
          id: cached.id,
          label: cached.displayLabel,
          isFallback: false,
          provinceId: cached.parentId ?? cached.id,
        ),
      );
    }
    return AsyncError(
      provincesAsync.error!,
      provincesAsync.stackTrace ?? StackTrace.current,
    );
  }

  return const AsyncLoading();
});
