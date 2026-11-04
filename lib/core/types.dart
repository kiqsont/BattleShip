/// 核心值类型与几何。此文件不依赖 Flutter，可独立单测。
/// 对应 Qt 版 src/core/Types.h。

const int kBoardSize = 10;
const int kCellCount = kBoardSize * kBoardSize;
const int kSideCount = 2;

enum Side { player1, player2 }

int sideIndex(Side side) => side == Side.player1 ? 0 : 1;
Side sideOf(int i) => i == 0 ? Side.player1 : Side.player2;
Side otherSide(Side side) =>
    side == Side.player1 ? Side.player2 : Side.player1;
String sideTitle(Side side) => side == Side.player1 ? 'Player 1' : 'Player 2';

enum ShipType { submarine, destroyer, cruiser, battleship }

const List<ShipType> kAllShipTypes = <ShipType>[
  ShipType.battleship,
  ShipType.cruiser,
  ShipType.destroyer,
  ShipType.submarine,
];

int lengthOf(ShipType type) {
  switch (type) {
    case ShipType.submarine:
      return 1;
    case ShipType.destroyer:
      return 2;
    case ShipType.cruiser:
      return 3;
    case ShipType.battleship:
      return 4;
  }
}

String shipTypeName(ShipType type) {
  switch (type) {
    case ShipType.submarine:
      return '潜水艇';
    case ShipType.destroyer:
      return '驱逐舰';
    case ShipType.cruiser:
      return '巡洋舰';
    case ShipType.battleship:
      return '战舰';
  }
}

/// 船体自 head 沿 direction 延伸 length 格。
enum Direction { up, down, left, right }

/// 方向按钮文案：与 Qt 版不同，这里直接统一为「船体延伸方向」，
/// 不再做 Up/Down 文案对调（那是旧版贴图与枚举语义相反留下的 hack）。
String directionLabel(Direction d) {
  switch (d) {
    case Direction.up:
      return '↑ 向上';
    case Direction.right:
      return '→ 向右';
    case Direction.down:
      return '↓ 向下';
    case Direction.left:
      return '← 向左';
  }
}

Direction nextDirection(Direction d) => Direction.values[(d.index + 1) % 4];

/// 坐标：row 向下递增，col 向右递增。
class Coord {
  final int row;
  final int col;

  const Coord(this.row, this.col);

  bool get isValid =>
      row >= 0 && row < kBoardSize && col >= 0 && col < kBoardSize;
  int get flatIndex => row * kBoardSize + col;

  /// 沿 d 走 n 步，可能越界，调用方须自行校验 isValid。
  Coord step(Direction d, [int n = 1]) {
    switch (d) {
      case Direction.up:
        return Coord(row - n, col);
      case Direction.down:
        return Coord(row + n, col);
      case Direction.left:
        return Coord(row, col - n);
      case Direction.right:
        return Coord(row, col + n);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Coord && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'Coord($row, $col)';
}

enum ShotResult { miss, hit, sunk, alreadyResolved }
enum PlacementError { none, outOfBounds, overlap, noShipAtCoord }

String placementErrorMessage(PlacementError e) {
  switch (e) {
    case PlacementError.none:
      return '';
    case PlacementError.outOfBounds:
      return '超出海域边界';
    case PlacementError.overlap:
      return '与已有舰船重叠';
    case PlacementError.noShipAtCoord:
      return '这一格没有舰船';
  }
}
