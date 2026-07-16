import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/level_generator.dart';
import '../pipeline/beacon.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_background.dart';
import '../widgets/game_board_widget.dart';
import '../widgets/neon_button.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.levelIndex});

  final int levelIndex;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameController _controller;
  late int _levelIndex;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _levelIndex = widget.levelIndex.clamp(0, 999);
    _controller = GameController(LevelGenerator.generate(_levelIndex))
      ..addListener(_onStateChanged);
    Beacon.screen('game');
    Beacon.tag('level', '${_levelIndex + 1}');
    Beacon.event('game_start');
  }

  @override
  void dispose() {
    _controller.removeListener(_onStateChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    setState(() {});
    if (_resolving) return;
    if (_controller.status == LevelStatus.won) {
      _resolving = true;
      final int score = _controller.computeScore();
      final int moves = _controller.movesUsed;
      StatsService.instance.registerLevelComplete(
        score: score,
        movesUsed: moves,
        levelIndex: _levelIndex,
      );
      Beacon.event('game_win');
      Beacon.tag('last_win_level', '${_levelIndex + 1}');
      Beacon.tag('last_win_score', '$score');
      WidgetsBinding.instance.addPostFrameCallback((_) => _showWinDialog(score));
    } else if (_controller.status == LevelStatus.lost) {
      _resolving = true;
      StatsService.instance.registerLevelFailed(
        movesUsed: _controller.movesUsed,
      );
      Beacon.event('game_lose');
      Beacon.tag('last_lose_level', '${_levelIndex + 1}');
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLossDialog());
    }
  }

  Future<void> _showWinDialog(int score) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return _ResultDialog(
          title: 'LEVEL COMPLETE',
          subtitle: 'Score: $score',
          accentColor: const Color(0xFF6EFF6C),
          primaryLabel: 'NEXT',
          onPrimary: () {
            Navigator.of(ctx).pop();
            _goToNextLevel();
          },
          secondaryLabel: 'MENU',
          onSecondary: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).maybePop();
          },
        );
      },
    );
  }

  Future<void> _showLossDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return _ResultDialog(
          title: 'OUT OF MOVES',
          subtitle: 'Try again to solve the puzzle.',
          accentColor: const Color(0xFFFF3D6E),
          primaryLabel: 'RETRY',
          onPrimary: () {
            Navigator.of(ctx).pop();
            _restart();
          },
          secondaryLabel: 'MENU',
          onSecondary: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).maybePop();
          },
        );
      },
    );
  }

  void _restart() {
    Beacon.event('game_retry');
    Beacon.tag('level', '${_levelIndex + 1}');
    setState(() {
      _resolving = false;
      _controller.removeListener(_onStateChanged);
      _controller.dispose();
      _controller = GameController(LevelGenerator.generate(_levelIndex))
        ..addListener(_onStateChanged);
    });
  }

  void _goToNextLevel() {
    setState(() {
      _resolving = false;
      _levelIndex += 1;
      _controller.removeListener(_onStateChanged);
      _controller.dispose();
      _controller = GameController(LevelGenerator.generate(_levelIndex))
        ..addListener(_onStateChanged);
    });
    Beacon.event('game_next_level');
    Beacon.tag('level', '${_levelIndex + 1}');
  }

  Future<bool> _confirmExit() async {
    if (_controller.status != LevelStatus.playing || _controller.movesUsed == 0) {
      return true;
    }
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF121A2E),
          title: const Text('Leave level?',
              style: TextStyle(color: Colors.white)),
          content: const Text(
            'Your progress on this level will be lost.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Leave',
                style: TextStyle(color: Color(0xFFFF3D6E)),
              ),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final StatsService stats = StatsService.instance;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final NavigatorState navigator = Navigator.of(context);
        final bool shouldExit = await _confirmExit();
        if (shouldExit && mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        body: GameBackground(
          assetPath: _bgFor(_levelIndex),
          darken: 0.55,
          child: SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: <Widget>[
                  _TopBar(
                    onBack: () async {
                      final NavigatorState navigator = Navigator.of(context);
                      final bool exit = await _confirmExit();
                      if (exit && mounted) navigator.pop();
                    },
                    onRestart: _restart,
                    level: _levelIndex + 1,
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    movesLeft: _controller.movesLeft,
                    moveLimit: _controller.config.moveLimit,
                    bestScore: stats.bestScore,
                    streak: stats.currentStreak,
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Center(
                      child: GameBoardWidget(
                        controller: _controller,
                        onTapCell: _controller.tap,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _HintBar(
                    colorCount: _controller.config.colorCount,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _bgFor(int index) {
    final int mod = index % 3;
    switch (mod) {
      case 0:
        return 'assets/bg1_asset.webp';
      case 1:
        return 'assets/bg2_asset.webp';
      default:
        return 'assets/bg3_asset.webp';
    }
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onBack,
    required this.onRestart,
    required this.level,
  });

  final VoidCallback onBack;
  final VoidCallback onRestart;
  final int level;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _IconChip(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.star_rounded,
                    color: Color(0xFFFFD84D), size: 20),
                const SizedBox(width: 8),
                Text(
                  'LEVEL $level',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    letterSpacing: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        _IconChip(icon: Icons.refresh_rounded, onTap: onRestart),
      ],
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.movesLeft,
    required this.moveLimit,
    required this.bestScore,
    required this.streak,
  });

  final int movesLeft;
  final int moveLimit;
  final int bestScore;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _InfoTile(
            label: 'MOVES',
            value: '$movesLeft/$moveLimit',
            color: AppTheme.accent,
            icon: Icons.touch_app_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _InfoTile(
            label: 'BEST',
            value: '$bestScore',
            color: const Color(0xFFFFD84D),
            icon: Icons.emoji_events_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _InfoTile(
            label: 'STREAK',
            value: '$streak',
            color: const Color(0xFFFF3DAE),
            icon: Icons.local_fire_department_rounded,
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HintBar extends StatelessWidget {
  const _HintBar({required this.colorCount});

  final int colorCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          const Icon(Icons.lightbulb_outline_rounded,
              color: Color(0xFFFFD84D), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tap a tile to cycle its color and the four adjacent tiles. Make the whole board a single color.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppTheme.accent.withValues(alpha: 0.5)),
            ),
            child: Text(
              '$colorCount COLORS',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultDialog extends StatelessWidget {
  const _ResultDialog({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  final String title;
  final String subtitle;
  final Color accentColor;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1728),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: accentColor.withValues(alpha: 0.55)),
          boxShadow: NeonShadow.glow(accentColor, blur: 32),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accentColor,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 22),
            NeonButton(
              label: primaryLabel,
              color: accentColor,
              onPressed: onPrimary,
            ),
            const SizedBox(height: 10),
            NeonButton(
              label: secondaryLabel,
              color: const Color(0xFF7A5CFF),
              onPressed: onSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
