/// 一块 10×10 海域。舰船是对象，格子只记「归哪艘船 / 是否已被揭开」。
/// 对应 Qt 版 src/core/Board.h/.cpp。这里不弹任何对话框，错误一律用枚举返回。
import 'rules.dart';
import 'ship.dart';
import 'types.dart';

/// 给 UI 的只读快照。
class CellView {
  final bool occupied;
  final bool resolved;
  final bool isHead;
  final bool sunk;
  final ShipType type;
  final Direction direction;

  const CellView({
    this.occupied = false,
    this.resolved = false,
    this.isHead = false,
    this.sunk = false,
    this.type = ShipType.submarine,
    this.direction = Direction.down,
  });
}

class Board {
  final List<Ship> _ships = <Ship>[];
  final List<int> _owner = List<int>.filled(kCellCount, -1);
  final List<bool> _resolved = List<bool>.filled(kCellCount, false);

  List<Ship> get ships => List<Ship>.unmodifiable(_ships);

  void clear() {
    _ships.clear();
    _owner.fillRange(0, kCellCount, -1);
    _resolved.fillRange(0, kCellCount, false);
  }

  /// 开新局：清空揭开状态与命中计数，保留已布置的舰船。
  void clearResolutions() {
    _resolved.fillRange(0, kCellCount, false);
    for (final Ship s in _ships) {
      s.clearHits();
    }
  }

  int _shipIndexAt(Coord c) => c.isValid ? _owner[c.flatIndex] : -1;

  /// 整体校验（越界 / 重叠）。传入 ignoreShipAt 时，把该格所属的那艘舰
  /// 当成已经让开 —— 拖动已放置的舰换位置时，它自己不能挡住自己。
  PlacementError canPlace(
    ShipType type,
    Coord head,
    Direction direction, {
    Coord? ignoreShipAt,
  }) {
    final int ignoreIndex =
        ignoreShipAt == null ? -1 : _shipIndexAt(ignoreShipAt);
    final Ship candidate = Ship(type, head, direction);
    for (final Coord c in candidate.cells()) {
      if (!c.isValid) return PlacementError.outOfBounds;
      final int owner = _owner[c.flatIndex];
      if (owner >= 0 && owner != ignoreIndex) return PlacementError.overlap;
    }
    return PlacementError.none;
  }

  PlacementError canPlaceIgnoring(
          ShipType type, Coord head, Direction direction, Coord ignoreShipAt) =>
      canPlace(type, head, direction, ignoreShipAt: ignoreShipAt);

  /// 先整体校验再落子，失败不会留下半截船体。
  bool place(ShipType type, Coord head, Direction direction) {
    if (canPlace(type, head, direction) != PlacementError.none) return false;
    final Ship ship = Ship(type, head, direction);
    final int idx = _ships.length;
    _ships.add(ship);
    for (final Coord c in ship.cells()) {
      _owner[c.flatIndex] = idx;
    }
    return true;
  }

  /// 按「该格属于哪艘船」整艘移除，并前移后续下标。
  bool removeShipAt(Coord c) {
    if (!c.isValid) return false;
    final int idx = _owner[c.flatIndex];
    if (idx < 0) return false;
    for (final Coord cell in _ships[idx].cells()) {
      _owner[cell.flatIndex] = -1;
    }
    _ships.removeAt(idx);
    for (int i = 0; i < kCellCount; i++) {
      if (_owner[i] > idx) _owner[i] -= 1;
    }
    return true;
  }

  int placedCount(ShipType type) =>
      _ships.where((Ship s) => s.type == type).length;

  int remainingToPlace(ShipType type) =>
      initialCount(type) - placedCount(type);

  Ship? shipAt(Coord c) {
    final int idx = _shipIndexAt(c);
    return idx >= 0 ? _ships[idx] : null;
  }

  bool hasShipAt(Coord c) => c.isValid && _owner[c.flatIndex] >= 0;

  bool isResolved(Coord c) => c.isValid && _resolved[c.flatIndex];

  ShotResult shoot(Coord c) {
    if (!c.isValid || _resolved[c.flatIndex]) {
      return ShotResult.alreadyResolved;
    }
    _resolved[c.flatIndex] = true;
    final int idx = _owner[c.flatIndex];
    if (idx < 0) return ShotResult.miss;
    final Ship ship = _ships[idx];
    ship.registerHit(c);
    return ship.isSunk ? ShotResult.sunk : ShotResult.hit;
  }

  /// Qt 版空棋盘返回 true，会让「一艘舰都没放就开战」的对局无限换手。
  /// 移植时按知识库 §13.1 的建议修正为空棋盘不算全灭。
  bool allSunk() {
    if (_ships.isEmpty) return false;
    return _ships.every((Ship s) => s.isSunk);
  }

  int sunkCount() => _ships.where((Ship s) => s.isSunk).length;

  CellView view(Coord c) {
    if (!c.isValid) return const CellView();
    final int idx = _owner[c.flatIndex];
    final Ship? ship = idx >= 0 ? _ships[idx] : null;
    return CellView(
      occupied: ship != null,
      resolved: _resolved[c.flatIndex],
      isHead: ship != null && ship.head == c,
      sunk: ship != null && ship.isSunk,
      type: ship?.type ?? ShipType.submarine,
      direction: ship?.direction ?? Direction.down,
    );
  }
}
