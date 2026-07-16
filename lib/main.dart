import 'dart:async';

import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'gateway/shell_app.dart';
import 'pipeline/alert_center.dart';
import 'pipeline/beacon.dart';
import 'pipeline/hub_portal.dart';
import 'pipeline/net_pulse.dart';
import 'pipeline/nexus_stash.dart';
import 'pipeline/stealth_client.dart';
import 'pipeline/tracker_relay.dart';

// Bootstrap sequence — every step must run in the order below.
//   1. WidgetsFlutterBinding — mandatory before any plugin call.
//   2. Firebase + AppCheck — wrapped in try/catch; the shell must still
//      boot into the native game if google-services.json is not yet
//      committed.
//   3. Orientation whitelist — all four; the game re-locks portrait
//      inside `BootStage._routeArcade`.
//   4. Transparent status bar + edge-to-edge.
//   5. nexusHttp.assemble() — forges the shared device User-Agent.
//   6. NexusStash.heat() — reads SharedPreferences into memory so the
//      first BootStage frame can decide its route synchronously.
//   7. Long-lived bridges are constructed but not `spin()`-ed here;
//      that happens on the first frame of BootStage.

Future<void> main() async {
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      if (kReleaseMode) {
        // Swallow in release so a Flutter draw glitch does not crash
        // the shell during a Play Store review.
      }
    };
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      debugPrint('Uncaught platform error: $error');
      return true;
    };

    try {
      await Firebase.initializeApp();
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
      );
    } catch (_) {
      // Firebase not configured yet — messaging + AppCheck stay dormant.
    }

    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ));

    await nexusHttp.assemble();

    final NexusStash stash = NexusStash();
    await stash.heat();

    final NetPulse pulse = NetPulse();
    final TrackerRelay relay = TrackerRelay();
    final HubPortal portal = HubPortal(stash);
    final AlertCenter alerts = AlertCenter(stash);

    final Widget root = RingTossShellApp(
      stash: stash,
      pulse: pulse,
      relay: relay,
      portal: portal,
      alerts: alerts,
    );

    if (Beacon.isEnabled) {
      runApp(ClarityWidget(clarityConfig: Beacon.config, app: root));
    } else {
      runApp(root);
    }
  }, (Object error, StackTrace stack) {
    debugPrint('Zoned error: $error\n$stack');
  });
}
