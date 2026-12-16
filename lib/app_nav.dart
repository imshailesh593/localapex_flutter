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
import 'screens/profile_screen.dart';
import 'screens/campaigns_screen.dart';
import 'screens/qa_screen.dart';
import 'screens/citations_screen.dart';
import 'screens/manage_businesses_screen.dart';
import 'providers/app_provider.dart';
import 'services/api_service.dart';
import 'utils/wire.dart';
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

/// Home's four tabs, in the order the bottom bar shows them.
abstract final class HomeTab {
  static const today = 0, reviews = 1, ranking = 2, create = 3;
}

/// What a tab should show when someone arrives from an alert: the review list
/// that needs replies, the keyword that moved, the video that finished.
class HomeLink {
  final int tab;
  final bool needsReply;
  final String? trackerId;

  /// Create's section: 0 graphics, 1 scripts, 2 videos.
  final int? section;
  final String? assetId;
  const HomeLink(this.tab, {this.needsReply = false, this.trackerId, this.section, this.assetId});
}

/// The last link followed. Tabs listen to it, and read it when first built.
final homeLink = ValueNotifier<HomeLink?>(null);

/// Closes whatever is open on top of Home, then shows a tab.
///
/// The closing matters. Alerts used to switch the tab underneath the inbox
/// they were tapped in, which stayed open on top, so nothing seemed to happen.
void goHomeTab(int tab, {bool needsReply = false, String? trackerId, int? section, String? assetId}) {
  final home = homeScreenKey.currentState;
  if (home == null) return;
  Navigator.of(home.context).popUntil((route) => route.isFirst);
  homeLink.value = HomeLink(tab, needsReply: needsReply, trackerId: trackerId, section: section, assetId: assetId);
  home.switchTab(tab);
}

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
  _gbpConnectStarted = DateTime.now();
}

DateTime? _gbpConnectStarted;

/// Whether a returning connect link answers a connect started here in the last
/// half hour. Good for one link, so a made-up one cannot start the setup steps.
bool takeGbpConnectStarted() {
  final at = _gbpConnectStarted;
  _gbpConnectStarted = null;
  return at != null && DateTime.now().difference(at) < const Duration(minutes: 30);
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
      goHomeTab(HomeTab.create);
      break;
    case 'citations':
      navigator.push(MaterialPageRoute(builder: (_) => const CitationsScreen()));
      break;
    case 'qa':
      navigator.push(MaterialPageRoute(builder: (_) => const QaScreen()));
      break;
    case 'reviews':
      goHomeTab(HomeTab.reviews, needsReply: true);
      break;
    case 'visibility':
      goHomeTab(HomeTab.ranking);
      break;
    case 'connect_gbp':
      navigator.push(MaterialPageRoute(builder: (_) => const ConnectGBPScreen()));
      break;
    case 'profile':
      navigator.push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
      break;
    case 'locations':
      navigator.push(MaterialPageRoute(builder: (_) => const ManageBusinessesScreen()));
      break;
    case 'home':
      goHomeTab(HomeTab.today);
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
/// `data['screen']` is the admin-picked destination for a 'marketing'
/// broadcast or offer.
///
/// [data] is everything the server sent with it. Where that names one thing,
/// such as the keyword that moved or the video that finished, the tap opens
/// that thing and not just the page it is on.
void openNotificationTarget(NavigatorState navigator, String? type, {Map<dynamic, dynamic> data = const {}}) {
  String? text(String key) {
    final v = data[key]?.toString() ?? '';
    return v.isEmpty ? null : v;
  }

  final screen = text('screen');
  final locationId = text('location_id');
  if (locationId != null) homeScreenKey.currentState?.selectLocationById(locationId);
  void open(Widget page) => navigator.push(MaterialPageRoute<void>(builder: (_) => page));

  switch (type) {
    case 'autopilot_pending':
      open(const AutopilotScreen());
    case 'new_review':
      goHomeTab(HomeTab.reviews, needsReply: true);
    case 'review_reply':
      goHomeTab(HomeTab.reviews);
    case 'ranking_change':
      goHomeTab(HomeTab.ranking, trackerId: text('tracker_id'));
    case 'creative_ready':
      goHomeTab(HomeTab.create, section: 2, assetId: text('asset_id'));
    case 'audit_change':
      open(const BusinessAuditScreen());
    case 'weekly_report':
      open(const InsightsScreen());
    case 'plan_upgrade':
      open(const PlanScreen());
    case 'marketing':
      _openTargetScreen(navigator, screen ?? 'plan');
    case 'billing':
      // The server says which page each billing message is about: a failed
      // payment needs the plan page, and the welcome asks to connect Google.
      switch (screen) {
        case 'plan':
          open(const PlanScreen());
        case 'locations':
          open(const ConnectGBPScreen());
        default:
          open(const PurchasesScreen());
      }
    case 'gbp_disconnected':
      open(const ConnectGBPScreen());
    case 'security_alert':
      open(const ProfileScreen());
    case 'campaign_sent':
      open(const CampaignsScreen());
    case 'new_qa_question':
      open(const QaScreen());
    case 'citation_issue':
      open(const CitationsScreen());
    default:
      // A kind this version does not know yet still goes where it says.
      if (screen != null) _openTargetScreen(navigator, screen);
  }
}

Widget persistentBottomNav(BuildContext context, {required int currentIndex}) => NeuBottomNav(
      currentIndex: currentIndex,
      needsPlan: context.select<AuthProvider, bool>((a) => a.needsPlan),
      waiting: context.select<AppProvider, int>((a) => asInt(a.reviewStats?['unread'])),
      onTap: goHomeTab,
    );
