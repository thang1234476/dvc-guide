import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dvc_guide_mobile/core/providers/shared_preferences_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/datasources/token_storage.dart';
import 'package:dvc_guide_mobile/features/auth/data/models/auth_user.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/auth_repository_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:dvc_guide_mobile/features/auth/domain/models/dia_phuong.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_state.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/models/my_case_models.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/mock_my_cases_repository.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/my_cases_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/models/procedure_models.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/api_procedure_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/mock_procedure_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/services/case_locality_preferences.dart';
import 'package:dvc_guide_mobile/features/procedure/presentation/screens/find_agency_screen.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';

class _Auth extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUser(id: 'owner', email: 'owner@example.test', diaPhuongId: 1),
  );
}

class _AuthRepo extends MockAuthRepository {
  _AuthRepo() : super(tokenStorage: FakeTokenStorage());
  @override
  Future<List<DiaPhuong>> getDiaPhuongList() async => const [
    DiaPhuong(id: 1, ten: 'Khu vực A'),
    DiaPhuong(id: 2, ten: 'Khu vực B'),
  ];
}

class _Cases extends MockMyCasesRepository {
  @override
  Future<HoSoCuaToi?> getCaseById(String id) async => HoSoCuaToi(
    id: id,
    tenHoSo: 'Hồ sơ kiểm thử',
    thuTuc: const ThuTucSummary(id: 1, maThuTuc: 'T1', ten: 'Thủ tục thử'),
  );
}

class _Procedures extends MockProcedureRepository {
  final requests = <int>[];
  final pending = <int, Completer<List<CoQuan>>>{};
  @override
  Future<ThuTucDetail> getProcedureDetail(int id) async =>
      ThuTucDetail(id: id, maThuTuc: 'T1', ten: 'Thủ tục thử');
  @override
  Future<List<CoQuan>> getCoQuanTiepNhan({
    required int thuTucId,
    required int diaPhuongId,
  }) {
    requests.add(diaPhuongId);
    return (pending[diaPhuongId] = Completer<List<CoQuan>>()).future;
  }
}

CoQuan _agency(int locality) => CoQuan(
  id: locality,
  ten: 'Cơ quan khu vực $locality',
  cap: CapCoQuan.xa,
  diaPhuongId: locality,
  diaChi: 'Số $locality, đường kiểm thử, khu vực $locality',
  daKiemChung: true,
);

Widget _app(SharedPreferences prefs, _Procedures procedures) => ProviderScope(
  overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    authControllerProvider.overrideWith(_Auth.new),
    authRepositoryProvider.overrideWithValue(_AuthRepo()),
    myCasesRepositoryProvider.overrideWithValue(_Cases()),
    procedureRepositoryProvider.overrideWithValue(procedures),
  ],
  child: const MaterialApp(
    home: FindAgencyScreen(thuTucId: 1, caseId: 'dossier'),
  ),
);

class _Adapter implements HttpClientAdapter {
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? cancel,
  ) async {
    request = o;
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'source': 'database',
          'status': 'found',
          'agencies': [
            {
              'id': 8,
              'name': 'Bộ phận tiếp nhận',
              'level': 'xa',
              'localityId': 2,
              'address': 'Số 8, đường kiểm thử',
              'verified': true,
              'addressSource': 'quan_tri',
            },
          ],
        },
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

void main() {
  test(
    'HTTP client sends selected locality and preserves full address and agency database ID',
    () async {
      final adapter = _Adapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final result = await ApiProcedureRepository(
        dio: dio,
      ).getCoQuanTiepNhan(thuTucId: 12, diaPhuongId: 2);
      expect(adapter.request!.path, '/api/v1/procedures/12/receiving-agencies');
      expect(adapter.request!.queryParameters['localityId'], 2);
      expect(result.single.id, 8);
      expect(result.single.diaChi, 'Số 8, đường kiểm thử');
      expect(result.single.daKiemChung, true);
    },
  );

  testWidgets(
    'late response for old locality cannot overwrite newly selected area',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final procedures = _Procedures();
      await tester.pumpWidget(_app(prefs, procedures));
      await tester.pump(const Duration(milliseconds: 100));
      expect(procedures.requests, [1]);
      final picker = find.byKey(const ValueKey('find_agency_location_picker'));
      await tester.ensureVisible(picker);
      await tester.tap(picker);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.ensureVisible(find.byKey(const ValueKey('location_option_2')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('location_option_2')));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(procedures.requests, [1, 2]);
      procedures.pending[2]!.complete([_agency(2)]);
      await tester.pumpAndSettle();
      expect(find.text('Cơ quan khu vực 2'), findsOneWidget);
      expect(find.text('Số 2, đường kiểm thử, khu vực 2'), findsOneWidget);
      procedures.pending[1]!.complete([_agency(1)]);
      await tester.pumpAndSettle();
      expect(find.text('Cơ quan khu vực 1'), findsNothing);
      expect(find.text('Cơ quan khu vực 2'), findsOneWidget);
      expect(
        CaseLocalityPreferences(prefs).resolve(
          userId: 'owner',
          caseId: 'dossier',
          validIds: {1, 2},
          profileLocalityId: 1,
        ),
        2,
      );
      expect(
        CaseLocalityPreferences(prefs).resolve(
          userId: 'owner',
          caseId: 'other',
          validIds: {1, 2},
          profileLocalityId: 1,
        ),
        1,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'saved dossier area overrides account default after opening screen again',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await CaseLocalityPreferences(prefs).save('owner', 'dossier', 2);
      final procedures = _Procedures();
      await tester.pumpWidget(_app(prefs, procedures));
      await tester.pump(const Duration(milliseconds: 100));
      expect(procedures.requests, [2]);
      procedures.pending[2]!.complete([]);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Dịch vụ tìm địa chỉ bên ngoài chưa được kích hoạt',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
