import 'package:flutter/material.dart';

import '../pipeline/beacon.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_background.dart';
import '../widgets/neon_button.dart';
import 'game_screen.dart';
import 'stats_screen.dart';
import 'web_view_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  @override
  void initState() {
    super.initState();
    StatsService.instance.addListener(_onStats);
    Beacon.screen('menu');
  }

  @override
  void dispose() {
    StatsService.instance.removeListener(_onStats);
    super.dispose();
  }

  void _onStats() {
    if (mounted) setState(() {});
  }

  Future<void> _openGame() async {
    Beacon.event('menu_play_tap');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(levelIndex: StatsService.instance.currentLevel - 1),
      ),
    );
    if (mounted) {
      Beacon.screen('menu');
      setState(() {});
    }
  }

  Future<void> _openWebPage(String title, String url) async {
    Beacon.event('menu_open_web');
    Beacon.tag('menu_web_target', title);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebViewScreen(title: title, url: url),
      ),
    );
    if (mounted) Beacon.screen('menu');
  }

  @override
  Widget build(BuildContext context) {
    final StatsService stats = StatsService.instance;
    return Scaffold(
      body: GameBackground(
        assetPath: 'assets/bg2_asset.webp',
        darken: 0.55,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 12),
                _Header(),
                const SizedBox(height: 18),
                _StatsPreview(stats: stats),
                const Spacer(),
                NeonButton(
                  label: stats.currentLevel > 1 ? 'CONTINUE' : 'PLAY',
                  icon: Icons.play_arrow_rounded,
                  onPressed: _openGame,
                ),
                const SizedBox(height: 12),
                NeonButton(
                  label: 'STATISTICS',
                  icon: Icons.bar_chart_rounded,
                  color: AppTheme.accentSecondary,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StatsScreen(),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: NeonButton(
                        label: 'PRIVACY',
                        icon: Icons.privacy_tip_outlined,
                        color: const Color(0xFF7A5CFF),
                        onPressed: () => _openWebPage(
                          'Privacy Policy',
                          'https://rinngtoss.com/privacy-policy.html',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: NeonButton(
                        label: 'SUPPORT',
                        icon: Icons.support_agent_rounded,
                        color: const Color(0xFF00E5FF),
                        onPressed: () => _openWebPage(
                          'Support',
                          'https://rinngtoss.com/support.html',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1,
            ),
            gradient: LinearGradient(
              colors: <Color>[
                Colors.black.withValues(alpha: 0.35),
                Colors.black.withValues(alpha: 0.05),
              ],
            ),
          ),
          child: AspectRatio(
            aspectRatio: 3.2,
            child: Image.asset(
              'assets/Game_Name.webp',
              fit: BoxFit.contain,
              errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
                  const Text(
                'RING TOSS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsPreview extends StatelessWidget {
  const _StatsPreview({required this.stats});

  final StatsService stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _StatItem(label: 'LEVEL', value: '${stats.currentLevel}'),
          _StatItem(label: 'BEST', value: '${stats.bestScore}'),
          _StatItem(label: 'STREAK', value: '${stats.bestStreak}'),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}
