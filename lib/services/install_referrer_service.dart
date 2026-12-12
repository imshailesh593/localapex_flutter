import 'dart:io';

import 'package:android_play_install_referrer/android_play_install_referrer.dart';

/// The Play Install Referrer, read at signup so the backend can attribute
/// the new account to whatever ad/campaign link brought the install in.
///
/// Android-only (the underlying plugin throws on iOS, and Play Services
/// installs with no campaign link throw too - a sideload or a plain "search
/// the store and install" has nothing to attribute), so every failure here
/// is swallowed rather than surfaced: attribution is a nice-to-have, never
/// something that should be able to block or slow down signup.
class InstallReferrerService {
  static Future<Map<String, dynamic>?> fetch() async {
    if (!Platform.isAndroid) return null;

    try {
      final details = await AndroidPlayInstallReferrer.installReferrer;
      if (details.installReferrer == null) return null;
      return {
        'install_referrer': details.installReferrer,
        'referrer_click_timestamp': details.referrerClickTimestampSeconds,
        'install_begin_timestamp': details.installBeginTimestampSeconds,
      };
    } catch (_) {
      return null;
    }
  }
}
