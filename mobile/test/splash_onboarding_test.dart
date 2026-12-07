import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dvc_guide_mobile/app/app.dart';
import 'package:dvc_guide_mobile/app/router/app_router.dart';
import 'package:dvc_guide_mobile/core/constants/app_constants.dart';
import 'package:dvc_guide_mobile/core/constants/app_strings.dart';
import 'package:dvc_guide_mobile/core/providers/shared_preferences_provider.dart';
import 'package:dvc_guide_mobile/core/routing/entry_route_resolver.dart';
import 'package:dvc_guide_mobile/features/auth/data/datasources/token_storage.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/auth_repository_provider.dart';
import 'package:dvc_guide_mobile/features/auth/data/repositories/mock_auth_repository.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_state.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/auth_controller.dart';
import 'package:dvc_guide_mobile/features/auth/presentation/viewmodels/token_storage_provider.dart';
import 'package:dvc_guide_mobile/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/services/fake_reminder_service.dart';
import 'package:dvc_guide_mobile/features/my_cases/presentation/viewmodels/reminder_coordinator.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/mock_my_cases_repository.dart';
import 'package:dvc_guide_mobile/features/my_cases/data/repositories/my_cases_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/mock_procedure_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/procedure_repository_provider.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/fake_favorites_repository.dart';
import 'package:dvc_guide_mobile/features/procedure/data/repositories/favorites_repository_provider.dart';

Widget _buildApp(SharedPreferences prefs, {FakeTokenStorage? fakeStorage}) {
  final storage = fakeStorage ?? FakeTokenStorage();
  final repo = MockAuthRepository(tokenStorage: storage);
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repo),
      procedureRepositoryProvider.overrideWithValue(MockProcedureRepository()),
      myCasesRepositoryProvider.overrideWithValue(MockMyCasesRepository()),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      reminderServiceProvider.overrideWithValue(FakeReminderService()),
    ],
    child: const DvcGuideApp(),
  );
}

void main() {
  group('resolveEntryRoute unit tests', () {
    test('1. !onboardingSeen -> /onboarding always', () {
      expect(
        resolveEntryRoute(
          onboardingSeen: false,
          authGateSeen: false,
          status: AuthStatus.guest,
        ),
        AppRoutes.onboarding,
      );
      expect(
        resolveEntryRoute(
          onboardingSeen: false,
          authGateSeen: true,
          status: AuthStatus.authenticated,
        ),
        AppRoutes.onboarding,
      );
      expect(
        resolveEntryRoute(
          onboardingSeen: false,
          authGateSeen: false,
          status: AuthStatus.guest,
          showLoginGateEveryLaunch: true,
        ),
        AppRoutes.onboarding,
      );
    });

    test('2. status == authenticated -> / (Trang chu)', () {
      expect(
        resolveEntryRoute(
          onboardingSeen: true,
          authGateSeen: false,
          status: AuthStatus.authenticated,
        ),
        AppRoutes.home,
      );
      expect(
        resolveEntryRoute(
          onboardingSeen: true,
          authGateSeen: true,
          status: AuthStatus.authenticated,
        ),
        AppRoutes.home,
      );
      expect(
        resolveEntryRoute(
          onboardingSeen: true,
          authGateSeen: false,
          status: AuthStatus.authenticated,
          showLoginGateEveryLaunch: true,
        ),
        AppRoutes.home,
      );
    });

    test('3. !authGateSeen -> /login', () {
      expect(
        resolveEntryRoute(
          onboardingSeen: true,
          authGateSeen: false,
          status: AuthStatus.guest,
          showLoginGateEveryLaunch: false,
        ),
        AppRoutes.login,
      );
    });

    test(
      '3b. showLoginGateEveryLaunch == true -> /login even if authGateSeen == true',
      () {
        expect(
          resolveEntryRoute(
            onboardingSeen: true,
            authGateSeen: true,
            status: AuthStatus.guest,
            showLoginGateEveryLaunch: true,
          ),
          AppRoutes.login,
        );
      },
    );

    test('4. old authGateSeen flag cannot bypass mandatory login', () {
      expect(
        resolveEntryRoute(
          onboardingSeen: true,
          authGateSeen: true,
          status: AuthStatus.guest,
          showLoginGateEveryLaunch: false,
        ),
        AppRoutes.login,
      );
    });
  });

  group('Splash → destination', () {
    testWidgets('first launch: navigates to onboarding', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(_buildApp(prefs));
      // After splash delay
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();

      // Should show onboarding page 1 title
      expect(find.text('Tra cứu thủ tục'), findsOneWidget);
    });

    testWidgets(
      'onboarding seen, but auth gate not seen (guest): navigates to login',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({kOnboardingSeenKey: true});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(_buildApp(prefs));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump();

        // Should navigate to login screen
        expect(
          find.byKey(const ValueKey('login_submit_button')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.continueAsGuest), findsNothing);
      },
    );

    testWidgets('old auth gate flag without session still navigates to login', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        kOnboardingSeenKey: true,
        AppConstants.kAuthGateSeenKey: true,
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(_buildApp(prefs));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // dọn timer Trang chủ

      // An old preference is not an authenticated session.
      expect(find.text('Tra cứu thủ tục'), findsNothing);
      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      expect(find.text(AppStrings.navHome), findsNothing);
    });

    testWidgets(
      'returning authenticated user (session restored): navigates to home',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({kOnboardingSeenKey: true});
        final prefs = await SharedPreferences.getInstance();

        final fakeStorage = FakeTokenStorage();
        await fakeStorage.saveToken('mock_jwt_token_demo-user-uuid-1234-5678');
        await fakeStorage.saveUserInfo(
          id: 'demo-user-uuid-1234-5678',
          email: 'demo@dvcguide.vn',
        );

        await tester.pumpWidget(_buildApp(prefs, fakeStorage: fakeStorage));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1)); // dọn timer Trang chủ

        expect(find.text(AppStrings.navHome), findsOneWidget);
      },
    );
  });

  group('Onboarding screen', () {
    Future<void> pumpOnboarding(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_buildApp(prefs));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
    }

    testWidgets('shows 3 pages', (tester) async {
      await pumpOnboarding(tester);

      expect(find.text('Tra cứu thủ tục'), findsOneWidget);

      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      expect(find.text('Hỏi trợ lý AI'), findsOneWidget);

      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      expect(find.text('Theo dõi hồ sơ'), findsOneWidget);
    });

    testWidgets('last page shows "Bắt đầu" button', (tester) async {
      await pumpOnboarding(tester);

      // Navigate to last page
      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.onboardingStart), findsOneWidget);
      expect(find.text(AppStrings.onboardingNext), findsNothing);
    });

    testWidgets('"Bỏ qua" writes seen flag and goes to login gate', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_buildApp(prefs));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle(); // đợi hiệu ứng chuyển trang xong

      await tester.tap(find.text(AppStrings.onboardingSkip));
      await tester.pumpAndSettle();

      expect(prefs.getBool(kOnboardingSeenKey), isTrue);
      // Mới qua onboarding chưa đăng nhập -> ra màn đăng nhập thay vì Trang chủ
      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      expect(find.text(AppStrings.continueAsGuest), findsNothing);
    });

    testWidgets(
      '"Bắt đầu" on last page writes seen flag and goes to login gate',
      (tester) async {
        await pumpOnboarding(tester);

        // Navigate to last page
        await tester.tap(find.text(AppStrings.onboardingNext));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.onboardingNext));
        await tester.pumpAndSettle();

        final prefs = await SharedPreferences.getInstance();
        await tester.tap(find.text(AppStrings.onboardingStart));
        await tester.pumpAndSettle();

        expect(prefs.getBool(kOnboardingSeenKey), isTrue);
        expect(
          find.byKey(const ValueKey('login_submit_button')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.continueAsGuest), findsNothing);
      },
    );

    testWidgets('"Bỏ qua" hidden on last page', (tester) async {
      await pumpOnboarding(tester);

      // Navigate to last page
      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.onboardingSkip), findsNothing);
      expect(find.text(AppStrings.onboardingLoginLink), findsOneWidget);
    });
  });

  group('Mandatory authentication flow', () {
    testWidgets('guest cannot open protected route even with old gate flag', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        kOnboardingSeenKey: true,
        AppConstants.kAuthGateSeenKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_buildApp(prefs));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('login_guest_button')), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DvcGuideApp)),
      );
      container.read(appRouterProvider).go(AppRoutes.myCases);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      expect(find.text(AppStrings.navHome), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'login opens home, restored session stays signed in, logout returns to login',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({kOnboardingSeenKey: true});
        final prefs = await SharedPreferences.getInstance();
        final storage = FakeTokenStorage();
        await tester.pumpWidget(_buildApp(prefs, fakeStorage: storage));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('login_email_input')),
          'demo@dvcguide.vn',
        );
        await tester.enterText(
          find.byKey(const ValueKey('login_password_input')),
          'Demo1234',
        );
        final submit = find.byKey(const ValueKey('login_submit_button'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.navHome), findsOneWidget);
        expect(await storage.readToken(), isNotNull);

        // Rebuild from scratch: exercise actual session restoration, not cached widgets.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_buildApp(prefs, fakeStorage: storage));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.navHome), findsOneWidget);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(DvcGuideApp)),
        );
        final logout = container.read(authControllerProvider.notifier).logout();
        await tester.pump(const Duration(milliseconds: 300));
        await logout;
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('login_submit_button')),
          findsOneWidget,
        );
        expect(await storage.readToken(), isNull);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
