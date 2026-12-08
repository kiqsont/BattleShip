/// 舰队存量汇总。对应 Qt 版 `src/core/FleetSummary.h/.cpp`。
///
/// 「对局情况」条卡 / 面板 / 放大浮窗都只读这里的数据：逐舰给出长度与命中格数，
/// 再折算成每方的 `total / remaining / sunk / hitCells`。
/// 纯函数、不依赖 Flutter，也不碰 [Board] 之外的任何状态 —— 打开面板不会推进回合、
/// 不会清空选格、不会写任何对局数据。
import 'board.dart';
import 'rules.dart';
import 'ship.dart';
import 'types.dart';

/// 一艘舰的只读快照：种类、长度、已命中格数。
/// 面板只关心「还剩几格没被打中」，因此不暴露坐标与朝向。
class ShipLine {
  const ShipLine({
    required this.type,
    required this.length,
    required this.hits,
  });

  final ShipType type;
  final int length;
  final int hits;

  bool get isSunk => length > 0 && hits >= length;

  /// 尚未被击中的格数，供「受创但不沉」的条码判断用。
  int get intact => length - hits;
}

/// 一方舰队的存量统计。纯数据，不含任何界面依赖。
class SideFleet {
  const SideFleet({
    required this.ships,
    required this.total,
    required this.remaining,
    required this.sunk,
    required this.hitCells,
  });

  /// 按编制表顺序（战舰 → 巡洋舰 → 驱逐舰 → 潜水艇）；同型舰保持布舰顺序。
  final List<ShipLine> ships;

  /// 实际部署的舰数（正常开局等于编制 9）。
  final int total;

  /// 尚未击沉的舰数。
  final int remaining;

  /// 已击沉舰数。
  final int sunk;

  /// 所有舰被命中的格子总数。
  final int hitCells;

  /// 编制总数（本局开打时双方各应有几艘）。
  int get complement => totalShipCount();

  bool get isEmpty => ships.isEmpty;

  List<ShipLine> ofType(ShipType type) =>
      ships.where((ShipLine line) => line.type == type).toList(growable: false);

  int countOf(ShipType type) => ofType(type).length;
}

/// 编制表里的排序权重：战舰、巡洋舰、驱逐舰、潜水艇。
/// 枚举值是反过来的（submarine = 0），所以不能直接按类型值排。
int fleetRank(ShipType type) => kAllShipTypes.indexOf(type);

/// 从棋盘折算存量。只读，不修改任何状态、不触发任何信号。
///
/// 排序用「类型权重 + 原下标」双键，等价于 Qt 的 `std::stable_sort`：
/// 同型舰之间仍按布舰顺序排列，条码每次刷新都不会跳位。
SideFleet summarizeFleet(Board board) {
  final List<Ship> ships = board.ships;
  final List<ShipLine> lines = <ShipLine>[];
  int hits = 0;
  int sunk = 0;

  for (final Ship ship in ships) {
    lines.add(ShipLine(
      type: ship.type,
      length: ship.length,
      hits: ship.hitCount,
    ));
    hits += ship.hitCount;
    if (ship.isSunk) sunk += 1;
  }

  final List<int> order = List<int>.generate(lines.length, (int i) => i);
  order.sort((int a, int b) {
    final int ra = fleetRank(lines[a].type);
    final int rb = fleetRank(lines[b].type);
    return ra != rb ? ra.compareTo(rb) : a.compareTo(b);
  });

  return SideFleet(
    ships: List<ShipLine>.unmodifiable(order.map((int i) => lines[i])),
    total: lines.length,
    remaining: lines.length - sunk,
    sunk: sunk,
    hitCells: hits,
  );
}
