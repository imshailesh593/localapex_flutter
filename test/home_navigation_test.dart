import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:localapex_app/app_nav.dart';
import 'package:localapex_app/providers/app_provider.dart';
import 'package:localapex_app/providers/auth_provider.dart';
import 'package:localapex_app/screens/connect_gbp_screen.dart';
import 'package:localapex_app/screens/home_screen.dart';
import 'package:localapex_app/screens/plan_screen.dart';
import 'package:localapex_app/services/tour_service.dart';
import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/theme/theme_controller.dart';
import 'package:localapex_app/widgets/neu_widgets.dart';

class _SignedIn extends AuthProvider {
  @override
  bool get isLoggedIn => true;
  @override
  String get planType => 'growth';
}

/// An alert has to open what it is about. These used to change the tab
/// underneath the page they were tapped on, so nothing seemed to happen.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't'});
    await TourService.markSeen();
    homeLink.value = null;
  });

  Future<NavigatorState> openHomeWithAPageOnTop(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _SignedIn()),
        ChangeNotifierProvider(create: (_) => AppProvider()),
        ChangeNotifierProvider(create: (_) => ThemeController()),
      ],
      child: MaterialApp(theme: AppTheme.theme, home: HomeScreen(key: homeScreenKey)),
    ));
    await tester.pump(const Duration(seconds: 1));
    final navigator = Navigator.of(homeScreenKey.currentContext!);
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('inbox'))));
    await settle(tester);
    expect(find.text('inbox'), findsOneWidget);
    return navigator;
  }

  int tabShown(WidgetTester tester) => tester.widget<NeuBottomNav>(find.byType(NeuBottomNav).last).currentIndex;

  testWidgets('a review alert closes the inbox and shows reviews that need a reply', (tester) async {
    final navigator = await openHomeWithAPageOnTop(tester);
    openNotificationTarget(navigator, 'new_review', data: {'location_id': 'loc'});
    await settle(tester);
    expect(find.text('inbox'), findsNothing);
    expect(tabShown(tester), HomeTab.reviews);
    expect(homeLink.value?.needsReply, isTrue);
    await finish(tester);
  });

  testWidgets('a ranking alert opens Ranking on the keyword that moved', (tester) async {
    final navigator = await openHomeWithAPageOnTop(tester);
    openNotificationTarget(navigator, 'ranking_change', data: {'tracker_id': 't7'});
    await settle(tester);
    expect(find.text('inbox'), findsNothing);
    expect(tabShown(tester), HomeTab.ranking);
    expect(homeLink.value?.trackerId, 't7');
    await finish(tester);
  });

  testWidgets('a finished video opens Create on that video', (tester) async {
    final navigator = await openHomeWithAPageOnTop(tester);
    openNotificationTarget(navigator, 'creative_ready', data: {'screen': 'creatives', 'asset_id': 'v1'});
    await settle(tester);
    expect(tabShown(tester), HomeTab.create);
    expect(homeLink.value?.section, 2);
    expect(homeLink.value?.assetId, 'v1');
    await finish(tester);
  });

  testWidgets('the next person to sign in never sees the last one’s business', (tester) async {
    await openHomeWithAPageOnTop(tester);
    final app = homeScreenKey.currentContext!.read<AppProvider>();
    // Nothing is selected, so details for a business that is not in focus stay hidden.
    app.setBusiness({'location_id': null, 'name': 'First account', 'phone': '111'});
    app.startSession();
    expect(app.business, isNull);
    expect(app.locations, isEmpty);
    expect(app.trackers, isNull);
    expect(app.selectedLocationId, isNull);
    await finish(tester);
  });

  testWidgets('billing messages open the page they are about', (tester) async {
    final navigator = await openHomeWithAPageOnTop(tester);
    openNotificationTarget(navigator, 'billing', data: {'screen': 'plan'});
    await settle(tester);
    expect(find.byType(PlanScreen), findsOneWidget);
    openNotificationTarget(navigator, 'billing', data: {'screen': 'locations'});
    await settle(tester);
    expect(find.byType(ConnectGBPScreen), findsOneWidget);
    await finish(tester);
  });
}

/// Spinners never stop, so this steps time forward instead of waiting for stillness.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets the background timers run out before the test ends.
Future<void> finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 30));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}
