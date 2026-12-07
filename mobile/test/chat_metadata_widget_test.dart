import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:dvc_guide_mobile/core/constants/app_strings.dart';
import 'package:dvc_guide_mobile/core/services/url_launcher_service.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/assistant_metadata.dart';
import 'package:dvc_guide_mobile/features/chat/data/models/chat_models.dart';
import 'package:dvc_guide_mobile/features/chat/data/repositories/conversation_repository_provider.dart';
import 'package:dvc_guide_mobile/features/chat/presentation/screens/chat_screen.dart';
import 'package:dvc_guide_mobile/features/chat/presentation/widgets/chat_message_item.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';
import 'helpers/chat_api_fake.dart';

TinNhan reply(
  AssistantMetadata data, {
  TrangThaiTraLoi status = TrangThaiTraLoi.answered,
}) => TinNhan(
  id: 2,
  vaiTro: VaiTroTinNhan.assistant,
  noiDung: 'Nội dung thực tế từ backend.',
  nguonTrichDan: const ['B'],
  trangThaiTraLoi: status,
  assistant: data,
  taoLuc: DateTime(2026, 12, 6),
);
Widget bubble(
  AssistantMetadata data, {
  bool busy = false,
  ValueChanged<AssistantProcedure>? onSelect,
}) => Scaffold(
  body: SingleChildScrollView(
    child: ChatMessageItem(
      message: reply(data),
      feedbackValue: null,
      onToggleFeedback: (_, {note}) {},
      isSending: busy,
      onSelectProcedure: onSelect,
    ),
  ),
);

void main() {
  testWidgets(
    'three identical titles show distinct agencies on a phone width',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final agencies = [
        'Công an cấp Xã',
        'Công an cấp Tỉnh',
        'Cục Cảnh sát quản lý hành chính về trật tự xã hội',
      ];
      final selected = <int>[];
      final data = AssistantMetadata(
        state: 'need_choice',
        options: List.generate(
          3,
          (i) => AssistantProcedure(
            id: i + 20,
            code: 'CC-${i + 1}',
            name: 'Cấp, cấp đổi, cấp lại thẻ căn cước',
            agencyName: agencies[i],
          ),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: bubble(data, onSelect: (p) => selected.add(p.id)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < agencies.length; i++) {
        final option = find.byKey(ValueKey('procedure-choice-${i + 20}'));
        expect(
          find.descendant(
            of: option,
            matching: find.text('Cơ quan thực hiện: ${agencies[i]}'),
          ),
          findsOneWidget,
        );
        await tester.ensureVisible(option);
        await tester.tap(option);
      }
      expect(selected, [20, 21, 22]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('canonical source opens DB ID without looking up its code', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final procedures = ChatTestProcedures();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, state) => bubble(AssistantMetadata.fromJson(metadata())),
        ),
        GoRoute(
          path: '/procedures/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Chi tiết ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [procedureRepositoryProvider.overrideWithValue(procedures)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Thủ tục B'), findsOneWidget);
    expect(find.text('Cơ quan thực hiện: Công an cấp Tỉnh'), findsOneWidget);
    expect(procedures.codeLookups, 0);
    expect(find.textContaining('Bản tóm tắt'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('procedure-detail-12')));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết 12'), findsOneWidget);
    expect(procedures.codeLookups, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'need_choice shows actual reply and disables selection while sending',
    (tester) async {
      final choices = <int>[];
      Widget app(bool busy) => ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChatMessageItem(
                message: reply(
                  AssistantMetadata.fromJson(metadata(choice: true)),
                  status: TrangThaiTraLoi.gate,
                ),
                isSending: busy,
                onSelectProcedure: (p) => choices.add(p.id),
                feedbackValue: null,
                onToggleFeedback: (_, {note}) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(false));
      await tester.pumpAndSettle();
      expect(find.text('Nội dung thực tế từ backend.'), findsOneWidget);
      expect(find.text('Cơ quan thực hiện: Công an cấp Xã'), findsOneWidget);
      expect(find.text('Cơ quan thực hiện: Công an cấp Tỉnh'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('procedure-choice-12')));
      expect(choices, [12]);
      await tester.pumpWidget(app(true));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('procedure-choice-12')),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'retired source metadata suppresses old code lookup and detail buttons',
    (tester) async {
      final procedures = ChatTestProcedures();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            procedureRepositoryProvider.overrideWithValue(procedures),
          ],
          child: MaterialApp(
            home: bubble(const AssistantMetadata(state: 'answered')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('không còn khả dụng'), findsOneWidget);
      expect(find.text('Xem chi tiết'), findsNothing);
      expect(procedures.codeLookups, 0);
    },
  );

  testWidgets('API form is opened using URL launcher', (tester) async {
    final launcher = FakeUrlLauncherService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [urlLauncherServiceProvider.overrideWithValue(launcher)],
        child: MaterialApp(
          home: bubble(AssistantMetadata.fromJson(metadata())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tờ khai'));
    await tester.tap(find.text('Tờ khai'));
    await tester.pumpAndSettle();
    expect(
      launcher.openedUris.single.toString(),
      'https://example.test/form.pdf',
    );
  });

  testWidgets(
    'screen waits, chooses a source in the same conversation and shows source cards',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = ChatApiFake()
        ..chooseFirst = true
        ..sendGate = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(ChatTestAuth.new),
            conversationRepositoryProvider.overrideWith(
              (ref) => api.repository,
            ),
            procedureRepositoryProvider.overrideWithValue(ChatTestProcedures()),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Cần giấy tờ gì?');
      await tester.pump();
      await tester.tap(find.byTooltip(AppStrings.sendAction));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Đang tìm nguồn'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('chat_history_button')),
            )
            .onPressed,
        isNull,
      );
      api.sendGate!.complete();
      api.sendGate = null;
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('procedure-choice-12')),
      );
      await tester.tap(find.byKey(const ValueKey('procedure-choice-12')));
      await tester.pumpAndSettle();
      expect(api.conversations.length, 1);
      final post = api.requests.lastWhere(
        (r) => r.method == 'POST' && r.path.endsWith('/messages'),
      );
      expect((post.data as Map)['procedureId'], 12);
      expect(find.byKey(const ValueKey('procedure-detail-12')), findsOneWidget);
      expect(find.textContaining('Đang tìm nguồn'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
