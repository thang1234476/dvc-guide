import '../../data/models/locality_model.dart';

abstract class LocalityRepository {
  Future<List<Locality>> getProvinces({bool forceRefresh = false});

  Future<List<Locality>> getCommunes(int provinceId);

  Future<LocalitySelection?> getCachedSelection(int id);

  Future<void> cacheSelection(LocalitySelection selection);
}
