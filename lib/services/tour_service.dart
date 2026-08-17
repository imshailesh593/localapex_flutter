import 'package:shared_preferences/shared_preferences.dart';

/// Whether the in-app orientation tour has been shown.
///
/// Separate from onboarding_screen.dart, which is a pre-login pitch for why
/// to sign up. This tracks whether someone who is already signed in has ever
/// been shown what the four tabs and the business switcher actually do -
/// `shared_preferences` was a declared dependency nothing used yet, and was
/// exactly the right tool for a flag this disposable (unlike the token and
/// user record, which use flutter_secure_storage because they are worth
/// protecting).
class TourService {
  static const _key = 'has_seen_app_tour';

  static Future<bool> hasSeenTour() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  static Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  /// Lets "Take the tour again" in Profile show it once more, rather than
  /// only ever firing on the very first login.
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
