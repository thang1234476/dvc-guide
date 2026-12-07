import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/chat_models.dart';
import '../../data/models/assistant_metadata.dart';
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
  final int? procedureIdContext;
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
    this.procedureIdContext,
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
    int? procedureIdContext,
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
      procedureIdContext: clearMaThuTuc
          ? null
          : (procedureIdContext ?? this.procedureIdContext),
      maThuTucContext: clearMaThuTuc
          ? null
          : (maThuTucContext ?? this.maThuTucContext),
      contextProcedureName: clearContextName
          ? null
          : (contextProcedureName ?? this.contextProcedureName),
      tenGiayToContext: clearGiayTo
          ? null
          : (tenGiayToContext ?? this.tenGiayToContext),
      thanhPhanHoSoIdContext: clearGiayTo
          ? null
          : (thanhPhanHoSoIdContext ?? this.thanhPhanHoSoIdContext),
      truongHopIdContext: clearGiayTo
          ? null
          : (truongHopIdContext ?? this.truongHopIdContext),
      feedbacks: feedbacks ?? this.feedbacks,
      lastFailedText: clearFailedText
          ? null
          : (lastFailedText ?? this.lastFailedText),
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
  AssistantProcedure? _failedSelection;

  ChatViewModel(this._ref, {String? initialMaThuTuc})
    : super(const ChatState(isLoading: true)) {
    init(initialMaThuTuc);
  }

  String _errorText(Object e) {
    if (e is AppException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  String _contextName(String name, String? agency) =>
      agency == null || agency.trim().isEmpty
      ? name
      : '$name — ${agency.trim()}';

  Future<void> init(String? initialMaThuTuc) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      String? procedureName;
      int? procedureId;
      if (initialMaThuTuc != null && initialMaThuTuc.isNotEmpty) {
        final procedureRepo = _ref.read(procedureRepositoryProvider);
        final proc = await procedureRepo.getProcedureByMa(initialMaThuTuc);
        if (proc == null) {
          throw const ApiException(
            message: 'Không tìm thấy thủ tục đang áp dụng.',
            statusCode: 404,
          );
        }
        procedureName = _contextName(proc.ten, proc.coQuanThucHienGoc);
        procedureId = proc.id;
      }

      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        messages: [ApiConversationRepository.greeting()],
        procedureIdContext: procedureId,
        maThuTucContext: initialMaThuTuc,
        contextProcedureName: procedureName,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        maThuTucContext: initialMaThuTuc,
        messages: [ApiConversationRepository.greeting()],
        error: _errorText(e),
      );
    }
  }

  Future<void> setContextProcedure(String? maThuTuc) async {
    if (state.isTyping || maThuTuc == state.maThuTucContext) return;
    try {
      if (maThuTuc == null) {
        if (state.conversationId != null) _forceNewConversation = true;
        state = state.copyWith(
          clearMaThuTuc: true,
          clearContextName: true,
          clearGiayTo: true,
        );
        return;
      }
      final proc = await _ref
          .read(procedureRepositoryProvider)
          .getProcedureByMa(maThuTuc);
      if (!mounted) return;
      if (proc == null) {
        throw const ApiException(
          message: 'Không tìm thấy thủ tục đang áp dụng.',
          statusCode: 404,
        );
      }
      if (state.conversationId != null) _forceNewConversation = true;
      state = state.copyWith(
        maThuTucContext: maThuTuc,
        procedureIdContext: proc.id,
        contextProcedureName: _contextName(proc.ten, proc.coQuanThucHienGoc),
        clearError: true,
      );
    } catch (e) {
      if (mounted) state = state.copyWith(error: _errorText(e));
    }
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
    if (state.procedureIdContext != null) return state.procedureIdContext;
    final ma = state.maThuTucContext;
    if (ma == null || ma.isEmpty) return null;
    final detail = await _ref
        .read(procedureRepositoryProvider)
        .getProcedureByMa(ma);
    if (detail == null) {
      throw const ApiException(
        message: 'Không tìm thấy thủ tục đang áp dụng. Hãy chọn lại thủ tục.',
        statusCode: 404,
      );
    }
    return detail.id;
  }

  Future<void> selectProcedure(int replyId, AssistantProcedure selected) async {
    if (state.isTyping || state.isLoading) return;
    final index = state.messages.indexWhere((m) => m.id == replyId);
    if (index < 0 ||
        !(state.messages[index].assistant?.options.any(
              (p) => p.id == selected.id,
            ) ??
            false)) {
      return;
    }
    for (var i = index - 1; i >= 0; i--) {
      if (state.messages[i].vaiTro == VaiTroTinNhan.user) {
        await sendMessage(
          state.messages[i].noiDung,
          selectedProcedure: selected,
        );
        return;
      }
    }
  }

  /// Server chỉ nhận nội dung câu hỏi, nên ngữ cảnh giấy tờ được ghép vào câu hỏi.
  String _composeQuestion(String question) {
    final paper = state.tenGiayToContext?.trim();
    if (paper == null || paper.isEmpty) return question;
    final text = 'Về giấy tờ "$paper": $question';
    return text.length <= 2000 ? text : question;
  }

  Future<void> sendMessage(
    String text, {
    AssistantProcedure? selectedProcedure,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isTyping || state.isLoading) return;
    if (trimmed.length > 2000) {
      state = state.copyWith(
        error: 'Câu hỏi tối đa 2.000 ký tự. Bạn tách thành các câu ngắn hơn.',
      );
      return;
    }
    if (_forceNewConversation) {
      _forceNewConversation = false;
      state = state.copyWith(
        messages: [ApiConversationRepository.greeting()],
        feedbacks: {},
        clearConversationId: true,
        clearConversationCreatedAt: true,
        clearConversationTitle: true,
      );
    }
    _failedSelection = selectedProcedure;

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

      var conversationId = state.conversationId;
      if (conversationId == null) {
        final procedureId =
            selectedProcedure?.id ?? await _resolveProcedureId();
        if (!mounted) return;
        final created = await repo.createConversation(procedureId: procedureId);
        if (!mounted) return;
        conversationId = created.id;
        state = state.copyWith(
          conversationId: created.id,
          conversationCreatedAt: created.taoLuc,
        );
      }

      final exchange = await repo.sendMessage(
        conversationId,
        _composeQuestion(trimmed),
        procedureId: selectedProcedure?.id,
      );
      if (!mounted) return;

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

      _failedSelection = null;
      state = state.copyWith(
        messages: messages,
        isTyping: false,
        procedureIdContext: selectedProcedure?.id,
        maThuTucContext: selectedProcedure?.code,
        contextProcedureName: selectedProcedure?.displayName,
      );
    } catch (e) {
      if (!mounted) return;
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
    if (state.isTyping) return false;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearFailedText: true,
    );
    try {
      final loaded = await _ref
          .read(conversationRepositoryProvider)
          .getMessages(conversation.id);
      if (!mounted) return false;
      int? procedureId;
      String? procedureCode, procedureName;
      if (conversation.thuTucId != null) {
        try {
          final detail = await _ref
              .read(procedureRepositoryProvider)
              .getProcedureDetail(conversation.thuTucId!);
          procedureId = detail.id;
          procedureCode = detail.maThuTuc;
          procedureName = _contextName(detail.ten, detail.coQuanThucHienGoc);
        } catch (_) {
          /* Keep historical messages readable when the source has been retired. */
        }
      }
      if (!mounted) return false;
      _forceNewConversation = false;
      _failedSelection = null;
      state = state.copyWith(clearMaThuTuc: true, clearContextName: true);
      state = state.copyWith(
        isLoading: false,
        conversationId: conversation.id,
        conversationCreatedAt: conversation.taoLuc,
        conversationTitle: conversation.tieuDe,
        messages: [ApiConversationRepository.greeting(), ...loaded.messages],
        feedbacks: loaded.ratings,
        clearGiayTo: true,
        procedureIdContext: procedureId,
        maThuTucContext: procedureCode,
        contextProcedureName: procedureName,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isLoading: false, error: _errorText(e));
      return false;
    }
  }

  void retryLastFailed() {
    final text = state.lastFailedText;
    if (text == null || state.isTyping || state.isLoading) return;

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
    sendMessage(text, selectedProcedure: _failedSelection);
  }

  Future<void> toggleFeedback(
    int tinNhanId,
    bool isHelpful, {
    String? note,
  }) async {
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
      await _ref
          .read(conversationRepositoryProvider)
          .rateMessage(conversationId, tinNhanId, isHelpful, notes: note);
    } catch (_) {
      // Gửi đánh giá lỗi không chặn cuộc trò chuyện
    }
  }

  /// Bắt đầu cuộc trò chuyện mới. Cuộc cũ đã nằm sẵn trên server nên không cần lưu.
  Future<void> clearConversation() async {
    if (state.isTyping) return;
    _forceNewConversation = false;
    _failedSelection = null;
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
    StateNotifierProvider.family<ChatViewModel, ChatState, String?>((
      ref,
      initialMaThuTuc,
    ) {
      // Đổi tài khoản thì bỏ cuộc trò chuyện đang mở của người trước.
      ref.watch(authControllerProvider.select((s) => s.user?.id));
      return ChatViewModel(ref, initialMaThuTuc: initialMaThuTuc);
    });
