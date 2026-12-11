import 'dart:convert';

import 'package:dvc_guide_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/locality_repository.dart';
import '../models/locality_model.dart';
import 'api_locality_repository.dart';

class MockLocalityRepository implements LocalityRepository {
  MockLocalityRepository({
    required AuthRepository authRepo,
    SharedPreferences? prefs,
    Map<int, List<Locality>>? communesByProvince,
  })  : _authRepo = authRepo,
        _prefs = prefs,
        _communesByProvince = communesByProvince ?? const {};

  final AuthRepository _authRepo;
  final SharedPreferences? _prefs;
  final Map<int, List<Locality>> _communesByProvince;
  final Map<int, LocalitySelection> _memorySelections = {};

  @override
  Future<List<Locality>> getProvinces({bool forceRefresh = false}) async {
    final list = await _authRepo.getDiaPhuongList();
    return list
        .map(
          (d) => Locality(
            id: d.id,
            name: d.ten,
            level: CapCoQuan.tinh,
          ),
        )
        .toList();
  }

  @override
  Future<List<Locality>> getCommunes(int provinceId) async {
    return _communesByProvince[provinceId] ?? const [];
  }

  @override
  Future<LocalitySelection?> getCachedSelection(int id) async {
    final inMemory = _memorySelections[id];
    if (inMemory != null) return inMemory;
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(ApiLocalityRepository.selectionCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final item = decoded[id.toString()];
        if (item is Map<String, dynamic>) {
          return LocalitySelection.fromJson(item);
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> cacheSelection(LocalitySelection selection) async {
    _memorySelections[selection.id] = selection;
    final prefs = _prefs;
    if (prefs == null) return;
    final raw = prefs.getString(ApiLocalityRepository.selectionCacheKey);
    Map<String, dynamic> map = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          map = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    map[selection.id.toString()] = selection.toJson();
    await prefs.setString(
      ApiLocalityRepository.selectionCacheKey,
      jsonEncode(map),
    );
  }
}
