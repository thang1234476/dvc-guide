import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dvc_guide_mobile/core/error/app_exception.dart';
import 'package:dvc_guide_mobile/core/network/api_endpoints.dart';
import 'package:dvc_guide_mobile/core/network/api_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/locality_repository.dart';
import '../models/locality_model.dart';

class ApiLocalityRepository implements LocalityRepository {
  ApiLocalityRepository({
    required Dio dio,
    required SharedPreferences prefs,
  })  : _dio = dio,
        _prefs = prefs;

  final Dio _dio;
  final SharedPreferences _prefs;

  static const String provincesCacheKey = 'catalog_provinces_cache_v1';
  static const String selectionCacheKey = 'catalog_locality_selections_v1';

  @override
  Future<List<Locality>> getProvinces({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = _readProvincesCache();
      if (cached != null && cached.isNotEmpty) {
        return cached;
      }
    }

    final list = await _fetchLocalities();
    if (list.isNotEmpty) {
      await _writeProvincesCache(list);
    }
    return list;
  }

  @override
  Future<List<Locality>> getCommunes(int provinceId) {
    return _fetchLocalities(queryParameters: {'parentId': provinceId});
  }

  @override
  Future<LocalitySelection?> getCachedSelection(int id) async {
    final map = _readSelectionMap();
    final raw = map[id.toString()];
    if (raw is Map<String, dynamic>) {
      try {
        return LocalitySelection.fromJson(raw);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  @override
  Future<void> cacheSelection(LocalitySelection selection) async {
    final map = _readSelectionMap();
    map[selection.id.toString()] = selection.toJson();
    await _prefs.setString(selectionCacheKey, jsonEncode(map));
  }

  Future<List<Locality>> _fetchLocalities({
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _dio.get(
        ApiEndpoints.localities,
        queryParameters: queryParameters,
      );
      final body = _toJsonMap(res.data);
      final parsed = ApiResponse<List<Locality>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>)
            .map((e) => Locality.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      if (!parsed.success) {
        throw ApiException(
          message: parsed.message ?? 'Không thể tải danh sách địa phương.',
          statusCode: res.statusCode ?? 0,
        );
      }
      return parsed.data ?? const [];
    } on AppException {
      rethrow;
    } on DioException catch (e) {
      final err = e.error;
      if (err is AppException) {
        throw err;
      }
      throw NetworkException(
        message: 'Không thể tải danh sách địa phương. Vui lòng thử lại.',
        originalError: e,
      );
    } catch (e) {
      throw UnexpectedException(
        message: 'Dữ liệu địa phương từ server không đúng định dạng.',
        originalError: e,
      );
    }
  }

  Map<String, dynamic> _toJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String) return jsonDecode(raw) as Map<String, dynamic>;
    throw const FormatException('Response không phải JSON object');
  }

  List<Locality>? _readProvincesCache() {
    final raw = _prefs.getString(provincesCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .map((e) => Locality.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeProvincesCache(List<Locality> provinces) async {
    final encoded = jsonEncode(provinces.map((p) => p.toJson()).toList());
    await _prefs.setString(provincesCacheKey, encoded);
  }

  Map<String, dynamic> _readSelectionMap() {
    final raw = _prefs.getString(selectionCacheKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return {};
  }
}
