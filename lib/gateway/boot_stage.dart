import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hidden/backdrop_paths.dart';
import '../hidden/notify_opt_in.dart';
import '../hidden/offline_frame.dart';
import '../hidden/web_portal.dart';
import '../model/portal_reply.dart';
import '../model/route_mode.dart';
import '../pipeline/alert_center.dart';
import '../pipeline/beacon.dart';
import '../pipeline/hub_portal.dart';
import '../pipeline/net_pulse.dart';
import '../pipeline/nexus_stash.dart';
import '../pipeline/tracker_relay.dart';
import '../screens/main_menu_screen.dart';
import '../services/stats_service.dart';

// BootStage — first screen after `runApp`.
// -----------------------------------------------------------
// Runs the state machine documented in .cursor/rules/android_gray_guide.md
// §"Gray Flow State Machine". Renders an orientation-aware loading
// backdrop with a cycling "Loading…" caption + progress bar while the
// pipeline resolves attribution and queries the portal.
//
// First-launch offline invariant: if the device has NO reachable
// connection on the very first launch, the offline frame is pushed
// synchronously BEFORE any AppsFlyer / Firebase call. Retry then
// restarts the full pipeline through this screen again.
// -----------------------------------------------------------

class BootStage extends StatefulWidget {
  const BootStage({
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
  State<BootStage> createState() => _BootStageState();
}

class _BootStageState extends State<BootStage>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.alerts.onTokenRotated = _repostToken;
    Beacon.screen('loading');
    _run();
  }

  @override
  void dispose() {
    widget.alerts.onTokenRotated = null;
    _dots.dispose();
    super.dispose();
  }

  void _bump(double v) {
    if (!mounted) return;
    setState(() => _progress = v);
  }

  Future<void> _run() async {
    await widget.alerts.spin();
    _bump(0.2);

    switch (widget.stash.readRoute()) {
      case RouteMode.arcade:
        await _routeArcade(initialBump: 0.4);
        break;
      case RouteMode.portal:
        await _routeReturningPortal();
        break;
      case RouteMode.unset:
        await _routeFirstBoot();
        break;
    }
  }

  Future<void> _routeFirstBoot() async {
    if (!await widget.pulse.probeAlive()) {
      _routeOffline();
      return;
    }
    _bump(0.4);

    await widget.relay.arm();
    await Future.wait<void>(<Future<void>>[
      widget.relay.awaitInstallBits(),
      widget.relay.awaitDeepBits(),
    ]);
    _bump(0.7);

    final PortalReply reply = await _askPortal();
    if (reply.allowed && reply.hasLink) {
      await widget.stash.writeRoute(RouteMode.portal);
      _bump(1.0);
      await _settle();
      _routePortal(reply.link!);
    } else {
      // NB: only a successful HTTP verdict commits offline permanently.
      // Any other failure keeps mode unset so a later retry can succeed.
      if (reply.note == null || !reply.note!.startsWith('http-')) {
        // network/timeout — do not commit offline, keep mode unset.
      }
      await widget.stash.writeRoute(RouteMode.arcade);
      await _routeArcade(initialBump: 0.85);
    }
  }

  Future<void> _routeReturningPortal() async {
    if (!await widget.pulse.probeAlive()) {
      _bump(1.0);
      _routeOffline();
      return;
    }
    _bump(0.4);

    final String? deferred = await widget.stash.pluckDeferredLink();
    if (deferred != null) {
      Beacon.event('route_push_link');
      _bump(1.0);
      await _settle();
      _routePortal(deferred);
      return;
    }

    final String? cached = await widget.stash.readSavedLink();

    await widget.relay.arm();
    await Future.wait<void>(<Future<void>>[
      widget.relay.awaitInstallBits(seconds: 10),
      widget.relay.awaitDeepBits(),
    ]);
    _bump(0.7);

    final PortalReply reply = await _askPortal();
    _bump(1.0);
    await _settle();

    if (reply.allowed && reply.hasLink) {
      _routePortal(reply.link!);
    } else if (cached != null) {
      Beacon.event('route_cached_link');
      _routePortal(cached);
    } else {
      _routeOffline();
    }
  }

  Future<PortalReply> _askPortal() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.relay.composeGatewayBody(
      locale: locale,
      pushToken: widget.alerts.token,
    );
    Beacon.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.portal.query(body);
  }

  void _repostToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.relay.composeGatewayBody(
      locale: locale,
      pushToken: token,
    );
    widget.portal.query(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  Future<void> _routeArcade({required double initialBump}) async {
    Beacon.tag('run_mode', 'native');
    Beacon.event('route_native');
    _bump(initialBump);
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Load persisted stats before the menu queries them.
    try {
      await StatsService.instance.load();
    } catch (_) {}
    _bump(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (BuildContext ctx, Animation<double> a, _) =>
            FadeTransition(opacity: a, child: const MainMenuScreen()),
      ),
    );
  }

  void _routePortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    Beacon.tag('run_mode', 'web');
    Beacon.event('route_web');
    if (widget.stash.shouldOfferAlertOptIn()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NotifyOptIn(
            stash: widget.stash,
            alerts: widget.alerts,
            pulse: widget.pulse,
            link: link,
          ),
        ),
      );
    } else {
      Beacon.tag(
        'notif_permission',
        widget.stash.isAlertGranted()
            ? 'granted'
            : widget.stash.isAlertOsBlocked()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => WebPortal(
            link: link,
            stash: widget.stash,
            alerts: widget.alerts,
            pulse: widget.pulse,
          ),
        ),
      );
    }
  }

  void _routeOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Beacon.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineFrame(
          onRetryBuild: (_) => BootStage(
            stash: widget.stash,
            pulse: widget.pulse,
            relay: widget.relay,
            portal: widget.portal,
            alerts: widget.alerts,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? BackdropPaths.horizontalLoading
        : BackdropPaths.verticalLoading;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F0616),
        body: IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(bg, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Colors.transparent, Color(0x99000000)],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(34, 0, 34, 48),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _dots,
                        builder: (BuildContext context, _) {
                          final int n = (_dots.value * 4).floor() % 4;
                          return Text(
                            'Loading${'.' * n}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                              height: 1.0,
                              shadows: <Shadow>[
                                Shadow(
                                  color: Color(0xCC000000),
                                  offset: Offset(0, 2),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      _NeonProgressBar(value: _progress),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeonProgressBar extends StatelessWidget {
  const _NeonProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Container(
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xAA000000),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFFFEED2).withValues(alpha: 0.85),
              width: 2,
            ),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[
                    Color(0xFFFFD84D),
                    Color(0xFFFF5B3D),
                    Color(0xFFD9174C),
                  ],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x77FF5B3D),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
