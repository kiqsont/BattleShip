/// 一块 10×10 海域。舰船是对象，格子只记「归哪艘船 / 是否已被揭开」。
/// 对应 Qt 版 src/core/Board.h/.cpp。这里不弹任何对话框，错误一律用枚举返回。
import 'rules.dart';
import 'ship.dart';
import 'types.dart';

/// 给 UI 的只读快照。
class CellView {
  final bool occupied;
  final bool resolved;

  /// 该格是否由「一同扫射」揭开。对齐 Qt 版 Board.h 的 `CellView::volley`：
  /// 为真时界面一律画遮盖图，不看命中 / 落空 / 击沉，也不暴露舰型。
  final bool volley;

  /// 这一格所属那轮一同扫射**一共命中了几格**，写在灰圈中央。
  /// 只报总数、不报本格结果，所以仍然看不出哪格命中。
  /// -1 = 不是齐射格；0 表示那一轮一发未中。
  final int volleyHits;
  final bool isHead;
  final bool sunk;
  final ShipType type;
  final Direction direction;

  const CellView({
    this.occupied = false,
    this.resolved = false,
    this.volley = false,
    this.volleyHits = -1,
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

  /// 每格是否由一同扫射揭开（对应 Qt 版 Board::m_volley）。
  /// 只要为真，界面就用统一的灰色圆圈盖住，看不出这一格到底命中了没有；
  /// 圈里只写这一轮的总命中数。
  final List<bool> _volley = List<bool>.filled(kCellCount, false);

  /// 每格所属那一轮齐射的命中总数，画在灰圈中央。
  /// -1 = 非齐射格，-2 = 本轮刚揭开、数字待写入；>=0 是已定稿的数字。
  final List<int> _volleyHits = List<int>.filled(kCellCount, -1);
  static const int _volleyHitsPending = -2;

  List<Ship> get ships => List<Ship>.unmodifiable(_ships);

  void clear() {
    _ships.clear();
    _owner.fillRange(0, kCellCount, -1);
    _resolved.fillRange(0, kCellCount, false);
    _volley.fillRange(0, kCellCount, false);
    _volleyHits.fillRange(0, kCellCount, -1);
  }

  /// 开新局：清空揭开状态、齐射遮盖与命中计数，保留已布置的舰船。
  void clearResolutions() {
    _resolved.fillRange(0, kCellCount, false);
    _volley.fillRange(0, kCellCount, false);
    _volleyHits.fillRange(0, kCellCount, -1);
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

  /// 单发：揭开该格，界面按命中 / 落空 / 舰型显示内容。
  ShotResult shoot(Coord c) => _applyShot(c, false);

  /// 一同扫射：揭开该格并打上「齐射遮盖」标记。界面一律用灰色圆圈盖住，
  /// 不区分命中、击沉还是落空，也不暴露舰型（与 Qt 版 shootVolley 一致）。
  /// 圈内数字要等整轮打完才知道，先置 pending，由 [markVolleyHits] 定稿。
  ShotResult shootVolley(Coord c) => _applyShot(c, true);

  ShotResult _applyShot(Coord c, bool byVolley) {
    if (!c.isValid || _resolved[c.flatIndex]) {
      return ShotResult.alreadyResolved;
    }
    _resolved[c.flatIndex] = true;
    _volley[c.flatIndex] = byVolley;
    _volleyHits[c.flatIndex] = byVolley ? _volleyHitsPending : -1;
    final int idx = _owner[c.flatIndex];
    if (idx < 0) return ShotResult.miss;
    final Ship ship = _ships[idx];
    ship.registerHit(c);
    return ship.isSunk ? ShotResult.sunk : ShotResult.hit;
  }

  /// 一轮齐射打完后，把本轮命中总数写进这一轮每个灰圈。
  /// 只定稿仍为 pending 的格子，因此棋盘上**历史各轮的数字互不覆盖**：
  /// 第一轮命中 2、第二轮命中 0，两组圈分别显示 2 和 0。
  void markVolleyHits(Iterable<Coord> coords, int hits) {
    for (final Coord c in coords) {
      if (!c.isValid) continue;
      final int i = c.flatIndex;
      if (_volley[i] && _volleyHits[i] == _volleyHitsPending) {
        _volleyHits[i] = hits;
      }
    }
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
      volley: _volley[c.flatIndex],
      volleyHits: _volley[c.flatIndex] && _volleyHits[c.flatIndex] >= 0
          ? _volleyHits[c.flatIndex]
          : -1,
      isHead: ship != null && ship.head == c,
      sunk: ship != null && ship.isSunk,
      type: ship?.type ?? ShipType.submarine,
      direction: ship?.direction ?? Direction.down,
    );
  }
}
