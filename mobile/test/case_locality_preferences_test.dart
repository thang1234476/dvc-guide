import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dvc_guide_mobile/features/procedure/data/services/case_locality_preferences.dart';

void main() {
  late CaseLocalityPreferences store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'last_selected_dia_phuong_id': 99});
    store = CaseLocalityPreferences(await SharedPreferences.getInstance());
  });
  int? resolve(String? user, String dossier, {int? profile = 1}) =>
      store.resolve(
        userId: user,
        caseId: dossier,
        validIds: {1, 2, 3},
        profileLocalityId: profile,
      );

  test(
    'dossier override wins over profile and does not alter another dossier',
    () async {
      await store.save('alice', 'case-A', 2);
      expect(resolve('alice', 'case-A'), 2);
      expect(resolve('alice', 'case-B'), 1);
    },
  );
  test(
    'account and guest preferences cannot leak into another account',
    () async {
      await store.save('alice', 'case-A', 2);
      await store.save(null, 'case-A', 3);
      expect(resolve('bob', 'case-A'), 1);
      expect(resolve(null, 'case-A'), 3);
      expect(resolve('alice', 'case-A'), 2);
    },
  );
  test('explicit clear survives reload instead of restoring profile', () async {
    await store.save('alice', 'case-A', null);
    expect(resolve('alice', 'case-A'), isNull);
    expect(resolve('alice', 'case-B'), 1);
  });
  test(
    'obsolete selected locality falls back to valid profile, never global preference',
    () async {
      await store.save('alice', 'case-A', 99);
      expect(resolve('alice', 'case-A'), 1);
      expect(resolve('alice', 'case-A', profile: 99), isNull);
    },
  );
  test('encoded identifiers cannot collide', () async {
    await store.save('a:b', 'c', 2);
    expect(resolve('a', 'b:c'), 1);
  });
}
