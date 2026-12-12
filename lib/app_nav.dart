import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'providers/auth_provider.dart';
import 'screens/home_screen.dart';
import 'screens/autopilot_screen.dart';
import 'screens/business_audit_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/plan_screen.dart';
import 'screens/purchases_screen.dart';
import 'screens/connect_gbp_screen.dart';
import 'screens/campaigns_screen.dart';
import 'screens/creative_studio_screen.dart';
import 'screens/qa_screen.dart';
import 'screens/citations_screen.dart';
import 'screens/manage_businesses_screen.dart';
import 'services/api_service.dart';
import 'widgets/neu_widgets.dart';

/// The one live reference to the mounted HomeScreen, shared by everything
/// that needs to reach it from outside its own widget tree.
///
/// Kept in its own file rather than main.dart so pushed screens can import
/// just this - not the app entrypoint - to build a bottom nav that actually
/// switches Home's tab. This is the same key main.dart's FCM tap handler
/// already used before this file existed; that usage now points here too
/// instead of declaring its own copy.
final homeScreenKey = GlobalKey<HomeScreenState>();

/// A bottom nav for a screen that was pushed on top of Home, not one of its
/// own IndexedStack tabs. Tapping a slot pops the whole pushed stack back to
/// Home's root and switches tabs - the standard "jump to that tab's root"
/// bottom-nav behavior, not an attempt to keep a separate back-stack per tab
/// (that would need every push in the app routed through a per-tab nested
/// Navigator instead of the single root one already in use everywhere).
/// Opens the browser to Google's consent screen for connecting a Business
/// Profile. Throws with a message safe to show directly to the owner -
/// shared by ConnectGBPScreen and the Home floating button, so both entry
/// points fail the same way instead of drifting into two error strings.
Future<void> openGbpConnectUrl() async {
  final url = await ApiService.getGmbConnectUrl();
  // Only reachable when the server answered but sent no URL, meaning its
  // Google credentials are missing. Every other failure arrives as an
  // exception carrying its own reason.
  if (url == null) {
    throw Exception('Google sign-in is not configured on the server yet.');
  }
  final uri = Uri.parse(url);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    throw Exception('Could not open browser');
  }
}

/// Where an admin-picked "redirect to" screen (BroadcastSenderService::
/// TARGET_SCREENS on the backend) leads - kept in sync with that list by
/// hand, since an admin picking a key with no case here is a silent no-op
/// tap on the device. 'plan' is also the fallback when a marketing/offer
/// push carries no explicit screen at all, matching the old hardcoded
/// behavior so existing sends that predate this field don't change.
void _openTargetScreen(NavigatorState navigator, String screen) {
  switch (screen) {
    case 'campaigns':
      navigator.push(MaterialPageRoute(builder: (_) => const CampaignsScreen()));
      break;
    case 'creatives':
      navigator.push(MaterialPageRoute(builder: (_) => const CreativeStudioScreen()));
      break;
    case 'citations':
      navigator.push(MaterialPageRoute(builder: (_) => const CitationsScreen()));
      break;
    case 'qa':
      navigator.push(MaterialPageRoute(builder: (_) => const QaScreen()));
      break;
    case 'reviews':
      homeScreenKey.currentState?.switchTab(1);
      break;
    case 'visibility':
      homeScreenKey.currentState?.switchTab(2);
      break;
    case 'locations':
      navigator.push(MaterialPageRoute(builder: (_) => const ManageBusinessesScreen()));
      break;
    case 'home':
      navigator.popUntil((route) => route.isFirst);
      homeScreenKey.currentState?.switchTab(0);
      break;
    case 'plan':
    default:
      navigator.push(MaterialPageRoute(builder: (_) => const PlanScreen()));
      break;
  }
}

/// Where a notification of a given type leads, on tap - shared by main.dart's
/// FCM tap handler and NotificationsScreen (the in-app inbox), so a push
/// tapped from the system tray and the same alert tapped from the inbox land
/// in the same place. Was previously duplicated in main.dart alone, and that
/// copy had no case for 'billing' at all - the tap did nothing.
///
/// [screen] is the admin-picked destination for a 'marketing' broadcast/offer
/// (data['screen'] in the push payload) - every other type's destination is
/// fixed by what it's about, not admin-configurable.
void openNotificationTarget(NavigatorState navigator, String? type, {String? locationId, String? screen}) {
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
      navigator.push(MaterialPageRoute(builder: (_) => const PlanScreen()));
      break;
    case 'marketing':
      _openTargetScreen(navigator, screen ?? 'plan');
      break;
    case 'billing':
      navigator.push(MaterialPageRoute(builder: (_) => const PurchasesScreen()));
      break;
    case 'gbp_disconnected':
      navigator.push(MaterialPageRoute(builder: (_) => const ConnectGBPScreen()));
      break;
    case 'security_alert':
      homeScreenKey.currentState?.switchTab(3);
      break;
    case 'campaign_sent':
      navigator.push(MaterialPageRoute(builder: (_) => const CampaignsScreen()));
      break;
    case 'review_reply':
      homeScreenKey.currentState?.switchTab(1);
      break;
    case 'new_qa_question':
      navigator.push(MaterialPageRoute(builder: (_) => const QaScreen()));
      break;
    case 'citation_issue':
      navigator.push(MaterialPageRoute(builder: (_) => const CitationsScreen()));
      break;
  }
}

Widget persistentBottomNav(BuildContext context, {required int currentIndex}) {
  final needsPlan = context.watch<AuthProvider>().needsPlan;
  return NeuBottomNav(
    currentIndex: currentIndex,
    needsPlan: needsPlan,
    onTap: (i) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      homeScreenKey.currentState?.switchTab(i);
    },
  );
}
