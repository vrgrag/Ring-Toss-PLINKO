import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GameBackground extends StatelessWidget {
  const GameBackground({
    super.key,
    required this.child,
    this.assetPath = 'assets/bg1_asset.webp',
    this.darken = 0.35,
  });

  final Widget child;
  final String assetPath;
  final double darken;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          assetPath,
          fit: BoxFit.cover,
          errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
              Container(color: AppTheme.background),
        ),
        Container(color: Colors.black.withValues(alpha: darken)),
        child,
      ],
    );
  }
}
