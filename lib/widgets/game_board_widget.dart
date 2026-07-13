import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../theme/app_theme.dart';

class GameBoardWidget extends StatelessWidget {
  const GameBoardWidget({
    super.key,
    required this.controller,
    required this.onTapCell,
  });

  final GameController controller;
  final ValueChanged<int> onTapCell;

  static const List<String> _sphereAssets = <String>[
    'assets/blue_sphere_asset.webp',
    'assets/pink_sphere_asset.webp',
    'assets/yellow_sphere_asset.webp',
    'assets/green_sphere_asset.webp',
    'assets/orange_sphere_asset.webp',
    'assets/purple_sphere_asset.webp',
  ];

  static const List<Color> _colorHints = <Color>[
    Color(0xFF3ED0FF),
    Color(0xFFFF3DAE),
    Color(0xFFFFD84D),
    Color(0xFF6EFF6C),
    Color(0xFFFF9E3D),
    Color(0xFFB362FF),
  ];

  String _sphereFor(int colorIndex) {
    return _sphereAssets[colorIndex % _sphereAssets.length];
  }

  @override
  Widget build(BuildContext context) {
    final int size = controller.config.size;
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Colors.black.withValues(alpha: 0.35),
              Colors.black.withValues(alpha: 0.15),
            ],
          ),
        ),
        child: LayoutBuilder(
          builder: (BuildContext ctx, BoxConstraints c) {
            return GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: size * size,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: size,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemBuilder: (BuildContext ctx, int index) {
                final int color = controller.board[index];
                final bool isLast = index == controller.lastTappedIndex;
                return _TileButton(
                  colorIndex: color,
                  sphereAsset: _sphereFor(color),
                  glowColor:
                      _colorHints[color % _colorHints.length],
                  isLast: isLast,
                  onTap: () => onTapCell(index),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _TileButton extends StatefulWidget {
  const _TileButton({
    required this.colorIndex,
    required this.sphereAsset,
    required this.glowColor,
    required this.isLast,
    required this.onTap,
  });

  final int colorIndex;
  final String sphereAsset;
  final Color glowColor;
  final bool isLast;
  final VoidCallback onTap;

  @override
  State<_TileButton> createState() => _TileButtonState();
}

class _TileButtonState extends State<_TileButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      lowerBound: 0.94,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    await _pulse.animateTo(0.9,
        duration: const Duration(milliseconds: 90), curve: Curves.easeOut);
    _pulse.animateTo(1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.elasticOut);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final String bg = widget.isLast
        ? 'assets/active_game_board_tile_viewed_asset.webp'
        : 'assets/inactive_game_board_tile_asset.webp';
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (BuildContext ctx, Widget? child) {
          return Transform.scale(scale: _pulse.value, child: child);
        },
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: <Widget>[
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: widget.isLast
                    ? NeonShadow.glow(widget.glowColor,
                        blur: 22, spread: 1)
                    : const <BoxShadow>[],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  bg,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext c, Object e, StackTrace? s) => Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder:
                    (Widget child, Animation<double> animation) {
                  return ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  );
                },
                child: Image.asset(
                  widget.sphereAsset,
                  key: ValueKey<int>(widget.colorIndex),
                  fit: BoxFit.contain,
                  errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
                      DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.glowColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
