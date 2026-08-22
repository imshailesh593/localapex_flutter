import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/home_screen.dart';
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
