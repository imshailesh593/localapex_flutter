
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/app_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/home_screen.dart';
import 'screens/autopilot_screen.dart';
import 'screens/business_audit_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/plan_screen.dart';
import 'screens/onboarding_autopilot_step.dart';
import 'app_nav.dart';

@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
        ChangeNotifierProvider(create: (_) => AppProvider()),
      ],
      child: const LocalApexApp(),
    ),
  );
}

/// Listens for the Google Business Profile connect returning to the app.
///
/// The connect hands the OAuth URL to the browser, so without this the owner
/// finishes consent and is left on the website - signed out, because the
/// browser carries no app session. The server sends them back to
/// localapex://gmb instead, which lands here.
class LocalApexApp extends StatefulWidget {
  const LocalApexApp({super.key});

  @override
  State<LocalApexApp> createState() => _LocalApexAppState();
}

class _LocalApexAppState extends State<LocalApexApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    // uriLinkStream also replays the link that cold-started the app, so a
    // connect that finishes while the app is not running is still handled.
    _linkSub = _appLinks.uriLinkStream.listen(_onLink, onError: (_) {});

    // Foreground: FCM shows nothing on its own while the app is open, so the
    // existing messenger key (already used for the GMB deep-link above)
    // surfaces it as a snackbar instead of adding a second notification
    // system just to duplicate what the OS tray would show anyway.
    FirebaseMessaging.onMessage.listen((message) {
      final body = message.notification?.body ?? message.notification?.title;
      if (body == null) return;
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(body),
          action: SnackBarAction(label: 'View', onPressed: () => _handleTap(message)),
        ));
    });

    // Background (tapped from the system tray) and terminated (tapped, then
    // the tap itself cold-starts the app) both land on the same handler.
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) _handleTap(message);
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  /// Routes a tapped notification to the screen its type is about.
  ///
  /// A cold-start tap can race HomeScreen not being mounted yet (auth is
  /// still resolving) - the tab-switching cases below no-op rather than
  /// queueing in that narrow window, since the app was about to land on the
  /// dashboard anyway and a missed deep-link here is a minor rather than
  /// silent-failure-shaped miss.
  void _handleTap(RemoteMessage message) {
    final type = message.data['type'] as String?;
    final locationId = message.data['location_id'] as String?;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    if (locationId != null) {
      homeScreenKey.currentState?.selectLocationById(locationId);
    }

    switch (type) {
      case 'autopilot_pending':
        navigator.push(MaterialPageRoute(builder: (_) => const AutopilotScreen()));
        break;
      case 'new_review':
        homeScreenKey.currentState?.switchTab(1);
        break;
      case 'ranking_change':
        homeScreenKey.currentState?.switchTab(2);
        break;
      case 'audit_change':
        navigator.push(MaterialPageRoute(builder: (_) => const BusinessAuditScreen()));
        break;
      case 'weekly_report':
        navigator.push(MaterialPageRoute(builder: (_) => const InsightsScreen()));
        break;
      case 'plan_upgrade':
      case 'marketing':
        navigator.push(MaterialPageRoute(builder: (_) => const PlanScreen()));
        break;
    }
  }

  Future<void> _onLink(Uri uri) async {
    if (uri.scheme != 'localapex' || uri.host != 'gmb') return;

    final status = uri.queryParameters['gmb'];
    final auth = context.read<AuthProvider>();
    final onboarding = auth.onboardingInProgress;
    final String message;

    if (status == 'imported') {
      final count = int.tryParse(uri.queryParameters['count'] ?? '') ?? 0;
      message = count > 0
          ? 'Connected $count business${count == 1 ? '' : 'es'} from Google'
          : 'Google connected. No new businesses to import.';
      // The dashboard is showing the pre-connect list, so pull it again
      // rather than leaving the owner to work out that a refresh is needed.
      // MultiProvider sits above this widget, so the provider resolves here.
      // Awaited (unlike before) so the onboarding continuation below has a
      // real selectedLocation to work with, instead of racing ahead of it.
      await context.read<AppProvider>().refresh();
      if (onboarding && count > 0) {
        _navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const OnboardingAutopilotStep()),
        );
      } else {
        // Nothing was actually imported (e.g. the Google account has no
        // locations) - the wizard has nothing to configure, so let it end
        // here rather than pushing a step for a business that doesn't exist.
        auth.onboardingInProgress = false;
        // Whatever screen started this (the Home FAB, or "Connect another
        // business" from Manage Businesses) has nothing left to do once the
        // connection finishes - land back on Home so the toast below reads
        // against the dashboard, not a now-pointless connect screen.
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    } else if (status == 'no_accounts') {
      message = 'No Google Business Profile found on that Google account.';
      auth.onboardingInProgress = false;
    } else {
      message = 'Google connection failed: ${uri.queryParameters['reason'] ?? 'unknown error'}';
      auth.onboardingInProgress = false;
    }

    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LocalApex',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      navigatorKey: _navigatorKey,
      theme: AppTheme.theme,
      home: Consumer<AuthProvider>(
        builder: (_, auth, __) {
          if (auth.loading) {
            return const Scaffold(
              backgroundColor: AppColors.bgGradientTop,
              body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
            );
          }
          print('[localapex.nav] root: ' + (auth.isLoggedIn ? 'HomeScreen' : 'SplashScreen'));
          return auth.isLoggedIn ? HomeScreen(key: homeScreenKey) : const SplashScreen();
        },
      ),
    );
  }
}
