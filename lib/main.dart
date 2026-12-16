
import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'providers/auth_provider.dart';
import 'providers/app_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_autopilot_step.dart';
import 'services/analytics_service.dart';
import 'services/subscription_service.dart';
import 'services/integrity_service.dart';
import 'app_nav.dart';

@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Android requires a channel to exist before posting to it - created once at
/// startup, id/name kept stable across app versions so users don't end up
/// with a duplicate channel from a rename silently going unheard.
///
/// A channel's sound is fixed the moment it's first created on a device
/// (Android 8+ hands that control to the user from then on) - this custom
/// sound only takes effect for a fresh install or after the user clears the
/// app's storage. Existing installs keep whatever sound their "alerts"
/// channel already has until then; there is no way to update it in place.
const _alertsChannel = AndroidNotificationChannel(
  'alerts',
  'Alerts',
  description: 'Reviews, ranking changes, audits and account alerts',
  importance: Importance.high,
  playSound: true,
  sound: RawResourceAndroidNotificationSound('notification_sound'),
);

final _localNotifications = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Off in debug so a crash on a dev machine mid-feature-work doesn't land in
  // the same dashboard as a real user's - on for profile/release builds,
  // which is everything actually installed on someone's phone.
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
  await AnalyticsService.init();
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  await _localNotifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_alertsChannel);
  await _localNotifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
    // Foreground taps only - background/terminated taps arrive through
    // FirebaseMessaging's own onMessageOpenedApp/getInitialMessage below,
    // which carry the richer RemoteMessage rather than this plugin's payload.
    onDidReceiveNotificationResponse: (details) {
      final navigator = LocalApexApp.navigatorKey.currentState;
      if (navigator == null || details.payload == null) return;
      final data = jsonDecode(details.payload!) as Map<String, dynamic>;
      openNotificationTarget(navigator, data['type'] as String?, data: data);
    },
  );

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  // Warmed up now (can take several seconds) so it's already ready by the
  // time a signed-in session actually calls checkAndReport().
  unawaited(IntegrityService.prepare());

  // Before AuthProvider.init(), which logs the restored session in to it.
  await SubscriptionService.init();

  final colours = ThemeController();
  await colours.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: colours),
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

  /// Static so the local-notifications tap callback in main() - a top-level
  /// function, not part of any State - can reach it without a BuildContext
  /// of its own.
  static final navigatorKey = GlobalKey<NavigatorState>();

  /// One instance: a navigator observer can only be attached once.
  static final screenObserver = ScreenObserver();

  @override
  State<LocalApexApp> createState() => _LocalApexAppState();
}

class _LocalApexAppState extends State<LocalApexApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  GlobalKey<NavigatorState> get _navigatorKey => LocalApexApp.navigatorKey;
  ScreenObserver get _screenObserver => LocalApexApp.screenObserver;
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    // uriLinkStream also replays the link that cold-started the app, so a
    // connect that finishes while the app is not running is still handled.
    _linkSub = _appLinks.uriLinkStream.listen(_onLink, onError: (_) {});

    // Foreground: FCM shows nothing on its own while the app is open, so
    // without this a push that arrives while the app is open would be
    // completely invisible - no tray entry (that only happens automatically
    // in background/terminated), nothing. Posted through the same local
    // plugin/channel main() set up, so it looks and behaves exactly like the
    // system-delivered version, payload included for the tap handler.
    FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title;
      final body = message.notification?.body;
      if (title == null && body == null) return;
      _localNotifications.show(
        id: message.hashCode,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _alertsChannel.id, _alertsChannel.name,
            channelDescription: _alertsChannel.description,
            importance: _alertsChannel.importance,
            priority: Priority.high,
            playSound: true,
            // The big logo shown on the right, like Zomato/Instagram -
            // bundled locally (android/app/src/main/res/drawable) rather
            // than fetched, for the same reason the theme font is now
            // bundled: a foreground push must never depend on a network
            // call succeeding just to render.
            largeIcon: const DrawableResourceAndroidBitmap('ic_notification_large'),
          ),
          iOS: const DarwinNotificationDetails(presentSound: true),
        ),
        payload: jsonEncode(message.data),
      );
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
  /// A tap that also starts the app arrives before Home exists, so this
  /// waits for it. Not signed in, Home never comes and the tap just opens the
  /// app.
  Future<void> _handleTap(RemoteMessage message) async {
    for (var i = 0; i < 100 && homeScreenKey.currentState == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    final navigator = _navigatorKey.currentState;
    if (!mounted || navigator == null || homeScreenKey.currentState == null) return;
    openNotificationTarget(navigator, message.data['type'] as String?, data: message.data);
  }

  Future<void> _onLink(Uri uri) async {
    if (uri.scheme != 'localapex' || uri.host != 'gmb') return;

    final status = uri.queryParameters['gmb'];
    final auth = context.read<AuthProvider>();
    final onboarding = takeGbpConnectStarted() && auth.onboardingInProgress;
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
    context.watch<ThemeController>();
    return MaterialApp(
      title: 'LocalApex',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      navigatorKey: _navigatorKey,
      navigatorObservers: [_screenObserver],
      theme: AppTheme.theme,
      home: Consumer<AuthProvider>(
        builder: (_, auth, __) {
          if (auth.loading) {
            return Scaffold(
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
