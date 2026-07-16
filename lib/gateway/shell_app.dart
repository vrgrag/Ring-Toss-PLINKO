import 'package:flutter/material.dart';

import '../config/toss_config.dart';
import '../pipeline/alert_center.dart';
import '../pipeline/hub_portal.dart';
import '../pipeline/net_pulse.dart';
import '../pipeline/nexus_stash.dart';
import '../pipeline/tracker_relay.dart';
import '../theme/app_theme.dart';
import 'boot_stage.dart';

/// Root MaterialApp for the Ring Toss shell. Owns the long-lived
/// bridges and hands them to the boot router. Title mirrors
/// [TossConfig.displayName] so the store listing stays in sync.
class RingTossShellApp extends StatelessWidget {
  const RingTossShellApp({
    super.key,
    required this.stash,
    required this.pulse,
    required this.relay,
    required this.portal,
    required this.alerts,
  });

  final NexusStash stash;
  final NetPulse pulse;
  final TrackerRelay relay;
  final HubPortal portal;
  final AlertCenter alerts;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: TossConfig.displayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      builder: (BuildContext context, Widget? child) {
        ErrorWidget.builder = (FlutterErrorDetails details) {
          return const _RingTossErrorScreen();
        };
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              MediaQuery.of(context).textScaler.scale(1).clamp(0.85, 1.15),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: BootStage(
        stash: stash,
        pulse: pulse,
        relay: relay,
        portal: portal,
        alerts: alerts,
      ),
    );
  }
}

class _RingTossErrorScreen extends StatelessWidget {
  const _RingTossErrorScreen();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0F0616),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: const Text(
        'Something went wrong.\nPlease restart the app.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
