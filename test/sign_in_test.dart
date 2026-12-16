import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:localapex_app/providers/auth_provider.dart';
import 'package:localapex_app/screens/login_screen.dart';
import 'package:provider/provider.dart';

class _Auth extends AuthProvider {
  String? answer;
  int calls = 0;

  /// Holds the answer back, the way a slow server does.
  Completer<void>? slow;
  @override
  Future<String?> login(String email, String password) async {
    calls++;
    await slow?.future;
    return answer;
  }
}

/// The sign-in screen on top of the app, the way the splash screen opens it.
Future<_Auth> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final auth = _Auth();
  await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
    value: auth,
    child: MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LoginScreen())),
          child: const Text('THE APP'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('THE APP'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('email', findRichText: true).last);
  await tester.pumpAndSettle();
  return auth;
}

Future<void> _submit(WidgetTester tester, {String email = 'a@b.co', String password = 'secret-pass'}) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.text('Sign in').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a good email sign-in closes the screen and shows the app', (tester) async {
    await _open(tester);
    await _submit(tester);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('THE APP'), findsOneWidget);
  });

  testWidgets('a slow sign-in covers the page with a loader and ignores more taps', (tester) async {
    final auth = await _open(tester);
    auth.slow = Completer<void>();
    await tester.enterText(find.byType(TextField).at(0), 'a@b.co');
    await tester.enterText(find.byType(TextField).at(1), 'secret-pass');
    await tester.tap(find.text('Sign in').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Signing you in…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('Sign in').last, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(auth.calls, 1);

    auth.slow!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Signing you in…'), findsNothing);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('a failed sign-in says so in a popup, and can be tried again', (tester) async {
    final auth = await _open(tester);
    auth.answer = 'That email or password is not right. Check both and try again.';
    await _submit(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Sign-in failed'), findsOneWidget);
    expect(find.text(auth.answer!), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    auth.answer = null;
    await _submit(tester);
    expect(auth.calls, 2);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('an empty form asks for both fields without calling the server', (tester) async {
    final auth = await _open(tester);
    await _submit(tester, password: '');
    expect(find.text('Enter your email and password.'), findsOneWidget);
    expect(auth.calls, 0);
  });

  test('no internet and a wrong password each get a plain message', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    Future<String?> tryWith(Future<http.Response> Function(http.Request) server) =>
        http.runWithClient(() => AuthProvider().login('a@b.co', 'x'), () => MockClient(server));

    expect(await tryWith((_) async => throw const SocketException('no signal')), AuthProvider.offlineMessage);
    expect(await tryWith((_) async => http.Response('{"detail":"Invalid credentials"}', 401)),
        'That email or password is not right. Check both and try again.');
  });
}
