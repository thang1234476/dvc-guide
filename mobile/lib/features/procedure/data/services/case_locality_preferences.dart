import 'package:shared_preferences/shared_preferences.dart';

/// Search area is per account and dossier on this device, not a profile update.
class CaseLocalityPreferences {
  CaseLocalityPreferences(this.prefs);
  final SharedPreferences prefs;

  String _key(String? userId, String caseId) =>
      'receiving_area_v1:${userId == null ? 'guest' : 'user-${Uri.encodeComponent(userId)}'}:${Uri.encodeComponent(caseId)}';

  int? resolve({
    required String? userId,
    required String caseId,
    Set<int>? validIds,
    int? profileLocalityId,
  }) {
    final key = _key(userId, caseId);
    if (prefs.containsKey(key)) {
      final saved = prefs.getInt(key);
      if (saved == 0) return null; // Explicitly cleared for this dossier.
      if (saved != null && saved > 0 && (validIds == null || validIds.contains(saved))) {
        return saved;
      }
    }
    if (profileLocalityId != null &&
        profileLocalityId > 0 &&
        (validIds == null || validIds.contains(profileLocalityId))) {
      return profileLocalityId;
    }
    return null;
  }

  Future<void> save(String? userId, String caseId, int? localityId) async {
    if (!await prefs.setInt(_key(userId, caseId), localityId ?? 0)) {
      throw StateError('Không lưu được địa phương trên thiết bị.');
    }
  }
}
