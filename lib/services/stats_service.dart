import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StatsService extends ChangeNotifier {
  StatsService._();

  static final StatsService instance = StatsService._();

  static const String _kCurrentLevel = 'stats.currentLevel';
  static const String _kBestScore = 'stats.bestScore';
  static const String _kTotalScore = 'stats.totalScore';
  static const String _kLevelsCompleted = 'stats.levelsCompleted';
  static const String _kCurrentStreak = 'stats.currentStreak';
  static const String _kBestStreak = 'stats.bestStreak';
  static const String _kTotalMoves = 'stats.totalMoves';

  int currentLevel = 1;
  int bestScore = 0;
  int totalScore = 0;
  int levelsCompleted = 0;
  int currentStreak = 0;
  int bestStreak = 0;
  int totalMoves = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      currentLevel = prefs.getInt(_kCurrentLevel) ?? 1;
      bestScore = prefs.getInt(_kBestScore) ?? 0;
      totalScore = prefs.getInt(_kTotalScore) ?? 0;
      levelsCompleted = prefs.getInt(_kLevelsCompleted) ?? 0;
      currentStreak = prefs.getInt(_kCurrentStreak) ?? 0;
      bestStreak = prefs.getInt(_kBestStreak) ?? 0;
      totalMoves = prefs.getInt(_kTotalMoves) ?? 0;
    } catch (e) {
      debugPrint('StatsService.load error: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kCurrentLevel, currentLevel);
      await prefs.setInt(_kBestScore, bestScore);
      await prefs.setInt(_kTotalScore, totalScore);
      await prefs.setInt(_kLevelsCompleted, levelsCompleted);
      await prefs.setInt(_kCurrentStreak, currentStreak);
      await prefs.setInt(_kBestStreak, bestStreak);
      await prefs.setInt(_kTotalMoves, totalMoves);
    } catch (e) {
      debugPrint('StatsService.persist error: $e');
    }
  }

  Future<void> registerLevelComplete({
    required int score,
    required int movesUsed,
    required int levelIndex,
  }) async {
    levelsCompleted += 1;
    totalScore += score;
    totalMoves += movesUsed;
    currentStreak += 1;
    if (currentStreak > bestStreak) bestStreak = currentStreak;
    if (score > bestScore) bestScore = score;
    if (levelIndex + 1 > currentLevel) currentLevel = levelIndex + 1;
    notifyListeners();
    await _persist();
  }

  Future<void> registerLevelFailed({required int movesUsed}) async {
    totalMoves += movesUsed;
    currentStreak = 0;
    notifyListeners();
    await _persist();
  }

  Future<void> resetProgress() async {
    currentLevel = 1;
    bestScore = 0;
    totalScore = 0;
    levelsCompleted = 0;
    currentStreak = 0;
    bestStreak = 0;
    totalMoves = 0;
    notifyListeners();
    await _persist();
  }
}
