import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dvc_guide_mobile/core/constants/app_constants.dart';
import 'package:dvc_guide_mobile/core/error/app_exception.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/assistant_metadata.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/chat_models.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/conversation_repository_provider.dart';
import 'package:dvc_guide_mobile/features/chat/presentation/viewmodels/chat_viewmodel.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';
import 'helpers/chat_api_fake.dart';

void main() {
  test(
    'HTTP adapter preserves canonical metadata on send, history and JSON storage',
    () async {
      final api = ChatApiFake();
      final conversation = await api.repository.createConversation();
      final exchange = await api.repository.sendMessage(
        conversation.id,
        'Cần giấy tờ gì?',
      );
      expect(exchange.reply.assistant!.procedures.single.id, 12);
      expect(
        exchange.reply.assistant!.procedures.single.agencyName,
        'Công an cấp Tỉnh',
      );
      expect(exchange.reply.assistant!.forms.single.name, 'Tờ khai');
      expect(exchange.reply.assistant!.answerScope, 'overview');
      final request = api.requests.last;
      expect(request.path, '/api/v1/conversations/c1/messages');
      expect(request.receiveTimeout, AppConstants.chatReceiveTimeout);
      expect(request.receiveTimeout!.inSeconds, greaterThan(900));
      final loaded = await api.repository.getMessages(conversation.id);
      expect(loaded.messages.map((m) => m.vaiTro), [
        VaiTroTinNhan.user,
        VaiTroTinNhan.assistant,
      ]);
      expect(loaded.messages.last.assistant!.procedures.single.code, 'B');
      final restored = TinNhan.fromJson(exchange.reply.toJson());
      expect(restored.assistant!.procedures.single.id, 12);
      expect(
        restored.assistant!.procedures.single.agencyName,
        'Công an cấp Tỉnh',
      );
      expect(
        restored.assistant!.forms.single.url,
        'https://example.test/form.pdf',
      );
    },
  );

  test(
    'metadata ignores unsafe URLs and invalid reference IDs, old messages remain readable',
    () {
      final parsed = AssistantMetadata.fromJson({
        ...metadata(),
        'procedures': [
          procedureRef(),
          {...procedureRef(), 'id': -1},
        ],
        'forms': [
          {'name': 'Unsafe', 'url': 'javascript:alert(1)'},
          {'ten': 'Mẫu cũ', 'url': 'https://example.test/old.pdf'},
        ],
      });
      expect(parsed.procedures.length, 1);
      final legacy = AssistantProcedure.tryParse({
        ...procedureRef(),
        'agencyName': null,
      });
      expect(legacy!.displayName, legacy.name);
      expect(parsed.forms.single.name, 'Mẫu cũ');
      final old = TinNhan.fromJson({
        'id': 1,
        'vai_tro': 'assistant',
        'noi_dung': 'Nội dung cũ',
        'tao_luc': '2026-12-06T10:00:00Z',
      });
      expect(old.assistant, isNull);
    },
  );

  test(
    'per-message selection sends database ID; long answer error and timeout remain distinguishable',
    () async {
      final api = ChatApiFake();
      final c = await api.repository.createConversation();
      await api.repository.sendMessage(
        c.id,
        'Cần giấy tờ gì?',
        procedureId: 12,
      );
      expect((api.requests.last.data as Map)['procedureId'], 12);
      api.failureStatus = 503;
      await expectLater(
        api.repository.sendMessage(c.id, 'Hỏi tiếp'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'reason',
            contains('vượt giới hạn'),
          ),
        ),
      );
      api.failureStatus = null;
      api.failureType = DioExceptionType.receiveTimeout;
      await expectLater(
        api.repository.sendMessage(c.id, 'Hỏi tiếp'),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.message,
            'reason',
            contains('lịch sử'),
          ),
        ),
      );
      api.failureType = null;
      api.failureStatus = 401;
      await expectLater(
        api.repository.sendMessage(c.id, 'Hỏi tiếp'),
        throwsA(isA<UnauthorizedException>()),
      );
    },
  );

  ProviderContainer container(ChatApiFake api, ChatTestProcedures procedures) =>
      ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(ChatTestAuth.new),
          conversationRepositoryProvider.overrideWith((ref) => api.repository),
          procedureRepositoryProvider.overrideWithValue(procedures),
        ],
      );

  test(
    'choice resends its original question in same conversation and restores selected context',
    () async {
      final api = ChatApiFake()..chooseFirst = true;
      final procedures = ChatTestProcedures();
      final c = container(api, procedures);
      addTearDown(c.dispose);
      final vm = c.read(chatViewModelProvider(null).notifier);
      await vm.sendMessage('Câu hỏi đầu');
      final choiceReply = c.read(chatViewModelProvider(null)).messages.last;
      await vm.sendMessage('Một câu hỏi khác');
      await vm.selectProcedure(
        choiceReply.id,
        choiceReply.assistant!.options.last,
      );
      final state = c.read(chatViewModelProvider(null));
      expect(api.conversations.length, 1);
      expect(state.conversationId, 'c1');
      expect(state.procedureIdContext, 12);
      expect(state.maThuTucContext, 'B');
      expect(state.contextProcedureName, contains('Công an cấp Tỉnh'));
      final posts = api.requests
          .where((r) => r.method == 'POST' && r.path.endsWith('/messages'))
          .toList();
      expect((posts.last.data as Map)['content'], 'Câu hỏi đầu');
      expect((posts.last.data as Map)['procedureId'], 12);
      expect(procedures.codeLookups, 0);
      await vm.sendMessage('Còn lệ phí?');
      expect(api.conversations.length, 1);
      final reloaded = container(api, procedures);
      addTearDown(reloaded.dispose);
      final vm2 = reloaded.read(chatViewModelProvider(null).notifier);
      expect(
        await vm2.loadConversation(
          await api.repository.getConversations().then((v) => v.single),
        ),
        isTrue,
      );
      expect(reloaded.read(chatViewModelProvider(null)).maThuTucContext, 'B');
      expect(
        reloaded.read(chatViewModelProvider(null)).contextProcedureName,
        contains('Công an cấp Tỉnh'),
      );
      expect(
        reloaded
            .read(chatViewModelProvider(null))
            .messages
            .last
            .assistant!
            .procedures
            .single
            .id,
        12,
      );
    },
  );

  test(
    'double send is blocked and failures retry the same selected procedure without duplicate local message',
    () async {
      final api = ChatApiFake()..sendGate = Completer<void>();
      final c = container(api, ChatTestProcedures());
      addTearDown(c.dispose);
      final vm = c.read(chatViewModelProvider(null).notifier);
      final first = vm.sendMessage('Câu hỏi');
      await Future<void>.delayed(Duration.zero);
      await vm.sendMessage('Câu hỏi lặp');
      api.sendGate!.complete();
      await first;
      api.sendGate = null;
      expect(
        api.requests
            .where((r) => r.method == 'POST' && r.path.endsWith('/messages'))
            .length,
        1,
      );
      api.failureStatus = 503;
      await vm.sendMessage(
        'Câu chọn',
        selectedProcedure: const AssistantProcedure(
          id: 12,
          code: 'B',
          name: 'Thủ tục B',
        ),
      );
      expect(c.read(chatViewModelProvider(null)).isTyping, isFalse);
      expect(c.read(chatViewModelProvider(null)).lastFailedText, 'Câu chọn');
      api.failureStatus = null;
      vm.retryLastFailed();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((api.requests.last.data as Map)['procedureId'], 12);
      expect(
        c
            .read(chatViewModelProvider(null))
            .messages
            .where(
              (m) => m.vaiTro == VaiTroTinNhan.user && m.noiDung == 'Câu chọn',
            )
            .length,
        1,
      );
    },
  );

  test(
    'switching context starts a clean conversation; unknown context never falls back to global query',
    () async {
      final api = ChatApiFake();
      final c = container(api, ChatTestProcedures());
      addTearDown(c.dispose);
      final vm = c.read(chatViewModelProvider(null).notifier);
      await vm.sendMessage('Câu cũ');
      await vm.setContextProcedure('A');
      await vm.sendMessage('Câu mới');
      expect(api.conversations.length, 2);
      expect(
        c
            .read(chatViewModelProvider(null))
            .messages
            .where((m) => m.noiDung == 'Câu cũ'),
        isEmpty,
      );
      expect(c.read(chatViewModelProvider(null)).conversationId, 'c2');
      final bad = c.read(chatViewModelProvider('MISSING').notifier);
      await Future<void>.delayed(Duration.zero);
      await bad.sendMessage('Hỏi thủ tục không có');
      expect(
        c.read(chatViewModelProvider('MISSING')).error,
        contains('Không tìm thấy'),
      );
      expect(api.conversations.length, 2);
    },
  );

  test(
    'changing account during a request cannot append old reply to new account state',
    () async {
      final api = ChatApiFake()..sendGate = Completer<void>();
      final c = container(api, ChatTestProcedures());
      addTearDown(c.dispose);
      final vm = c.read(chatViewModelProvider(null).notifier);
      final pending = vm.sendMessage('Tin của tài khoản cũ');
      await Future<void>.delayed(Duration.zero);
      (c.read(authControllerProvider.notifier) as ChatTestAuth).switchAccount();
      final reset = c.read(chatViewModelProvider(null));
      expect(
        reset.messages.where((m) => m.vaiTro == VaiTroTinNhan.user),
        isEmpty,
      );
      api.sendGate!.complete();
      await pending;
      expect(
        c
            .read(chatViewModelProvider(null))
            .messages
            .where((m) => m.vaiTro == VaiTroTinNhan.user),
        isEmpty,
      );
    },
  );

  test(
    'feedback uses saved server message IDs and same rating does not duplicate request',
    () async {
      final api = ChatApiFake();
      final c = container(api, ChatTestProcedures());
      addTearDown(c.dispose);
      final vm = c.read(chatViewModelProvider(null).notifier);
      await vm.sendMessage('Hỏi');
      final reply = c.read(chatViewModelProvider(null)).messages.last;
      await vm.toggleFeedback(reply.id, true);
      await vm.toggleFeedback(reply.id, false);
      await vm.toggleFeedback(reply.id, false);
      final ratings = api.requests.where((r) => r.method == 'PUT').toList();
      expect(ratings.length, 2);
      expect(
        ratings.last.path,
        '/api/v1/conversations/c1/messages/${reply.id}/rating',
      );
      expect((ratings.last.data as Map)['helpful'], false);
      expect(c.read(chatViewModelProvider(null)).feedbacks[reply.id], false);
    },
  );
}
