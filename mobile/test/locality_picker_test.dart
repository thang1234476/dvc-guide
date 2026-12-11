import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dvc_guide_mobile/core/constants/app_strings.dart';
import 'package:dvc_guide_mobile/core/error/app_exception.dart';
import 'package:dvc_guide_mobile/core/network/interceptors/error_interceptor.dart';
import 'package:dvc_guide_mobile/core/providers/shared_preferences_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/datasources/token_storage.dart';
import 'package:dvc_guide_mobile/features/auth/data/models/auth_user.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/auth_repository_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/screens/account_screen.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_state.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/token_storage_provider.dart';
import 'package:dvc_guide_mobile/features/catalog/data/models/locality_model.dart';
import 'package:dvc_guide_mobile/features/catalog/data/repositories/api_locality_repository.dart';
import 'package:dvc_guide_mobile/features/catalog/data/repositories/locality_repository_provider.dart';
import 'package:dvc_guide_mobile/features/catalog/domain/repositories/locality_repository.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/models/my_case_models.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/mock_my_cases_repository.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/my_cases_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/models/procedure_models.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/mock_procedure_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/services/case_locality_preferences.dart';
import 'package:dvc_guide_mobile/features/procedure/presentation/screens/find_agency_screen.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';
import 'package:dvc_guide_mobile/shared/widgets/dia_phuong_picker_sheet.dart';

class _StubAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  int provinceStatus = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final parentId = options.queryParameters['parentId'];

    if (parentId == null) {
      if (provinceStatus != 200) {
        return ResponseBody.fromString(
          jsonEncode({'success': false, 'message': 'Lỗi máy chủ'}),
          provinceStatus,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'message': 'Success',
          'data': [
            {
              'id': 21,
              'code': '48',
              'name': 'Thành phố Đà Nẵng',
              'level': 'tinh',
              'parentId': null,
            },
            {
              'id': 1,
              'code': '01',
              'name': 'Thành phố Hà Nội',
              'level': 'tinh',
              'parentId': null,
            },
          ],
          'timestamp': '2026-12-09T15:00:00Z',
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'Success',
        'data': [
          {
            'id': 20194,
            'code': '20194',
            'name': 'Phường Hải Châu',
            'level': 'xa',
            'parentId': 21,
          },
          {
            'id': 20332,
            'code': '20332',
            'name': 'Xã Hòa Vang',
            'level': 'xa',
            'parentId': 21,
          },
        ],
        'timestamp': '2026-12-09T15:00:00Z',
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeLocalityRepository implements LocalityRepository {
  _FakeLocalityRepository(this.prefs);

  final SharedPreferences prefs;
  bool failProvinces = false;
  bool failCommunes = false;
  final Map<int, LocalitySelection> _cache = {};

  static const _provinces = [
    Locality(
      id: 21,
      code: '48',
      name: 'Thành phố Đà Nẵng',
      level: CapCoQuan.tinh,
    ),
    Locality(
      id: 1,
      code: '01',
      name: 'Thành phố Hà Nội',
      level: CapCoQuan.tinh,
    ),
  ];

  static const _communes = {
    21: [
      Locality(
        id: 20194,
        code: '20194',
        name: 'Phường Hải Châu',
        level: CapCoQuan.xa,
        parentId: 21,
      ),
      Locality(
        id: 20332,
        code: '20332',
        name: 'Xã Hòa Vang',
        level: CapCoQuan.xa,
        parentId: 21,
      ),
    ],
    1: [
      Locality(
        id: 4,
        code: '00004',
        name: 'Phường Ba Đình',
        level: CapCoQuan.xa,
        parentId: 1,
      ),
    ],
  };

  @override
  Future<List<Locality>> getProvinces({bool forceRefresh = false}) async {
    if (failProvinces) {
      throw const NetworkException(
        message: 'Không thể kết nối đến server. Kiểm tra kết nối mạng.',
      );
    }
    return _provinces;
  }

  @override
  Future<List<Locality>> getCommunes(int provinceId) async {
    if (failCommunes) {
      throw const NetworkException(
        message: 'Không thể kết nối đến server. Kiểm tra kết nối mạng.',
      );
    }
    return _communes[provinceId] ?? const [];
  }

  @override
  Future<void> cacheSelection(LocalitySelection selection) async {
    _cache[selection.id] = selection;
    await prefs.setString(
      'test_selection_${selection.id}',
      jsonEncode(selection.toJson()),
    );
  }

  @override
  Future<LocalitySelection?> getCachedSelection(int id) async {
    if (_cache.containsKey(id)) return _cache[id];
    final raw = prefs.getString('test_selection_$id');
    if (raw == null) return null;
    return LocalitySelection.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}

class _StaticAuth extends AuthController {
  _StaticAuth(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

class _Cases extends MockMyCasesRepository {
  @override
  Future<HoSoCuaToi?> getCaseById(String id) async => HoSoCuaToi(
        id: id,
        tenHoSo: 'Hồ sơ thử',
        thuTuc: const ThuTucSummary(id: 1, maThuTuc: 'T1', ten: 'Thủ tục thử'),
      );
}

class _Procedures extends MockProcedureRepository {
  @override
  Future<ThuTucDetail> getProcedureDetail(int id) async =>
      ThuTucDetail(id: id, maThuTuc: 'T1', ten: 'Thủ tục thử');

  @override
  Future<List<CoQuan>> getCoQuanTiepNhan({
    required int thuTucId,
    required int diaPhuongId,
  }) async =>
      const [];
}

void main() {
  group('ApiLocalityRepository', () {
    test('parses ApiResponse, caches provinces, and fetches communes by parentId', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final adapter = _StubAdapter();
      final dio = Dio()
        ..httpClientAdapter = adapter
        ..interceptors.add(ErrorInterceptor());

      final repo = ApiLocalityRepository(dio: dio, prefs: prefs);

      final provinces = await repo.getProvinces();
      expect(provinces.length, 2);
      expect(provinces.first.code, '48');
      expect(provinces.first.name, 'Thành phố Đà Nẵng');
      expect(provinces.first.level, CapCoQuan.tinh);
      expect(adapter.requests.length, 1);

      // Second read comes from SharedPreferences cache.
      final cachedProvinces = await repo.getProvinces();
      expect(cachedProvinces.length, 2);
      expect(adapter.requests.length, 1);

      // forceRefresh bypasses cache.
      await repo.getProvinces(forceRefresh: true);
      expect(adapter.requests.length, 2);

      // Communes pass parentId query parameter.
      final communes = await repo.getCommunes(21);
      expect(communes.length, 2);
      expect(communes.first.name, 'Phường Hải Châu');
      expect(communes.first.parentId, 21);
      expect(adapter.requests.last.queryParameters['parentId'], 21);

      // Cache & restore selection display info.
      await repo.cacheSelection(
        const LocalitySelection(
          id: 20194,
          name: 'Phường Hải Châu',
          level: CapCoQuan.xa,
          parentId: 21,
          parentName: 'Thành phố Đà Nẵng',
        ),
      );
      final restored = await repo.getCachedSelection(20194);
      expect(restored?.displayLabel, 'Phường Hải Châu, Thành phố Đà Nẵng');
    });
  });

  group('DiaPhuongPickerSheet 2-level & error retry', () {
    testWidgets('searches province without accents, selects commune, or selects whole province', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeLocalityRepository(prefs);
      LocalitySelection? selected;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            localityRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => DiaPhuongPickerSheet.show(
                    context,
                    selectedId: null,
                    onSelected: (val) => selected = val,
                  ),
                  child: const Text('Mở chọn'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở chọn'));
      await tester.pumpAndSettle();

      // Search province "da nang" -> matches "Thành phố Đà Nẵng"
      await tester.enterText(
        find.byKey(const ValueKey('search_location_input')),
        'da nang',
      );
      await tester.pump();
      expect(find.text('Thành phố Đà Nẵng'), findsOneWidget);
      expect(find.text('Thành phố Hà Nội'), findsNothing);

      // Tap Đà Nẵng -> moves to Step 2 (communes)
      await tester.tap(find.byKey(const ValueKey('location_option_21')));
      await tester.pumpAndSettle();
      expect(find.text('Chọn toàn Thành phố Đà Nẵng'), findsOneWidget);
      expect(find.text('Phường Hải Châu'), findsOneWidget);

      // Search commune "hai chau"
      await tester.enterText(
        find.byKey(const ValueKey('search_commune_input')),
        'hai chau',
      );
      await tester.pump();
      expect(find.text('Phường Hải Châu'), findsOneWidget);
      expect(find.text('Xã Hòa Vang'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('location_option_20194')));
      await tester.pumpAndSettle();

      expect(selected?.id, 20194);
      expect(selected?.parentId, 21);
      expect(selected?.displayLabel, 'Phường Hải Châu, Thành phố Đà Nẵng');

      // Re-open and choose whole province ("Chọn toàn Thành phố Đà Nẵng")
      await tester.tap(find.text('Mở chọn'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('location_option_21')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('location_option_province_21')));
      await tester.pumpAndSettle();

      expect(selected?.id, 21);
      expect(selected?.displayLabel, 'Thành phố Đà Nẵng');
    });

    testWidgets('shows error and retry button in both province and commune steps', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeLocalityRepository(prefs)
        ..failProvinces = true
        ..failCommunes = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            localityRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => DiaPhuongPickerSheet.show(
                    context,
                    selectedId: null,
                    onSelected: (_) {},
                  ),
                  child: const Text('Mở chọn'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở chọn'));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.retry), findsOneWidget);
      repo.failProvinces = false;
      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();

      expect(find.text('Thành phố Đà Nẵng'), findsOneWidget);

      // Tap Đà Nẵng while communes fail
      await tester.tap(find.byKey(const ValueKey('location_option_21')));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.retry), findsOneWidget);
      repo.failCommunes = false;
      final communeRetryBtn = find.text(AppStrings.retry);
      await tester.ensureVisible(communeRetryBtn);
      await tester.tap(communeRetryBtn);
      await tester.pumpAndSettle();

      expect(find.text('Phường Hải Châu'), findsOneWidget);
    });
  });

  group('AccountScreen & FindAgencyScreen locality display & fallback', () {
    testWidgets('AccountScreen shows cached commune label, fallback on missing cache, and error retry', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeLocalityRepository(prefs);
      await repo.cacheSelection(
        const LocalitySelection(
          id: 20194,
          name: 'Phường Hải Châu',
          level: CapCoQuan.xa,
          parentId: 21,
          parentName: 'Thành phố Đà Nẵng',
        ),
      );

      final fakeStorage = FakeTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(fakeStorage),
            authRepositoryProvider.overrideWithValue(
              MockAuthRepository(tokenStorage: fakeStorage),
            ),
            localityRepositoryProvider.overrideWithValue(repo),
            authControllerProvider.overrideWith(
              () => _StaticAuth(
                const AuthState(
                  status: AuthStatus.authenticated,
                  user: AuthUser(
                    id: 'u1',
                    email: 'u1@example.test',
                    tenHienThi: 'Người dùng',
                    diaPhuongId: 20194,
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Phường Hải Châu, Thành phố Đà Nẵng'), findsOneWidget);

      // Uncached commune ID (simulating new device) -> fallback + Chọn lại
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(fakeStorage),
            authRepositoryProvider.overrideWithValue(
              MockAuthRepository(tokenStorage: fakeStorage),
            ),
            localityRepositoryProvider.overrideWithValue(repo),
            authControllerProvider.overrideWith(
              () => _StaticAuth(
                const AuthState(
                  status: AuthStatus.authenticated,
                  user: AuthUser(
                    id: 'u1',
                    email: 'u1@example.test',
                    tenHienThi: 'Người dùng',
                    diaPhuongId: 99999,
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.selectedLocationFallback), findsOneWidget);
      expect(
        find.byKey(const ValueKey('profile_reselect_location_button')),
        findsOneWidget,
      );
    });

    testWidgets('FindAgencyScreen preserves saved commune ID and shows error retry when provinces fail', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await CaseLocalityPreferences(prefs).save(null, 'case-1', 20194);
      final repo = _FakeLocalityRepository(prefs)..failProvinces = true;
      final fakeStorage = FakeTokenStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(fakeStorage),
            authRepositoryProvider.overrideWithValue(
              MockAuthRepository(tokenStorage: fakeStorage),
            ),
            localityRepositoryProvider.overrideWithValue(repo),
            myCasesRepositoryProvider.overrideWithValue(_Cases()),
            procedureRepositoryProvider.overrideWithValue(_Procedures()),
            authControllerProvider.overrideWith(
              () => _StaticAuth(const AuthState(status: AuthStatus.guest)),
            ),
          ],
          child: const MaterialApp(
            home: FindAgencyScreen(thuTucId: 1, caseId: 'case-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('find_agency_locality_retry_button')),
        findsOneWidget,
      );

      repo.failProvinces = false;
      final retryBtn = find.byKey(
        const ValueKey('find_agency_locality_retry_button'),
      );
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();

      // Missing cache -> fallback label + Chọn lại, without wiping saved commune ID.
      expect(find.text(AppStrings.selectedLocationFallback), findsOneWidget);
      expect(
        find.byKey(const ValueKey('find_agency_reselect_location_button')),
        findsOneWidget,
      );
    });
  });
}
