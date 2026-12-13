// The real screens in a browser, on made-up data, for checking how they look.
//
//   dart run benchmark/preview_server.dart
//   flutter build web -t benchmark/preview.dart --dart-define=BASE_URL=http://127.0.0.1:8099/api/v1

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:localapex_app/app_nav.dart';
import 'package:localapex_app/providers/app_provider.dart';
import 'package:localapex_app/providers/auth_provider.dart';
import 'package:localapex_app/screens/app_colours_screen.dart';
import 'package:localapex_app/screens/business_details_screen.dart';
import 'package:localapex_app/screens/business_audit_screen.dart';
import 'package:localapex_app/screens/autopilot_screen.dart';
import 'package:localapex_app/screens/home_screen.dart';
import 'package:localapex_app/screens/insights_screen.dart';
import 'package:localapex_app/screens/keywords_screen.dart';
import 'package:localapex_app/screens/plan_screen.dart';
import 'package:localapex_app/screens/qa_screen.dart';
import 'package:localapex_app/screens/rankings_screen.dart';
import 'package:localapex_app/screens/reports_screen.dart';
import 'package:localapex_app/screens/review_requests_screen.dart';
import 'package:localapex_app/screens/notifications_screen.dart';
import 'package:localapex_app/screens/profile_screen.dart';
import 'package:localapex_app/services/subscription_service.dart';
import 'package:localapex_app/services/tour_service.dart';
import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/theme/theme_controller.dart';
import 'package:localapex_app/widgets/upgrade_prompt.dart';

import 'fake_store.dart';

class _Auth extends AuthProvider {
  String plan;
  final String? bill;
  final DateTime? until;
  _Auth(this.plan, this.bill, this.until);
  @override
  String? get billingProvider => bill;
  @override
  DateTime? get planValidUntil => until;
  @override
  Future<bool> syncStorePlan() async {
    final bought = fakeStore.bought.lastOrNull;
    if (SubscriptionService.tiers.contains(bought)) plan = bought!;
    notifyListeners();
    return true;
  }
  @override
  bool get loading => false;
  @override
  bool get isLoggedIn => true;
  @override
  String get userName => 'Shailesh';
  @override
  String get userEmail => 'owner@example.com';
  @override
  String get planType => plan;
  @override
  String get tenantName => 'Maveric InfoTech';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  assert(const String.fromEnvironment('BASE_URL').startsWith('http://127.0.0.1'));
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  await TourService.markSeen();
  // ignore: invalid_use_of_visible_for_testing_member
  FlutterSecureStorage.setMockInitialValues({'token': 'preview'});

  // preview.html#theme=teal&tab=2&page=profile&section=2&plan=growth
  // ignore: invalid_use_of_visible_for_testing_member
  SubscriptionService.fake = fakeStore;

  final q = Uri.splitQueryString(Uri.base.fragment);
  if (q['owned'] != null) fakeStore.owned = OwnedPlan(q['owned']!, yearly: q['yearly'] == '1', renews: q['ends'] != '1');
  final colours = ThemeController();
  await colours.load();
  if (q['theme'] != null) await colours.choose(q['theme']!, own: AppPalette.parseHex(q['own']));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth(q['plan'] ?? 'growth', q['bill'], q['days'] == null ? null : DateTime.now().add(Duration(days: int.parse(q['days']!))))),
        ChangeNotifierProvider(create: (_) => AppProvider()),
        ChangeNotifierProvider.value(value: colours),
      ],
      child: Builder(
        builder: (context) {
          context.watch<ThemeController>();
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.theme,
            home: HomeScreen(key: homeScreenKey),
          );
        },
      ),
    ),
  );

  await Future<void>.delayed(const Duration(milliseconds: 1500));
  if (q['tab'] != null) goHomeTab(int.parse(q['tab']!), section: int.tryParse(q['section'] ?? ''));
  final page = switch (q['page']) {
    'profile' => const ProfileScreen(),
    'colours' => const AppColoursScreen(),
    'details' => const BusinessDetailsScreen(),
    'inbox' => const NotificationsScreen(),
    'insights' => const InsightsScreen(),
    'audit' => const BusinessAuditScreen(),
    'autopilot' => const AutopilotScreen(),
    'keywords' => const KeywordsScreen(),
    'plan' => PlanScreen(tier: q['tier']),
    'rivals_locked' => Scaffold(body: Center(child: UpgradePrompt(icon: Icons.trending_up_rounded, title: 'See how you compare', body: 'Track the businesses competing with you.', tier: 'growth'))),
    'qa' => const QaScreen(),
    'rivals' => const RankingsPage(),
    'reports' => const ReportsScreen(),
    'ask' => const ReviewRequestsScreen(),
    _ => null,
  };
  if (page != null) Navigator.of(homeScreenKey.currentContext!).push(MaterialPageRoute<void>(builder: (_) => page));
}
