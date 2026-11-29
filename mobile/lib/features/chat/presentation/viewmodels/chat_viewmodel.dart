import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/chat_models.dart';
import 'package:dvc_guide_mobile/core/error/app_exception.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/conversation_summary.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/api_conversation_repository.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/conversation_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';

class ChatState {
  final bool isLoading;
  final bool isTyping;
  final List<TinNhan> messages;
  final String? maThuTucContext;
  final String? contextProcedureName;
  final String? tenGiayToContext;
  final int? thanhPhanHoSoIdContext;
  final int? truongHopIdContext;
  final Map<int, bool?> feedbacks; // tinNhanId -> true/false/null
  final String? lastFailedText;
  final String? error;
  final String? conversationId;
  final DateTime? conversationCreatedAt;
  final String? conversationTitle;

  const ChatState({
    this.isLoading = false,
    this.isTyping = false,
    this.messages = const [],
    this.maThuTucContext,
    this.contextProcedureName,
    this.tenGiayToContext,
    this.thanhPhanHoSoIdContext,
    this.truongHopIdContext,
    this.feedbacks = const {},
    this.lastFailedText,
    this.error,
    this.conversationId,
    this.conversationCreatedAt,
    this.conversationTitle,
  });

  ChatState copyWith({
    bool? isLoading,
    bool? isTyping,
    List<TinNhan>? messages,
    String? maThuTucContext,
    bool clearMaThuTuc = false,
    String? contextProcedureName,
    bool clearContextName = false,
    String? tenGiayToContext,
    bool clearGiayTo = false,
    int? thanhPhanHoSoIdContext,
    int? truongHopIdContext,
    Map<int, bool?>? feedbacks,
    String? lastFailedText,
    bool clearFailedText = false,
    String? error,
    bool clearError = false,
    String? conversationId,
    bool clearConversationId = false,
    DateTime? conversationCreatedAt,
    bool clearConversationCreatedAt = false,
    String? conversationTitle,
    bool clearConversationTitle = false,
  }) {
    return ChatState(
      isLoading: isLoading ?? this.isLoading,
      isTyping: isTyping ?? this.isTyping,
      messages: messages ?? this.messages,
      maThuTucContext:
          clearMaThuTuc ? null : (maThuTucContext ?? this.maThuTucContext),
      contextProcedureName: clearContextName
          ? null
          : (contextProcedureName ?? this.contextProcedureName),
      tenGiayToContext:
          clearGiayTo ? null : (tenGiayToContext ?? this.tenGiayToContext),
      thanhPhanHoSoIdContext: clearGiayTo
          ? null
          : (thanhPhanHoSoIdContext ?? this.thanhPhanHoSoIdContext),
      truongHopIdContext: clearGiayTo
          ? null
          : (truongHopIdContext ?? this.truongHopIdContext),
      feedbacks: feedbacks ?? this.feedbacks,
      lastFailedText:
          clearFailedText ? null : (lastFailedText ?? this.lastFailedText),
      error: clearError ? null : (error ?? this.error),
      conversationId: clearConversationId
          ? null
          : (conversationId ?? this.conversationId),
      conversationCreatedAt: clearConversationCreatedAt
          ? null
          : (conversationCreatedAt ?? this.conversationCreatedAt),
      conversationTitle: clearConversationTitle
          ? null
          : (conversationTitle ?? this.conversationTitle),
    );
  }
}

class ChatViewModel extends StateNotifier<ChatState> {
  final Ref _ref;

  /// Đổi thủ tục ngữ cảnh giữa chừng thì câu hỏi kế tiếp mở cuộc trò chuyện mới
  /// (server gắn thủ tục vào cuộc trò chuyện lúc tạo).
  bool _forceNewConversation = false;

  ChatViewModel(this._ref, {String? initialMaThuTuc})
      : super(const ChatState(isLoading: true)) {
    init(initialMaThuTuc);
  }

  String _errorText(Object e) {
    if (e is AppException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> init(String? initialMaThuTuc) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      String? procedureName;
      if (initialMaThuTuc != null && initialMaThuTuc.isNotEmpty) {
        final procedureRepo = _ref.read(procedureRepositoryProvider);
        final proc = await procedureRepo.getProcedureByMa(initialMaThuTuc);
        procedureName = proc?.ten;
      }

      state = state.copyWith(
        isLoading: false,
        messages: [ApiConversationRepository.greeting()],
        maThuTucContext: initialMaThuTuc,
        contextProcedureName: procedureName,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _errorText(e));
    }
  }

  Future<void> setContextProcedure(String? maThuTuc) async {
    if (state.conversationId != null && maThuTuc != state.maThuTucContext) {
      _forceNewConversation = true;
    }
    if (maThuTuc == null) {
      state = state.copyWith(clearMaThuTuc: true, clearContextName: true);
      return;
    }
    final procedureRepo = _ref.read(procedureRepositoryProvider);
    final proc = await procedureRepo.getProcedureByMa(maThuTuc);
    state = state.copyWith(
      maThuTucContext: maThuTuc,
      contextProcedureName: proc?.ten ?? maThuTuc,
    );
  }

  void setContextGiayTo(
    String? tenGiayTo, {
    int? thanhPhanHoSoId,
    int? truongHopId,
  }) {
    if (tenGiayTo == null) {
      state = state.copyWith(clearGiayTo: true);
    } else {
      state = state.copyWith(
        tenGiayToContext: tenGiayTo,
        thanhPhanHoSoIdContext: thanhPhanHoSoId,
        truongHopIdContext: truongHopId,
      );
    }
  }

  Future<int?> _resolveProcedureId() async {
    final ma = state.maThuTucContext;
    if (ma == null || ma.isEmpty) return null;
    try {
      final detail =
          await _ref.read(procedureRepositoryProvider).getProcedureByMa(ma);
      return detail?.id;
    } catch (_) {
      return null;
    }
  }

  /// Server chỉ nhận nội dung câu hỏi, nên ngữ cảnh giấy tờ được ghép vào câu hỏi.
  String _composeQuestion(String question) {
    final paper = state.tenGiayToContext?.trim();
    if (paper == null || paper.isEmpty) return question;
    final text = 'Về giấy tờ "$paper": $question';
    return text.length <= 2000 ? text : question;
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isTyping) return;

    final userMessage = TinNhan(
      id: DateTime.now().millisecondsSinceEpoch,
      vaiTro: VaiTroTinNhan.user,
      noiDung: trimmed,
      nguonTrichDan: const [],
      taoLuc: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isTyping: true,
      clearError: true,
      clearFailedText: true,
    );

    try {
      final repo = _ref.read(conversationRepositoryProvider);

      if (_forceNewConversation) {
        _forceNewConversation = false;
        state = state.copyWith(
          clearConversationId: true,
          clearConversationCreatedAt: true,
          clearConversationTitle: true,
        );
      }

      var conversationId = state.conversationId;
      if (conversationId == null) {
        final procedureId = await _resolveProcedureId();
        final created = await repo.createConversation(procedureId: procedureId);
        conversationId = created.id;
        state = state.copyWith(
          conversationId: created.id,
          conversationCreatedAt: created.taoLuc,
        );
      }

      final exchange =
          await repo.sendMessage(conversationId, _composeQuestion(trimmed));

      // Thay tin nhắn tạm bằng bản đã lưu trên server (giữ nguyên chữ người dùng gõ).
      final messages = [...state.messages];
      final saved = exchange.question.copyWith(noiDung: trimmed);
      final index = messages.lastIndexWhere((m) => m.id == userMessage.id);
      if (index >= 0) {
        messages[index] = saved;
      } else {
        messages.add(saved);
      }
      messages.add(exchange.reply);

      state = state.copyWith(messages: messages, isTyping: false);
    } catch (e) {
      state = state.copyWith(
        isTyping: false,
        lastFailedText: trimmed,
        error: _errorText(e),
      );
    }
  }

  /// Nạp một cuộc trò chuyện của tài khoản từ server để chat tiếp vào cùng id.
  /// Trả về false nếu tải thất bại (lỗi nằm ở [ChatState.error]).
  Future<bool> loadConversation(ConversationSummary conversation) async {
    state = state.copyWith(isLoading: true, clearError: true, clearFailedText: true);
    try {
      final loaded = await _ref
          .read(conversationRepositoryProvider)
          .getMessages(conversation.id);
      _forceNewConversation = false;
      state = state.copyWith(
        isLoading: false,
        conversationId: conversation.id,
        conversationCreatedAt: conversation.taoLuc,
        conversationTitle: conversation.tieuDe,
        messages: [ApiConversationRepository.greeting(), ...loaded.messages],
        feedbacks: loaded.ratings,
        clearGiayTo: true,
        clearMaThuTuc: true,
        clearContextName: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _errorText(e));
      return false;
    }
  }

  void retryLastFailed() {
    final text = state.lastFailedText;
    if (text == null) return;

    // Bỏ tin nhắn tạm của lần gửi lỗi để không bị lặp.
    final messages = [...state.messages];
    if (messages.isNotEmpty &&
        messages.last.vaiTro == VaiTroTinNhan.user &&
        messages.last.noiDung == text) {
      messages.removeLast();
    }
    state = state.copyWith(
      messages: messages,
      clearFailedText: true,
      clearError: true,
    );
    sendMessage(text);
  }

  Future<void> toggleFeedback(int tinNhanId, bool isHelpful, {String? note}) async {
    final current = state.feedbacks[tinNhanId];
    if (current == isHelpful && (note == null || note.isEmpty)) {
      // Bấm lại nút đang chọn thì giữ nguyên, KHÔNG bỏ chọn được
      return;
    }

    final updatedMap = Map<int, bool?>.from(state.feedbacks);
    updatedMap[tinNhanId] = isHelpful;
    state = state.copyWith(feedbacks: updatedMap);

    // Lời chào ở máy (id < 0) hoặc cuộc chưa lưu thì không có gì để gửi lên server.
    final conversationId = state.conversationId;
    if (conversationId == null || tinNhanId <= 0) return;

    try {
      await _ref.read(conversationRepositoryProvider).rateMessage(
            conversationId,
            tinNhanId,
            isHelpful,
            notes: note,
          );
    } catch (_) {
      // Gửi đánh giá lỗi không chặn cuộc trò chuyện
    }
  }

  /// Bắt đầu cuộc trò chuyện mới. Cuộc cũ đã nằm sẵn trên server nên không cần lưu.
  Future<void> clearConversation() async {
    _forceNewConversation = false;
    state = state.copyWith(
      messages: [ApiConversationRepository.greeting()],
      clearConversationId: true,
      clearConversationCreatedAt: true,
      clearConversationTitle: true,
      feedbacks: {},
      clearError: true,
      clearFailedText: true,
    );
  }
}

final chatViewModelProvider =
    StateNotifierProvider.family<ChatViewModel, ChatState, String?>(
  (ref, initialMaThuTuc) {
    // Đổi tài khoản thì bỏ cuộc trò chuyện đang mở của người trước.
    ref.watch(authControllerProvider.select((s) => s.user?.id));
    return ChatViewModel(ref, initialMaThuTuc: initialMaThuTuc);
  },
);