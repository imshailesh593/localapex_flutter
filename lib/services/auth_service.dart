import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show PlatformException, MissingPluginException;
import 'package:google_sign_in/google_sign_in.dart';

import 'api_service.dart';

/// Passwordless sign-in over Firebase, mirroring the web app.
///
/// Both paths finish the same way: swap the Firebase ID token for a LocalApex
/// JWT at /auth/firebase-login. The backend creates the tenant and user on first
/// sight, so there is no separate registration step, and a phone-only customer
/// never needs an email address.
class AuthService {
  static final _auth = FirebaseAuth.instance;

  /// Turns off Firebase's app verification so a fictional test number can sign
  /// in without a silent push.
  ///
  /// On iOS the SDK tries to verify the app before the server ever sees which
  /// number was entered, so a test number still fails when APNs is unavailable.
  /// This is the documented escape hatch for that.
  ///
  /// Off unless the build explicitly asks for it:
  ///   flutter run --dart-define=AUTH_TEST_MODE=true
  ///
  /// It must never be set on a build that reaches customers: it removes the
  /// check that proves the request came from this app, which is what stops
  /// someone else driving your SMS quota.
  static const _testMode = bool.fromEnvironment('AUTH_TEST_MODE');

  static bool _settingsApplied = false;

  /// Whether setSettings actually took, so a silent failure there is visible
  /// rather than being blamed on the phone number.
  static String _settingsStatus = 'not applied';

  static Future<void> _applySettings() async {
    if (_settingsApplied) return;
    _settingsApplied = true;
    if (!_testMode) return;

    // Two settings, because the first is not enough on iOS.
    //
    // appVerificationDisabledForTesting should let a fictional number through,
    // but the SDK still reaches for an APNs token first and fails before the
    // server sees the number. forceRecaptchaFlow skips APNs entirely and
    // verifies through the web challenge instead, which works without push
    // because the redirect scheme is registered in Info.plist.
    try {
      await _auth.setSettings(
        appVerificationDisabledForTesting: true,
        forceRecaptchaFlow: true,
      );
      _settingsStatus = 'applied';
    } catch (e) {
      // Not fatal on its own, but it explains why verification still asks for
      // a push token, so keep it rather than letting it disappear.
      _settingsStatus = 'failed: $e';
    }
  }

  /// Whether the account Android auto-verified was new to Firebase.
  static bool _autoVerifiedNewUser = false;

  /// After [sendOtp]'s onAutoVerified: Firebase is already signed in, so only
  /// the exchange is left. Verifying an empty code here instead would fail.
  static Future<AuthResult> finishAutoVerified() =>
      _exchange(method: 'phone', isNewUser: _autoVerifiedNewUser);

  /// Held between sending the code and verifying it.
  static String? _verificationId;
  static int? _resendToken;

  /// The number the code was sent to, to recognise an Android auto sign-in.
  static String? _otpPhone;

  /// Why Android's own sign-in with the SMS it read failed, if it did. That
  /// attempt uses the code up, so a typed code fails afterwards as "expired",
  /// and this is the only trace of the real reason.
  static String? _autoVerifyError;

  /// Set only when Android's own sign-in with the SMS succeeded for the code
  /// request in progress; cleared by every new request.
  static bool _autoSignedInThisRequest = false;

  /// Android's own sign-in with the SMS it read, while it is still running.
  /// A typed code must wait for it: the two race for the same single-use code,
  /// and whichever loses is told the code has expired.
  static Future<void>? _autoAttempt;

  /// One line per step of phone sign-in in the device log (logcat tag
  /// "flutter"), so a failure on a real phone can be read step by step.
  /// Never the number or the code.
  static void _trace(String step) {
    // ignore: avoid_print
    print('[localapex.otp] ${DateTime.now().toIso8601String()} $step');
  }

  /// Android read the SMS and signed in with it, for this very request, before
  /// the typed code arrived. A Firebase session alone is not enough: one left
  /// over from an earlier sign-in would let anyone holding the phone type any
  /// code for that number.
  static bool get _alreadySignedInByCode {
    final u = _auth.currentUser;
    return _autoSignedInThisRequest && u != null && _otpPhone != null && u.phoneNumber == _otpPhone;
  }

  /// A non-fatal Crashlytics report, so a sign-in failure customers see can be
  /// read afterwards. Never throws.
  static void _report(Object error, String reason) {
    try {
      FirebaseCrashlytics.instance.recordError(error, StackTrace.current, reason: reason, fatal: false);
    } catch (_) {}
  }

  // ── Phone OTP ──────────────────────────────────────────────────────────────

  /// Sends the code. Returns null on success, otherwise a message to show.
  ///
  /// [onAutoVerified] fires on Android when the SMS is read automatically and
  /// sign-in completes without the user typing anything.
  static Future<String?> sendOtp(
    String e164Phone, {
    required void Function() onAutoVerified,
    bool resend = false,
  }) async {
    await _applySettings();
    _otpPhone = e164Phone;
    _autoVerifyError = null;
    _autoSignedInThisRequest = false;
    _autoAttempt = null;
    _trace('send: ${resend ? 'resend' : 'first'} ${defaultTargetPlatform.name}');
    // A new sign-in starts from no Firebase session, so nothing left over
    // from before can stand in for this code.
    if (_auth.currentUser != null) {
      try {
        await _auth.signOut();
      } catch (e) {
        _report(e, 'could not clear a leftover Firebase session before sending a code');
      }
    }

    // verifyPhoneNumber reports through callbacks rather than returning, so
    // whichever of codeSent or verificationFailed fires first resolves this.
    final completer = Completer<String?>();

    await _auth.verifyPhoneNumber(
      phoneNumber: e164Phone,
      forceResendingToken: resend ? _resendToken : null,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Android can retrieve the code by itself; take the free win.
        _trace('auto: Android read the code (sms code ${credential.smsCode == null ? 'absent, instant verification' : 'present'})');
        // Instant verification can arrive without codeSent; don't leave the
        // screen waiting on "Sending your code".
        if (!completer.isCompleted) completer.complete(null);
        final done = Completer<void>();
        _autoAttempt = done.future;
        try {
          final cred = await _auth.signInWithCredential(credential);
          _autoVerifiedNewUser = cred.additionalUserInfo?.isNewUser ?? false;
          _autoSignedInThisRequest = true;
          _trace('auto: signed in');
          done.complete();
          onAutoVerified();
        } catch (e) {
          // This used the code up, so typing it now fails as "expired".
          // Keep the real reason for verifyOtp and for Crashlytics.
          _autoVerifyError = e is FirebaseAuthException ? e.code : e.runtimeType.toString();
          _trace('auto: sign-in failed: $_autoVerifyError ${e is FirebaseAuthException ? e.message : ''}');
          _report(e, 'phone auto-verify sign-in failed');
          done.complete();
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        _trace('send failed: ${e.code} ${e.message}');
        // Where Play Integrity, reCAPTCHA, quota and blocked-number failures
        // land, so every one is worth reading in Crashlytics.
        _report(e, 'phone code could not be sent: ${e.code}');
        if (!completer.isCompleted) completer.complete(_describe(e));
      },
      codeSent: (String verificationId, int? resendToken) {
        _trace('code sent');
        _verificationId = verificationId;
        _resendToken = resendToken;
        if (!completer.isCompleted) completer.complete(null);
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _trace('auto-read window closed${verificationId == _verificationId ? '' : ' (different session)'}');
        _verificationId = verificationId;
      },
    );

    return completer.future;
  }

  /// Verifies the typed code and exchanges it for a LocalApex session.
  static Future<AuthResult> verifyOtp(String smsCode) async {
    _trace('verify: typed code, auto sign-in ${_autoAttempt == null ? 'not started' : 'started'}');
    // If Android is signing in with the SMS it read right now, let it finish
    // first: both use the same code, and the loser is told it has expired.
    final pending = _autoAttempt;
    if (pending != null) {
      await pending.timeout(const Duration(seconds: 20), onTimeout: () {
        _trace('verify: auto sign-in still running after 20 s');
      });
    }
    // Android may already have signed in with the SMS it read. Its code is
    // spent, so signing in with the typed copy would fail as "expired".
    if (_alreadySignedInByCode) {
      _trace('verify: using the sign-in Android already did');
      return _exchange(method: 'phone', isNewUser: _autoVerifiedNewUser);
    }

    final id = _verificationId;
    if (id == null) {
      _trace('verify: no code request held');
      _report(StateError('no verification id'), 'phone code typed with no code request held');
      return AuthResult.failure('That code has expired. Request a new one.');
    }

    try {
      final credential = PhoneAuthProvider.credential(verificationId: id, smsCode: smsCode);
      final cred = await _auth.signInWithCredential(credential);
      _trace('verify: signed in with typed code');
      return _exchange(method: 'phone', isNewUser: cred.additionalUserInfo?.isNewUser ?? false);
    } on FirebaseAuthException catch (e) {
      _trace('verify: typed code failed: ${e.code} ${e.message}; auto error ${_autoVerifyError ?? 'none'}');
      if (e.code == 'session-expired' || e.code == 'invalid-verification-id') {
        // Raced Android's own sign-in with the same code: if that one got
        // through, carry on with it.
        if (_alreadySignedInByCode) {
          return _exchange(method: 'phone', isNewUser: _autoVerifiedNewUser);
        }
        _report(e, 'phone code ${e.code}; auto-verify error: ${_autoVerifyError ?? 'none'}');
      } else if (e.code != 'invalid-verification-code') {
        // A mistyped code is the user's own slip; anything else is ours to fix.
        _report(e, 'phone code sign-in failed: ${e.code}');
      }
      return AuthResult.failure(_describe(e));
    } on MissingPluginException catch (e) {
      _report(e, 'phone code sign-in: plugin mismatch');
      return AuthResult.failure(_pluginMismatchMessage);
    } on PlatformException catch (e) {
      _report(e, 'phone code sign-in failed: platform ${e.code}');
      // Some failures never reach FirebaseAuth's own exception type - they
      // surface here instead, as a bare platform-channel error whose message
      // can be an internal pigeon channel identifier, never something meant
      // for a reader. Same code-based translation either way.
      return AuthResult.failure(_describeCode(e.code, e.message));
    } catch (e) {
      _report(e, 'phone code sign-in failed');
      return AuthResult.failure('Could not verify that code. Please try again.');
    }
  }

  // ── Google ─────────────────────────────────────────────────────────────────

  /// Web client id from google-services.json. Google needs it to mint an ID
  /// token our backend can verify, rather than only an access token.
  static const _serverClientId =
      '1074506745592-jg4b7oaedu84hkjdcdfef418caivvse7.apps.googleusercontent.com';

  static bool _googleReady = false;

  /// Native account picker.
  ///
  /// Replaces FirebaseAuth.signInWithProvider, which opened a Chrome tab and
  /// made the owner type an email and password they had signed out of years
  /// ago. This shows the accounts already on the device instead, and needs the
  /// Android OAuth client that the registered SHA-1 fingerprint generates.
  static Future<AuthResult> signInWithGoogle() async {
    void log(String m) { if (_testMode) print('[localapex.auth] ' + m); }
    log('google: start');
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
        _googleReady = true;
        log('google: initialized');
      }

      // Clear any cached choice so the picker appears rather than silently
      // reusing the last account.
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Nothing was cached.
      }

      log('google: opening picker');
      final GoogleSignInAccount account = await GoogleSignIn.instance.authenticate();
      log('google: picked ${account.email}');
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        return AuthResult.failure('Google did not return a usable token.');
      }

      final cred = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      log('google: firebase signed in, exchanging with backend');
      final r = await _exchange(method: 'google', isNewUser: cred.additionalUserInfo?.isNewUser ?? false);
      log('google: exchange ok=${r.ok} err=${r.error}');
      return r;
    } on GoogleSignInException catch (e) {
      log('google: GoogleSignInException ${e.code} ${e.description}');
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return AuthResult.cancelled();
      }
      return AuthResult.failure('Google sign-in failed: ${e.description ?? e.code}');
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(_describe(e));
    } on MissingPluginException catch (_) {
      log('google: MissingPluginException');
      return AuthResult.failure(_pluginMismatchMessage);
    } on PlatformException catch (e) {
      log('google: PlatformException ${e.code} ${e.message}');
      return AuthResult.failure(_describeCode(e.code, e.message));
    } catch (e) {
      log('google: unexpected $e');
      return AuthResult.failure('Google sign-in failed. Please try again.');
    }
  }

  // ── Apple ──────────────────────────────────────────────────────────────────

  /// Offered on iOS only. App Store rule 4.8 requires it there because Google
  /// sign-in is offered; on Android it would need a web flow and a Services ID
  /// for no store requirement.
  static bool get appleAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static AppleAuthProvider _appleProvider() =>
      AppleAuthProvider()..addScope('email')..addScope('name');

  /// Native Apple sheet through Firebase, then the same exchange as Google.
  ///
  /// Apple gives the name only on the very first sign-in. Firebase stores it
  /// as the display name, which the backend uses for a new account.
  static Future<AuthResult> signInWithApple() async {
    try {
      final cred = await _auth.signInWithProvider(_appleProvider());
      return _exchange(method: 'apple', isNewUser: cred.additionalUserInfo?.isNewUser ?? false);
    } on FirebaseAuthException catch (e) {
      if (_isAppleCancel(e.code, e.message)) return AuthResult.cancelled();
      return AuthResult.failure(_describe(e));
    } on MissingPluginException catch (_) {
      return AuthResult.failure(_pluginMismatchMessage);
    } on PlatformException catch (e) {
      if (_isAppleCancel(e.code, e.message)) return AuthResult.cancelled();
      return AuthResult.failure(_describeCode(e.code, e.message));
    } catch (e) {
      return AuthResult.failure('Apple sign-in failed. Please try again.');
    }
  }

  /// Whether the Firebase user on this device signed in with Apple.
  static bool get signedInWithApple =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'apple.com') ?? false;

  /// Revokes the app's Apple tokens before the account is deleted, as Apple
  /// asks of apps that offer Sign in with Apple.
  ///
  /// Apple only revokes with a fresh authorization code, so this shows the
  /// Apple sheet once more. Returns false if the user backed out of it, so
  /// the caller can stop. Any other failure is not worth blocking the
  /// deletion over, and returns true.
  static Future<bool> revokeAppleBeforeDeletion() async {
    if (!appleAvailable || !signedInWithApple) return true;
    try {
      final cred = await _auth.currentUser!.reauthenticateWithProvider(_appleProvider());
      final code = cred.additionalUserInfo?.authorizationCode;
      if (code != null) {
        await _auth.revokeTokenWithAuthorizationCode(code);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      return !_isAppleCancel(e.code, e.message);
    } on PlatformException catch (e) {
      return !_isAppleCancel(e.code, e.message);
    } catch (_) {
      return true;
    }
  }

  /// Backing out of the Apple sheet arrives as a generic error carrying
  /// ASAuthorizationError 1001 (canceled), not as a cancel code.
  static bool _isAppleCancel(String code, String? message) {
    final m = message ?? '';
    return code == 'canceled' ||
        code == 'web-context-canceled' ||
        m.contains('error 1001') ||
        m.toLowerCase().contains('canceled');
  }

  // ── Shared ─────────────────────────────────────────────────────────────────

  /// Trades the Firebase credential for our own token.
  ///
  /// [isNewUser] is Firebase's view: someone who signed up by email on the
  /// website and now uses Google for the first time counts as new here.
  static Future<AuthResult> _exchange({required String method, bool isNewUser = false}) async {
    final idToken = await _auth.currentUser?.getIdToken();
    if (idToken == null) {
      _report(StateError('no Firebase user after sign-in'), '$method sign-in: no ID token');
      return AuthResult.failure('Sign-in did not complete. Please try again.');
    }

    try {
      final r = await ApiService.firebaseLogin(idToken);
      final token = r['access_token'];
      final user = r['user'];
      if (token is! String || user is! Map<String, dynamic>) {
        _report(StateError('login response missing token or user'), '$method sign-in: bad server response');
        return AuthResult.failure('Unexpected response from the server.');
      }
      return AuthResult.success(token: token, user: user, method: method, isNewUser: isNewUser);
    } on ApiException catch (e) {
      _report(e, '$method sign-in: server refused the Firebase token');
      return AuthResult.failure(e.message);
    } catch (e) {
      _report(e, '$method sign-in: could not reach the server');
      return AuthResult.failure('Could not reach the server: $e');
    }
  }

  static Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      // Clearing our own token is what actually ends the session.
    }
  }

  /// Shown for a MissingPluginException on signInWithCredential - the native
  /// side does not implement a method the Dart plugin expects, which is what
  /// happens when the app installed on a device has older native code than
  /// the Dart/Flutter side currently ships (a stale install, not a real sign-in
  /// failure - Firebase itself was never reached). Reinstalling a fresh build
  /// is the actual fix; no amount of retrying in-app resolves this.
  static const _pluginMismatchMessage =
      'Sign-in could not start. Please reinstall the app to get the latest version and try again.';

  /// Firebase codes are not written for business owners, so translate them.
  /// Shared by FirebaseAuthException (the normal path) and PlatformException
  /// (what some failures arrive as instead, without going through Firebase's
  /// own exception type at all) - same codes, same friendly text either way.
  static String _describe(FirebaseAuthException e) => _describeCode(e.code, e.message);

  static String _describeCode(String code, String? message) {
    if (_testMode) {
      // Diagnostics beat politeness while the flow is being brought up.
      return 'code=$code settings=$_settingsStatus msg=${message ?? ''}';
    }
    switch (code) {
      case 'invalid-phone-number':
        return 'That phone number does not look right.';
      case 'invalid-verification-code':
        return 'That code was incorrect. Please try again.';
      case 'session-expired':
        return 'That code has expired. Request a new one.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'operation-not-allowed':
        // The most likely failure until the providers are switched on.
        return 'This sign-in method is not enabled yet. Please use email for now.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      default:
        final raw = message ?? '';
        // Phone auth proves the app is genuine with a silent push. Firebase
        // reports the absence of one as advice about app delegate swizzling,
        // which is misleading: it means no APNs token was available, whether
        // because this is a simulator or because push is not set up for the
        // build. Both need fixing outside the app, so say that plainly rather
        // than blaming the device.
        if (raw.contains('swizzling') || raw.contains('canHandleNotification') || raw.contains('APNS')) {
          return _testMode
              ? 'Push still required. code=$code settings=$_settingsStatus'
              : 'Phone sign-in needs push notifications, which are not set up for this build. '
                  'Add the APNs key in Firebase, or build with AUTH_TEST_MODE=true to use a test number.';
        }
        // Never the raw message here: an unrecognized code's message is just
        // as likely to be an internal identifier (a pigeon channel name, a
        // native SDK class name) as something a reader can act on.
        return 'Sign-in failed. Please try again.';
    }
  }
}

/// Outcome of a sign-in attempt, distinguishing a cancel from a real failure so
/// backing out of the Google sheet does not show an error.
class AuthResult {
  final String? token;
  final Map<String, dynamic>? user;
  final String? error;
  final bool wasCancelled;

  /// phone, google or apple, for analytics.
  final String? method;
  final bool isNewUser;

  const AuthResult._({
    this.token,
    this.user,
    this.error,
    this.wasCancelled = false,
    this.method,
    this.isNewUser = false,
  });

  factory AuthResult.success({
    required String token,
    required Map<String, dynamic> user,
    String? method,
    bool isNewUser = false,
  }) =>
      AuthResult._(token: token, user: user, method: method, isNewUser: isNewUser);

  factory AuthResult.failure(String message) => AuthResult._(error: message);

  factory AuthResult.cancelled() => const AuthResult._(wasCancelled: true);

  bool get ok => token != null;
}
