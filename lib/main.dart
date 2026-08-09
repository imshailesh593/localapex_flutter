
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
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    // uriLinkStream also replays the link that cold-started the app, so a
    // connect that finishes while the app is not running is still handled.
    _linkSub = _appLinks.uriLinkStream.listen(_onLink, onError: (_) {});
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  void _onLink(Uri uri) {
    if (uri.scheme != 'localapex' || uri.host != 'gmb') return;

    final status = uri.queryParameters['gmb'];
    final String message;

    if (status == 'imported') {
      final count = int.tryParse(uri.queryParameters['count'] ?? '') ?? 0;
      message = count > 0
          ? 'Imported $count location${count == 1 ? '' : 's'} from Google'
          : 'Google connected. No new locations to import.';
      // The dashboard is showing the pre-connect list, so pull it again
      // rather than leaving the owner to work out that a refresh is needed.
      // MultiProvider sits above this widget, so the provider resolves here.
      context.read<AppProvider>().refresh();
    } else if (status == 'no_accounts') {
      message = 'No Google Business Profile found on that Google account.';
    } else {
      message = 'Google connection failed: ${uri.queryParameters['reason'] ?? 'unknown error'}';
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
          return auth.isLoggedIn ? const HomeScreen() : const SplashScreen();
        },
      ),
    );
  }
}
