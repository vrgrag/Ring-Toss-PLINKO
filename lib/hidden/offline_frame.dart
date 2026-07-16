import 'package:flutter/material.dart';

import '../pipeline/beacon.dart';
import 'backdrop_paths.dart';
import 'neon_pill.dart';

/// Full-bleed no-connection screen. Uses the orientation-specific
/// backdrop artwork; a single Retry pill overlays the artwork.
///
/// The Retry button is horizontally centered on both orientations and
/// intentionally NOT wrapped in `SafeArea` in landscape — the "No Wi-Fi"
/// panel already sits in the middle of the artwork, so a landscape
/// side-inset would shove the pill off the visual center.
class OfflineFrame extends StatefulWidget {
  const OfflineFrame({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<OfflineFrame> createState() => _OfflineFrameState();
}

class _OfflineFrameState extends State<OfflineFrame> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Beacon.screen('offline');
  }

  Future<void> _retry() async {
    if (_busy) return;
    Beacon.event('offline_retry');
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? BackdropPaths.horizontalNoWifi
        : BackdropPaths.verticalNoWifi;

    // Retry sizing — capped per orientation (gray_part_pitfalls §18).
    // Portrait: ~72% width, capped 220..380 dp.
    // Landscape: ~34% width, never covers the artwork's illustration.
    final double buttonWidth = landscape
        ? (size.width * 0.34).clamp(220, 360)
        : (size.width * 0.72).clamp(220, 380);
    final double bottomInset =
        landscape ? size.height * 0.09 : size.height * 0.07;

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
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset,
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFFFFC94D)),
                      ),
                    )
                  : NeonPill(
                      label: 'RETRY',
                      width: buttonWidth,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
