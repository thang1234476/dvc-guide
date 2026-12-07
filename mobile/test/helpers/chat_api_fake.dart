import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dvc_guide_mobile/features/auth/data/models/auth_user.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_state.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/api_conversation_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/models/procedure_models.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/mock_procedure_repository.dart';

class ChatTestAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUser(id: 'test-user', email: 'test@example.test'),
  );
  void switchAccount() => state = const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUser(id: 'other-user', email: 'other@example.test'),
  );
}

class ChatTestProcedures extends MockProcedureRepository {
  int codeLookups = 0;
  @override
  Future<ThuTucDetail?> getProcedureByMa(String maThuTuc) async {
    codeLookups++;
    if (maThuTuc == 'MISSING') return null;
    return ThuTucDetail(
      id: maThuTuc == 'A' ? 11 : 12,
      maThuTuc: maThuTuc,
      ten: 'Thủ tục $maThuTuc',
    );
  }

  @override
  Future<ThuTucDetail> getProcedureDetail(int id) async => ThuTucDetail(
    id: id,
    maThuTuc: id == 11 ? 'A' : 'B',
    ten: id == 11 ? 'Thủ tục A' : 'Thủ tục B',
    coQuanThucHienGoc: id == 11 ? 'Công an cấp Xã' : 'Công an cấp Tỉnh',
  );
}

Map<String, dynamic> procedureRef([int id = 12]) => {
  'id': id,
  'code': id == 11 ? 'A' : 'B',
  'name': id == 11 ? 'Thủ tục A' : 'Thủ tục B',
  'version': 2,
  'agencyName': id == 11 ? 'Công an cấp Xã' : 'Công an cấp Tỉnh',
  'detailUrl': '/api/v1/procedures/$id',
};
Map<String, dynamic> metadata({bool choice = false}) => {
  'state': choice ? 'need_choice' : 'answered',
  'flow': choice ? 'choose' : 'source_dossier_overview',
  'answerScope': 'overview',
  'detailsHint': 'Mở chi tiết để đọc đầy đủ.',
  'procedures': choice ? [] : [procedureRef()],
  'options': choice ? [procedureRef(11), procedureRef()] : [],
  'related': [],
  'forms': choice
      ? []
      : [
          {'name': 'Tờ khai', 'url': 'https://example.test/form.pdf'},
        ],
};
Map<String, dynamic> messageJson(
  int id,
  String role,
  String content, {
  bool choice = false,
}) => {
  'id': id,
  'role': role,
  'content': content,
  'answerStatus': role == 'assistant' ? (choice ? 'gate' : 'answered') : null,
  'sourceCodes': role == 'assistant' && !choice ? ['B'] : [],
  'assistant': role == 'assistant' ? metadata(choice: choice) : null,
  'createdAt': '2026-12-06T10:00:00Z',
};

class ChatApiFake implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final conversations = <String, Map<String, dynamic>>{};
  final rows = <String, List<Map<String, dynamic>>>{};
  int _nextMessage = 1;
  bool chooseFirst = false;
  int? failureStatus;
  DioExceptionType? failureType;
  Completer<void>? sendGate;
  bool _didChoose = false;
  final dio = Dio(BaseOptions(baseUrl: 'http://backend.test'));
  ChatApiFake() {
    dio.httpClientAdapter = this;
  }
  ApiConversationRepository get repository => ApiConversationRepository(dio);
  Map<String, dynamic> summary(String id) => {
    'id': id,
    'title': 'Hội thoại $id',
    'procedureId': conversations[id]?['procedureId'],
    'createdAt': '2026-12-06T10:00:00Z',
    'updatedAt': '2026-12-06T10:00:00Z',
    'messageCount': rows[id]?.length ?? 0,
  };
  ResponseBody response(Object? data, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(
          status < 400
              ? {'success': true, 'data': data}
              : {
                  'success': false,
                  'message':
                      'Câu trả lời chưa hoàn tất vì vượt giới hạn độ dài.',
                },
        ),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.path;
    final data = options.data is Map
        ? Map<String, dynamic>.from(options.data as Map)
        : <String, dynamic>{};
    if (path == '/api/v1/conversations') {
      if (options.method == 'POST') {
        final id = 'c${conversations.length + 1}';
        conversations[id] = data;
        rows[id] = [];
        return response(summary(id), 201);
      }
      return response({
        'items': conversations.keys.map(summary).toList(),
        'totalPages': 1,
      });
    }
    final id = path.split('/')[4];
    if (options.method == 'POST' && path.endsWith('/messages')) {
      if (sendGate != null) await sendGate!.future;
      if (failureType != null) {
        throw DioException(requestOptions: options, type: failureType!);
      }
      if (failureStatus != null) return response(null, failureStatus!);
      final choice = chooseFirst && !_didChoose && data['procedureId'] == null;
      _didChoose = true;
      final q = messageJson(_nextMessage++, 'user', data['content'] as String);
      final reply = messageJson(
        _nextMessage++,
        'assistant',
        choice ? 'Chọn thủ tục phù hợp.' : 'Các giấy tờ theo nguồn.',
        choice: choice,
      );
      rows[id]!.addAll([q, reply]);
      if (data['procedureId'] != null) {
        conversations[id]!['procedureId'] = data['procedureId'];
      }
      return response({'question': q, 'reply': reply}, 201);
    }
    if (options.method == 'GET' && path.endsWith('/messages')) {
      return response({'items': rows[id]!.reversed.toList(), 'totalPages': 1});
    }
    if (options.method == 'PUT' && path.endsWith('/rating')) {
      return response({'helpful': data['helpful']});
    }
    return response(null, 404);
  }

  @override
  void close({bool force = false}) {}
}
