import 'package:dio/dio.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../shared/enums/procedure_enums.dart';
import '../models/chat_models.dart';
import '../models/conversation_summary.dart';
import '../models/assistant_metadata.dart';

/// Kết quả tải lại một cuộc trò chuyện: tin nhắn theo thứ tự cũ -> mới
/// và đánh giá (hữu ích / không) của từng câu trả lời.
class LoadedConversation {
  const LoadedConversation({required this.messages, required this.ratings});
  final List<TinNhan> messages;
  final Map<int, bool?> ratings;
}

class ChatExchange {
  const ChatExchange({required this.question, required this.reply});
  final TinNhan question;
  final TinNhan reply;
}

/// Lịch sử chat lưu trên server theo tài khoản.
///  - Danh sách:  GET    /api/v1/conversations
///  - Tạo:        POST   /api/v1/conversations            {procedureId?}
///  - Tin nhắn:   GET    /api/v1/conversations/{id}/messages
///  - Gửi câu hỏi: POST  /api/v1/conversations/{id}/messages {content, procedureId?}
///  - Đánh giá:   PUT    /api/v1/conversations/{id}/messages/{mid}/rating
///  - Xóa:        DELETE /api/v1/conversations/{id}  |  DELETE /api/v1/conversations
class ApiConversationRepository {
  ApiConversationRepository(this._dio);

  final Dio _dio;

  static const _base = '/api/v1/conversations';
  static const _maxListPages = 5;
  static const _maxMessagePages = 10;

  /// Lời chào hiển thị đầu mỗi cuộc trò chuyện (chỉ ở máy, không lưu server).
  static TinNhan greeting() => TinNhan(
    id: -1,
    vaiTro: VaiTroTinNhan.assistant,
    noiDung:
        'Xin chào! Tôi là Trợ lý số hướng dẫn thủ tục hành chính công. Bạn có thể hỏi tôi về hồ sơ, điều kiện, lệ phí và quy trình thực hiện các thủ tục hành chính.',
    trangThaiTraLoi: TrangThaiTraLoi.answered,
    taoLuc: DateTime.now(),
  );

  Future<List<ConversationSummary>> getConversations() => _run(() async {
    final all = <ConversationSummary>[];
    var page = 0;
    var totalPages = 1;
    while (page < totalPages && page < _maxListPages) {
      final res = await _dio.get(
        _base,
        queryParameters: {'page': page, 'size': 100},
      );
      final data = _data(res);
      totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
      for (final item in (data['items'] as List? ?? const [])) {
        all.add(ConversationSummary.fromJson(item as Map<String, dynamic>));
      }
      page++;
    }
    // Bỏ cuộc rỗng (đã tạo nhưng gửi câu đầu tiên thất bại).
    return all.where((c) => c.soTinNhan != 0).toList();
  });

  Future<ConversationSummary> createConversation({int? procedureId}) =>
      _run(() async {
        final res = await _dio.post(_base, data: {'procedureId': ?procedureId});
        return ConversationSummary.fromJson(_data(res));
      });

  Future<LoadedConversation> getMessages(String conversationId) =>
      _run(() async {
        final rows = <Map<String, dynamic>>[];
        var page = 0;
        var totalPages = 1;
        while (page < totalPages && page < _maxMessagePages) {
          final res = await _dio.get(
            '$_base/$conversationId/messages',
            queryParameters: {'page': page, 'size': 100},
          );
          final data = _data(res);
          totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
          for (final item in (data['items'] as List? ?? const [])) {
            rows.add(item as Map<String, dynamic>);
          }
          page++;
        }
        // Server trả mới -> cũ; đảo lại thành cũ -> mới.
        final chronological = rows.reversed.toList();
        final messages = <TinNhan>[];
        final ratings = <int, bool?>{};
        for (final row in chronological) {
          final msg = _message(row);
          messages.add(msg);
          final rating = row['rating'];
          if (rating is Map<String, dynamic> && rating['helpful'] is bool) {
            ratings[msg.id] = rating['helpful'] as bool;
          }
        }
        return LoadedConversation(messages: messages, ratings: ratings);
      });

  Future<ChatExchange> sendMessage(
    String conversationId,
    String content, {
    int? procedureId,
  }) => _run(() async {
    final res = await _dio.post(
      '$_base/$conversationId/messages',
      data: {'content': content, 'procedureId': ?procedureId},
      // Trợ lý AI có thể trả lời chậm hơn các API thường.
      options: Options(receiveTimeout: AppConstants.chatReceiveTimeout),
    );
    final data = _data(res);
    return ChatExchange(
      question: _message(data['question'] as Map<String, dynamic>),
      reply: _message(data['reply'] as Map<String, dynamic>),
    );
  });

  Future<void> rateMessage(
    String conversationId,
    int messageId,
    bool helpful, {
    String? notes,
  }) => _run(() async {
    await _dio.put(
      '$_base/$conversationId/messages/$messageId/rating',
      data: {
        'helpful': helpful,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
  });

  Future<void> deleteConversation(String conversationId) => _run(() async {
    await _dio.delete('$_base/$conversationId');
  });

  Future<void> deleteAll() => _run(() async {
    await _dio.delete(_base);
  });

  // ── Helpers ────────────────────────────────────────────────────────────────

  Map<String, dynamic> _data(Response<dynamic> res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

  TinNhan _message(Map<String, dynamic> json) {
    return TinNhan(
      id: (json['id'] as num).toInt(),
      vaiTro: VaiTroTinNhan.fromJson(json['role'] as String),
      noiDung: (json['content'] as String?) ?? '',
      nguonTrichDan: ((json['sourceCodes'] as List?) ?? const [])
          .whereType<String>()
          .toList(),
      trangThaiTraLoi: _status(json['answerStatus']),
      assistant: json['assistant'] is Map<String, dynamic>
          ? AssistantMetadata.fromJson(
              json['assistant'] as Map<String, dynamic>,
            )
          : null,
      taoLuc: parseServerDate(json['createdAt']),
    );
  }

  TrangThaiTraLoi? _status(Object? value) {
    if (value is! String) return null;
    try {
      return TrangThaiTraLoi.fromJson(value);
    } catch (_) {
      return null;
    }
  }

  Future<T> _run<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout) {
        throw NetworkException(
          message:
              'Chưa nhận được câu trả lời trong thời gian chờ. Bạn mở lại lịch sử để kiểm tra kết quả trước khi gửi lại.',
          originalError: e,
        );
      }
      final inner = e.error;
      if (inner is AppException) throw inner;
      if (e.response?.statusCode == 401) {
        throw UnauthorizedException(
          message: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          originalError: e,
        );
      }
      final body = e.response?.data;
      if (body is Map && body['message'] is String) {
        throw ApiException(
          message: body['message'] as String,
          statusCode: e.response?.statusCode ?? 0,
          originalError: e,
        );
      }
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        throw NetworkException(
          message:
              'Không kết nối được backend. Kiểm tra mạng và địa chỉ API của ứng dụng.',
          originalError: e,
        );
      }
      throw UnexpectedException(
        message: 'Chưa nhận được phản hồi hợp lệ. Vui lòng thử lại sau.',
        originalError: e,
      );
    }
  }
}
