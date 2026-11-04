/// 规则常量的唯一来源。对应 Qt 版 src/core/Rules.h。
import 'types.dart';

class FleetEntry {
  final ShipType type;
  final int count;
  const FleetEntry(this.type, this.count);
}

/// 战舰 4×1 + 巡洋舰 3×2 + 驱逐舰 2×4 + 潜水艇 1×2 = 9 艘，占 20 格。
/// 改玩法只需改这张表：布舰页剩余数、规则页编制表都从这里派生。
const List<FleetEntry> kFleet = <FleetEntry>[
  FleetEntry(ShipType.battleship, 1),
  FleetEntry(ShipType.cruiser, 2),
  FleetEntry(ShipType.destroyer, 4),
  FleetEntry(ShipType.submarine, 2),
];

/// 一次「一同扫射」覆盖的格数。输入框填的是次数，不是格数。
const int kCellsPerVolley = 5;

int initialCount(ShipType type) =>
    kFleet.firstWhere((FleetEntry e) => e.type == type).count;

int totalShipCount() =>
    kFleet.fold<int>(0, (int sum, FleetEntry e) => sum + e.count);
