import 'package:flutter/foundation.dart';

import 'level_generator.dart';

enum LevelStatus { playing, won, lost }

class GameController extends ChangeNotifier {
  GameController(this.config)
      : _board = List<int>.of(config.initialBoard),
        _movesUsed = 0,
        _status = LevelStatus.playing;

  final LevelConfig config;
  List<int> _board;
  int _movesUsed;
  LevelStatus _status;
  int _lastTappedIndex = -1;

  List<int> get board => List<int>.unmodifiable(_board);
  int get movesUsed => _movesUsed;
  int get movesLeft => (config.moveLimit - _movesUsed).clamp(0, 1 << 30);
  LevelStatus get status => _status;
  int get lastTappedIndex => _lastTappedIndex;

  int computeScore() {
    if (_status != LevelStatus.won) return 0;
    final int base = config.size * config.size * 25;
    final int moveBonus = movesLeft * 40;
    final int levelBonus = (config.index + 1) * 20;
    return base + moveBonus + levelBonus;
  }

  void tap(int index) {
    if (_status != LevelStatus.playing) return;
    if (index < 0 || index >= _board.length) return;

    _lastTappedIndex = index;
    _applyToggle(index);
    _movesUsed += 1;

    if (_isSolved()) {
      _status = LevelStatus.won;
    } else if (_movesUsed >= config.moveLimit) {
      _status = LevelStatus.lost;
    }
    notifyListeners();
  }

  void reset() {
    _board = List<int>.of(config.initialBoard);
    _movesUsed = 0;
    _status = LevelStatus.playing;
    _lastTappedIndex = -1;
    notifyListeners();
  }

  void _applyToggle(int index) {
    final int size = config.size;
    final int row = index ~/ size;
    final int col = index % size;
    _cycle(index);
    if (row > 0) _cycle(index - size);
    if (row < size - 1) _cycle(index + size);
    if (col > 0) _cycle(index - 1);
    if (col < size - 1) _cycle(index + 1);
  }

  void _cycle(int i) {
    _board[i] = (_board[i] + 1) % config.colorCount;
  }

  bool _isSolved() {
    final int first = _board[0];
    for (final int v in _board) {
      if (v != first) return false;
    }
    return true;
  }
}
