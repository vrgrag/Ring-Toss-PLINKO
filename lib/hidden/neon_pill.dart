import 'package:flutter/material.dart';

/// Shared button widget for the hidden (gray) screens. Neon gradient pill
/// tuned to the Ring Toss red/gold artwork — bright enough to sit on top
/// of the dark board illustrations without losing legibility.
class NeonPill extends StatefulWidget {
  const NeonPill({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.gradientStart = const Color(0xFFFF5B3D),
    this.gradientEnd = const Color(0xFFD9174C),
    this.strokeColor = const Color(0xFFFFEED2),
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;
  final Color gradientStart;
  final Color gradientEnd;
  final Color strokeColor;

  @override
  State<NeonPill> createState() => _NeonPillState();
}

class _NeonPillState extends State<NeonPill> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 30,
            vertical: widget.compact ? 12 : 16,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[widget.gradientStart, widget.gradientEnd],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: widget.strokeColor, width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.gradientEnd.withValues(alpha: 0.65),
                blurRadius: 18,
                spreadRadius: 1,
              ),
              const BoxShadow(
                color: Color(0x55000000),
                offset: Offset(0, 5),
                blurRadius: 12,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.compact ? 15 : 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  height: 1.0,
                  shadows: const <Shadow>[
                    Shadow(
                      color: Color(0xCC000000),
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ghosted variant used for the "Skip" action on the notifications screen.
/// Still a real button (per gray_part_pitfalls §12) — same corner radius
/// and stroke as [NeonPill], darker translucent fill.
class NeonPillGhost extends StatefulWidget {
  const NeonPillGhost({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  @override
  State<NeonPillGhost> createState() => _NeonPillGhostState();
}

class _NeonPillGhostState extends State<NeonPillGhost> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 30,
            vertical: widget.compact ? 12 : 16,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: const Color(0xFFFFEED2).withValues(alpha: 0.8),
              width: 2,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: widget.compact ? 15 : 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              height: 1.0,
              shadows: const <Shadow>[
                Shadow(
                  color: Color(0xCC000000),
                  offset: Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
