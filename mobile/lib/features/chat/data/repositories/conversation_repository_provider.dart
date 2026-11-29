import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/viewmodels/auth_controller.dart';
import 'api_conversation_repository.dart';

final conversationRepositoryProvider = Provider<ApiConversationRepository>((ref) {
  // Đổi tài khoản thì tạo repo mới, không dùng lại dữ liệu của người trước.
  ref.watch(authControllerProvider.select((s) => s.user?.id));
  return ApiConversationRepository(ref.watch(apiClientProvider));
});