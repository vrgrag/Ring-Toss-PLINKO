import 'package:flutter/material.dart';

import '../config/toss_config.dart';
import '../pipeline/alert_center.dart';
import '../pipeline/beacon.dart';
import '../pipeline/net_pulse.dart';
import '../pipeline/nexus_stash.dart';
import 'backdrop_paths.dart';
import 'neon_pill.dart';
import 'web_portal.dart';

/// Push permission promo, shown once before the WebView on gray flow.
/// Accept triggers the OS dialog; Skip arms a 3-day cooldown. In either
/// case the user is forwarded to the WebPortal afterwards.
///
/// Buttons are horizontally centered on both orientations and NOT
/// wrapped in a landscape SafeArea — a side inset would offset the
/// pair from the artwork's central "Allow notifications" panel.
class NotifyOptIn extends StatefulWidget {
  const NotifyOptIn({
    super.key,
    required this.stash,
    required this.alerts,
    required this.pulse,
    required this.link,
  });

  final NexusStash stash;
  final AlertCenter alerts;
  final NetPulse pulse;
  final String link;

  @override
  State<NotifyOptIn> createState() => _NotifyOptInState();
}

class _NotifyOptInState extends State<NotifyOptIn> {
  @override
  void initState() {
    super.initState();
    Beacon.screen('notify_opt_in');
  }

  Future<void> _accept() async {
    Beacon.event('notify_optin_accept');
    final bool granted = await widget.alerts.requestOsPermission();
    Beacon.tag('notif_permission', granted ? 'granted' : 'denied');
    Beacon.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.stash.writeAlertCooldown(_cooldownTarget());
    }
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    Beacon.event('notify_optin_skip');
    Beacon.tag('notif_permission', 'skipped');
    await widget.stash.writeAlertCooldown(_cooldownTarget());
    if (mounted) _forward();
  }

  int _cooldownTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      TossConfig.alertOptInCooldown;

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => WebPortal(
          link: widget.link,
          stash: widget.stash,
          alerts: widget.alerts,
          pulse: widget.pulse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? BackdropPaths.horizontalNotify
        : BackdropPaths.verticalNotify;

    // Button pair layout.
    // - Portrait: stacked, gap 16 dp.
    // - Landscape: still stacked (safer for narrower vertical space),
    //   but the pills are compact and both centered horizontally.
    final double acceptWidth = landscape
        ? (size.width * 0.34).clamp(220, 380)
        : (size.width * 0.72).clamp(220, 400);
    final double skipWidth = landscape
        ? (size.width * 0.24).clamp(160, 260)
        : (size.width * 0.5).clamp(160, 280);
    final double bottomInset =
        landscape ? size.height * 0.07 : size.height * 0.08;

    final Widget actions = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        NeonPill(
          label: 'ACCEPT',
          compact: landscape,
          width: acceptWidth,
          onTap: _accept,
        ),
        SizedBox(height: landscape ? 10 : 14),
        NeonPillGhost(
          label: 'SKIP',
          compact: landscape,
          width: skipWidth,
          onTap: _skip,
        ),
      ],
    );

    return Scaffold(
      backgroundColor: const Color(0xFF0F0616),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset,
            child: Center(child: actions),
          ),
        ],
      ),
    );
  }
}
