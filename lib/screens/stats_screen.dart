import 'package:flutter/material.dart';

import '../pipeline/beacon.dart';
import '../services/stats_service.dart';
import '../widgets/game_background.dart';
import '../widgets/neon_button.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  @override
  void initState() {
    super.initState();
    Beacon.screen('stats');
  }

  @override
  Widget build(BuildContext context) {
    final StatsService s = StatsService.instance;
    final double avgMoves = s.levelsCompleted == 0
        ? 0
        : s.totalMoves / s.levelsCompleted;
    return Scaffold(
      body: GameBackground(
        assetPath: 'assets/bg3_asset.webp',
        darken: 0.55,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white),
                    ),
                    const Expanded(
                      child: Text(
                        'STATISTICS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView(
                    children: <Widget>[
                      _StatCard(
                        icon: Icons.stars_rounded,
                        label: 'Current Level',
                        value: '${s.currentLevel}',
                      ),
                      _StatCard(
                        icon: Icons.emoji_events_rounded,
                        label: 'Best Score',
                        value: '${s.bestScore}',
                      ),
                      _StatCard(
                        icon: Icons.query_stats_rounded,
                        label: 'Total Score',
                        value: '${s.totalScore}',
                      ),
                      _StatCard(
                        icon: Icons.flag_rounded,
                        label: 'Levels Completed',
                        value: '${s.levelsCompleted}',
                      ),
                      _StatCard(
                        icon: Icons.local_fire_department_rounded,
                        label: 'Current Streak',
                        value: '${s.currentStreak}',
                      ),
                      _StatCard(
                        icon: Icons.whatshot_rounded,
                        label: 'Best Streak',
                        value: '${s.bestStreak}',
                      ),
                      _StatCard(
                        icon: Icons.touch_app_rounded,
                        label: 'Average Moves',
                        value: avgMoves.toStringAsFixed(1),
                      ),
                    ],
                  ),
                ),
                NeonButton(
                  label: 'RESET PROGRESS',
                  icon: Icons.restart_alt_rounded,
                  color: const Color(0xFFFF3D6E),
                  onPressed: () async {
                    final bool? confirmed = await showDialog<bool>(
                      context: context,
                      builder: (BuildContext ctx) {
                        return AlertDialog(
                          backgroundColor: const Color(0xFF121A2E),
                          title: const Text(
                            'Reset progress?',
                            style: TextStyle(color: Colors.white),
                          ),
                          content: const Text(
                            'All levels and statistics will be cleared. This cannot be undone.',
                            style: TextStyle(color: Colors.white70),
                          ),
                          actions: <Widget>[
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text(
                                'Reset',
                                style: TextStyle(color: Color(0xFFFF3D6E)),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                    if (confirmed == true) {
                      await StatsService.instance.resetProgress();
                      if (mounted) setState(() {});
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: const Color(0xFF00E5FF), size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
