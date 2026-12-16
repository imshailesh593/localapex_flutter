import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:localapex_app/app_nav.dart';
import 'package:localapex_app/providers/app_provider.dart';
import 'package:localapex_app/providers/auth_provider.dart';
import 'package:localapex_app/screens/connect_gbp_screen.dart';
import 'package:localapex_app/screens/home_screen.dart';
import 'package:localapex_app/screens/onboarding_autopilot_step.dart';
import 'package:localapex_app/screens/plan_screen.dart';
import 'package:localapex_app/screens/signup_screen.dart';
import 'package:localapex_app/services/tour_service.dart';
import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/theme/theme_controller.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server where sign-up works and the new business has nothing in it yet.
final _changes = <String>[];

Future<http.Response> _server(http.Request r) async {
  http.Response ok(Object body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
  final path = r.url.path;
  if (r.method != 'GET' && path.contains('autopilot')) _changes.add(r.body);
  if (path.endsWith('/auth/register')) {
    return ok({'access_token': 't', 'user': {'id': 'u1', 'tenant_id': 'b1', 'name': 'Asha', 'email': 'asha@shop.in'}});
  }
  if (path.endsWith('/tenant/me')) return ok({'id': 'b1', 'business_name': 'Asha Stores', 'plan_type': 'free'});
  if (path.endsWith('/locations') || path.endsWith('/locations/overview')) return ok([]);
  return ok({});
}

Future<void> _settle(WidgetTester tester, [int tenths = 8]) async {
  for (var i = 0; i < tenths; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The app's root, with the sign-up form open on top of it, then filled in and sent.
Future<void> _signUp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider(create: (_) => AppProvider()),
      ChangeNotifierProvider(create: (_) => ThemeController()),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) => auth.isLoggedIn
            ? HomeScreen(key: homeScreenKey)
            : Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SignupScreen())),
                  child: const Text('Get started'),
                ),
              ),
      ),
    ),
  ));
  await tester.tap(find.text('Get started'));
  await _settle(tester);
  await tester.enterText(find.byType(TextField).at(0), 'Asha');
  await tester.enterText(find.byType(TextField).at(1), 'asha@shop.in');
  await tester.enterText(find.byType(TextField).at(2), 'a-long-password');
  await tester.tap(find.text('Create account'));
  await _settle(tester);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 30));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  // The real font: the test one is far wider, so nothing would sit where it does on a phone.
  setUpAll(() async {
    final font = FontLoader('PlusJakartaSans')..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await font.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TourService.markSeen();
    homeLink.value = null;
  });

  void flow(String name, Future<void> Function(WidgetTester) body) => testWidgets(
      name, (tester) => http.runWithClient(() => body(tester), () => MockClient(_server)));

  flow('signing up says so, shows the dashboard, then offers to connect Google', (tester) async {
    await _signUp(tester);
    expect(find.byType(SignupScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('Sign-up successful'), findsOneWidget);
    expect(find.byType(ConnectGBPScreen), findsNothing);

    await _settle(tester, 30);
    expect(find.byType(ConnectGBPScreen), findsOneWidget);
    expect(find.textContaining('Sign-up successful'), findsNothing);
    await _finish(tester);
  });

  for (final back in ['arrow', 'Do this later', 'system back']) {
    flow('$back on the Google page returns to the dashboard, still signed in', (tester) async {
      await _signUp(tester);
      await _settle(tester, 40);
      switch (back) {
        case 'arrow':
          await tester.tap(find.byIcon(Icons.arrow_back_ios_rounded));
        case 'system back':
          await tester.binding.handlePopRoute();
        default:
          await tester.tap(find.text(back));
      }
      await _settle(tester);
      expect(find.byType(ConnectGBPScreen), findsNothing);
      expect(find.byType(SignupScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(homeScreenKey.currentContext!.read<AuthProvider>().isLoggedIn, isTrue);
      // It does not ask a second time straight away.
      expect(find.text('I will do this later'), findsNothing);
      await _finish(tester);
    });
  }

  flow('a plan can be chosen without connecting Google', (tester) async {
    await _signUp(tester);
    await _settle(tester, 40);
    await tester.tap(find.text('See plans'));
    await _settle(tester);
    expect(find.byWidgetPredicate((w) => w is PlanScreen && !w.embedded), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(ConnectGBPScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await _finish(tester);
  });

  flow('someone who already tapped another tab is not interrupted', (tester) async {
    await _signUp(tester);
    homeScreenKey.currentState!.switchTab(HomeTab.ranking);
    await _settle(tester, 40);
    expect(find.byType(ConnectGBPScreen), findsNothing);
    await _finish(tester);
  });

  flow('the Google page fits a small phone', (tester) async {
    await _signUp(tester);
    await _settle(tester, 40);
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
    await _settle(tester);
    expect(find.text('Do this later').hitTestable(), findsOneWidget);
    await _finish(tester);
  });

  flow('the setup page changes nothing until Continue is tapped', (tester) async {
    _changes.clear();
    final app = _OneShop();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: MaterialApp(theme: AppTheme.theme, home: const OnboardingAutopilotStep()),
    ));
    await _settle(tester, 20);
    expect(_changes, isEmpty);
    await tester.tap(find.byType(Switch).first);
    await _settle(tester);
    expect(_changes, isEmpty);
    await tester.tap(find.text('Continue'));
    await _settle(tester);
    expect(_changes, hasLength(1));
    expect(jsonDecode(_changes.single), {'auto_reply_positive': false, 'auto_answer_qa': true});
    await _finish(tester);
  });

  test('a connect link counts only when the app started the connect', () {
    expect(takeGbpConnectStarted(), isFalse);
  });
}

class _OneShop extends AppProvider {
  @override
  Map<String, dynamic>? get selectedLocation => {'id': 'loc1'};
}
