import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import 'main_menu_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const List<String> _assetsToPreload = <String>[
    'assets/Vertical_Loading_Screen.webp',
    'assets/Horizontal_Loading_Screen.webp',
    'assets/Game_Name.webp',
    'assets/Icon.png',
    'assets/bg1_asset.webp',
    'assets/bg2_asset.webp',
    'assets/bg3_asset.webp',
    'assets/inactive_game_board_tile_asset.webp',
    'assets/active_game_board_tile_viewed_asset.webp',
    'assets/blue_sphere_asset.webp',
    'assets/green_sphere_asset.webp',
    'assets/orange_sphere_asset.webp',
    'assets/pink_sphere_asset.webp',
    'assets/purple_sphere_asset.webp',
    'assets/yellow_sphere_asset.webp',
    'assets/cyan_ring_asset.webp',
    'assets/pink_ring_asset.webp',
    'assets/purple_ring_asset.webp',
  ];

  double _progress = 0.0;
  int _dotsCount = 1;
  Timer? _dotsTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _dotsTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted) return;
      setState(() {
        _dotsCount = _dotsCount >= 3 ? 1 : _dotsCount + 1;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startBoot();
    });
  }

  @override
  void dispose() {
    _dotsTimer?.cancel();
    super.dispose();
  }

  Future<void> _startBoot() async {
    final int total = _assetsToPreload.length + 3;
    int done = 0;

    void tick() {
      done++;
      if (!mounted) return;
      setState(() {
        _progress = (done / total).clamp(0.0, 1.0);
      });
    }

    try {
      await StatsService.instance.load();
      tick();
    } catch (_) {
      tick();
    }

    for (final String path in _assetsToPreload) {
      try {
        if (!mounted) return;
        // ignore: use_build_context_synchronously
        await precacheImage(AssetImage(path), context);
      } catch (_) {
        // Non-fatal - continue.
      }
      tick();
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }

    await WidgetsBinding.instance.endOfFrame;
    tick();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    tick();

    if (!mounted || _navigated) return;
    _navigated = true;

    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    if (!mounted) return;
    final NavigatorState navigator = Navigator.of(context);
    await navigator.pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (BuildContext ctx, Animation<double> anim, Animation<double> secAnim) => FadeTransition(
          opacity: anim,
          child: const MainMenuScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: LayoutBuilder(
        builder: (BuildContext ctx, BoxConstraints constraints) {
          final bool isPortrait = constraints.maxHeight >= constraints.maxWidth;
          final String bg = isPortrait
              ? 'assets/Vertical_Loading_Screen.webp'
              : 'assets/Horizontal_Loading_Screen.webp';

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                bg,
                fit: BoxFit.cover,
                errorBuilder: (BuildContext ctx, Object err, StackTrace? st) =>
                    Container(color: AppTheme.background),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPortrait ? 32 : 80,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _LoadingLabel(dots: _dotsCount),
                      const SizedBox(height: 14),
                      _ProgressBar(progress: _progress),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${(_progress * 100).clamp(0, 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      SizedBox(height: isPortrait ? 24 : 8),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingLabel extends StatelessWidget {
  const _LoadingLabel({required this.dots});

  final int dots;

  @override
  Widget build(BuildContext context) {
    final String suffix = '.' * dots;
    return Text(
      'Loading$suffix',
      style: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: 2.0,
        shadows: <Shadow>[
          Shadow(
            color: AppTheme.accent.withValues(alpha: 0.8),
            blurRadius: 14,
          ),
          const Shadow(color: Colors.black, blurRadius: 4),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 18,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.35),
            width: 1.2,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: LayoutBuilder(
          builder: (BuildContext ctx, BoxConstraints c) {
            return Stack(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                  width: c.maxWidth * progress,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: <Color>[
                        Color(0xFF00E5FF),
                        Color(0xFF7A5CFF),
                        Color(0xFFFF3DFF),
                      ],
                    ),
                    boxShadow: NeonShadow.glow(AppTheme.accent, blur: 16),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
