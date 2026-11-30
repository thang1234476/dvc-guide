import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:dvc_guide_mobile/core/constants/google_auth_config.dart';
import 'package:dvc_guide_mobile/features/auth/domain/exceptions/auth_exception.dart';

class GoogleSignInService {
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: GoogleAuthConfig.serverClientId,
    );
    _initialized = true;
  }

  /// Trả về Google ID token, hoặc null nếu người dùng huỷ.
  Future<String?> signIn() async {
    if (!GoogleAuthConfig.isConfigured) {
      throw const AuthException(
        AuthErrorCode.khac,
        'Chưa cấu hình đăng nhập Google (thiếu GOOGLE_SERVER_CLIENT_ID).',
      );
    }
    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          AuthErrorCode.khac,
          'Không lấy được thông tin đăng nhập từ Google.',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw AuthException(
        AuthErrorCode.khac,
        'Đăng nhập Google thất bại (${e.code.name}).',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Không để lỗi Google làm hỏng việc đăng xuất của app.
    }
  }
}

final googleSignInServiceProvider =
    Provider<GoogleSignInService>((ref) => GoogleSignInService());