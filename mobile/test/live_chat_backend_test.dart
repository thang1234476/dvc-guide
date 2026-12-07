import 'dart:io';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dvc_guide_mobile/core/network/interceptors/auth_interceptor.dart';
import 'package:dvc_guide_mobile/core/network/interceptors/error_interceptor.dart';
import 'package:dvc_guide_mobile/features/auth/data/datasources/token_storage.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/api_conversation_repository.dart';

class _TokenStorage implements TokenStorage {
  String? token;
  @override
  Future<void> saveToken(String v) async {
    token = v;
  }

  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> deleteToken() async {
    token = null;
  }

  @override
  Future<void> saveUserInfo({
    required String id,
    required String email,
  }) async {}
  @override
  Future<({String id, String email})?> readUserInfo() async => null;
  @override
  Future<void> deleteUserInfo() async {}
  @override
  Future<void> clear() async {
    token = null;
  }
}

void main() {
  final url = Platform.environment['DVC_CHAT_SMOKE_URL'];
  test(
    'mobile HTTP client -> Spring/H2 -> live RAG -> selection, followup, detail and history',
    () async {
      final base = Uri.parse(url!);
      expect(base.host, '127.0.0.1');
      expect(base.port, 18080);
      final storage = _TokenStorage();
      final dio = Dio(
        BaseOptions(
          baseUrl: url,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      dio.interceptors.addAll([
        AuthInterceptor(tokenStorage: storage),
        ErrorInterceptor(),
      ]);
      final repo = ApiConversationRepository(dio);
      final checks = <String>[];
      final started = DateTime.now();
      try {
        final registered = await dio.post(
          '/api/v1/auth/register',
          data: {
            'email':
                'mobile-smoke-${DateTime.now().microsecondsSinceEpoch}@example.test',
            'password': 'mobile-smoke-test-password',
            'displayName': 'Mobile integration test',
          },
        );
        await storage.saveToken(
          registered.data['data']['session']['token'] as String,
        );
        checks.add('Register temporary H2 user and send Bearer token');
        final conversation = await repo.createConversation();
        final first = await repo.sendMessage(
          conversation.id,
          'Cần giấy tờ gì cho 1.000894 hoặc 1.116788?',
        );
        expect(first.reply.assistant!.state, 'need_choice');
        expect(first.reply.assistant!.options.length, 2);
        checks.add(
          'Receive canonical choices from real RAG without generation',
        );
        final selected = first.reply.assistant!.options.singleWhere(
          (p) => p.code == '1.000894',
        );
        final chosen = await repo.sendMessage(
          conversation.id,
          'Tôi muốn đăng ký kết hôn thì cần những gì?',
          procedureId: selected.id,
        );
        expect(chosen.reply.assistant!.procedures.single.id, selected.id);
        expect(chosen.reply.assistant!.procedures.single.code, '1.000894');
        expect(chosen.reply.assistant!.answerScope, 'overview');
        checks.add(
          'Select database ID in same conversation and receive dossier overview',
        );
        final followup = await repo.sendMessage(
          conversation.id,
          'Còn giấy tờ tùy thân thì sao?',
        );
        expect(followup.reply.assistant!.flow, 'source_identity');
        expect(followup.reply.nguonTrichDan, ['1.000894']);
        checks.add('Followup preserves selected procedure');
        final detail = await dio.get('/api/v1/procedures/${selected.id}');
        expect(detail.data['data']['procedure']['id'], selected.id);
        expect(detail.data['data']['documents'], isNotEmpty);
        checks.add('Full database procedure detail matches source ID');
        await repo.rateMessage(conversation.id, followup.reply.id, true);
        final history = await repo.getMessages(conversation.id);
        expect(history.messages.length, 6);
        expect(history.ratings[followup.reply.id], true);
        expect(
          history.messages.last.assistant!.procedures.single.id,
          selected.id,
        );
        final summaries = await repo.getConversations();
        expect(summaries.single.id, conversation.id);
        expect(summaries.single.thuTucId, selected.id);
        checks.add('History, rating and selected context survive reload');
        final result = Platform.environment['DVC_CHAT_SMOKE_RESULT'];
        if (result != null) {
          File(result).writeAsStringSync(
            jsonEncode({
              'passed': true,
              'checks': checks,
              'elapsed_ms': DateTime.now().difference(started).inMilliseconds,
              'conversation_id': conversation.id,
              'selected_id': selected.id,
              'source_code': selected.code,
            }),
          );
        }
      } finally {
        if (storage.token != null) await dio.delete('/api/v1/users/me');
        dio.close();
      }
    },
    skip: url == null,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
