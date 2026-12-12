import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'api_service.dart';

/// Bridges the native MainActivity.kt MethodChannel wrapping Play Integrity's
/// StandardIntegrityManager - there is no official Dart package for it, and
/// the API itself is Android-only.
///
/// Every Google Cloud project has its own project number; this one is
/// specific to the Firebase/Cloud project this app already runs on
/// (localapex-f6926) and, like an OAuth client id, is meant to ship inside
/// the client - Google's own sample code hardcodes it the same way.
class IntegrityService {
  static const _channel = MethodChannel('in.mavericinfotech.localapex/play_integrity');
  static const _cloudProjectNumber = 1074506745592;

  static bool _prepared = false;
  static bool _preparing = false;

  /// Warms up the token provider well ahead of when a token is actually
  /// needed - Google's own guidance, since the first call can take several
  /// seconds. Safe to call more than once; only the first does anything.
  static Future<void> prepare() async {
    if (!Platform.isAndroid || _prepared || _preparing) return;
    _preparing = true;
    try {
      await _channel.invokeMethod('prepare', {'cloudProjectNumber': _cloudProjectNumber});
      _prepared = true;
    } catch (_) {
      // Left un-prepared - the next checkAndReport() call is a no-op rather
      // than a retry storm, since Play Integrity API access itself may not
      // yet be enabled for this app.
    } finally {
      _preparing = false;
    }
  }

  /// Requests a token bound to the given access token (hashed, never sent in
  /// the clear) and reports it to the backend. Fire-and-forget by design -
  /// nothing about signup, login, or the rest of the app should ever wait on
  /// or fail because of this.
  static Future<void> checkAndReport(String accessToken) async {
    if (!Platform.isAndroid) return;
    if (!_prepared) await prepare();
    if (!_prepared) return;

    try {
      final requestHash = sha256.convert(utf8.encode(accessToken)).toString();
      final token = await _channel.invokeMethod<String>('requestToken', {'requestHash': requestHash});
      if (token == null) return;
      await ApiService.post('/integrity/verify', {'integrity_token': token});
    } catch (_) {
      // Monitoring signal only - see IntegrityController's own docblock.
    }
  }
}
