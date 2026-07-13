import 'dart:math';

class LevelConfig {
  const LevelConfig({
    required this.index,
    required this.size,
    required this.colorCount,
    required this.moveLimit,
    required this.initialBoard,
    required this.shuffleTaps,
  });

  final int index;
  final int size;
  final int colorCount;
  final int moveLimit;
  final List<int> initialBoard;
  final int shuffleTaps;

  int get totalCells => size * size;
}

class LevelGenerator {
  LevelGenerator._();

  static LevelConfig generate(int levelIndex) {
    final int size = _sizeForLevel(levelIndex);
    final int colorCount = _colorsForLevel(levelIndex);
    final int shuffleTaps = _shuffleTapsForLevel(levelIndex, size);
    final int cells = size * size;

    final Random rng = Random(levelIndex * 9973 + 17);

    final int solvedColor = rng.nextInt(colorCount);
    final List<int> board = List<int>.filled(cells, solvedColor);

    for (int i = 0; i < shuffleTaps; i++) {
      final int idx = rng.nextInt(cells);
      _applyToggle(board, size, colorCount, idx);
    }

    if (_isSolved(board)) {
      final int idx = rng.nextInt(cells);
      _applyToggle(board, size, colorCount, idx);
    }

    final int moveLimit = _moveLimitForLevel(levelIndex, shuffleTaps);

    return LevelConfig(
      index: levelIndex,
      size: size,
      colorCount: colorCount,
      moveLimit: moveLimit,
      initialBoard: board,
      shuffleTaps: shuffleTaps,
    );
  }

  static int _sizeForLevel(int levelIndex) {
    if (levelIndex < 2) return 3;
    if (levelIndex < 6) return 4;
    if (levelIndex < 14) return 5;
    return 6;
  }

  static int _colorsForLevel(int levelIndex) {
    if (levelIndex < 2) return 2;
    if (levelIndex < 5) return 3;
    if (levelIndex < 10) return 4;
    if (levelIndex < 18) return 5;
    return 6;
  }

  static int _shuffleTapsForLevel(int levelIndex, int size) {
    final int base = (size * size * 0.4).round();
    final int extra = (levelIndex * 0.6).round();
    return (base + extra).clamp(2, size * size * 2);
  }

  static int _moveLimitForLevel(int levelIndex, int shuffleTaps) {
    // Give the player a modest buffer above the minimum theoretical count.
    final int buffer = 3 + (levelIndex ~/ 3).clamp(0, 8);
    return (shuffleTaps + buffer).clamp(4, 999);
  }

  static void _applyToggle(
    List<int> board,
    int size,
    int colors,
    int index,
  ) {
    final int row = index ~/ size;
    final int col = index % size;
    _cycle(board, index, colors);
    if (row > 0) _cycle(board, index - size, colors);
    if (row < size - 1) _cycle(board, index + size, colors);
    if (col > 0) _cycle(board, index - 1, colors);
    if (col < size - 1) _cycle(board, index + 1, colors);
  }

  static void _cycle(List<int> board, int i, int colors) {
    board[i] = (board[i] + 1) % colors;
  }

  static bool _isSolved(List<int> board) {
    final int first = board[0];
    for (final int v in board) {
      if (v != first) return false;
    }
    return true;
  }
}
