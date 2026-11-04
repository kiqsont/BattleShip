import '../core/ship.dart';
import '../core/types.dart';

/// 一次拖放的载荷，对应 Qt 版 `ShipDrag::HullPayload`。
///
/// 两种来源共用一个类型，棋盘上所有 DragTarget 才能同时接住：
/// - 从按钮拖来的新舰：[fromHead] 为 null，落点格就是船头。
/// - 从棋盘拖起的已放置舰：带 [fromHead]（原船头）和 [grabOffset]
///   （手指按住的是舰体第几格，0 = 船头）。
///
/// 抓哪儿放哪儿：放下时被抓的那一格落在目标格，据此反推新船头，
/// 与 Qt 版 `hullHeadForDrop` 完全一致。舰的方向拖动期间保持不变。
class ShipDrag {
  const ShipDrag({
    required this.type,
    required this.direction,
    this.fromHead,
    this.grabOffset = 0,
  });

  /// 从棋盘上已放置的舰拖起。[grabbed] 是手指按下的那一格。
  static ShipDrag fromShip(Ship ship, Coord grabbed) {
    final int offset = ship.cells().indexWhere((Coord c) => c == grabbed);
    return ShipDrag(
      type: ship.type,
      direction: ship.direction,
      fromHead: ship.head,
      grabOffset: offset < 0 ? 0 : offset,
    );
  }

  final ShipType type;
  final Direction direction;

  /// 非空 = 这是从棋盘拖起的已有舰；移动时要把它自己从重叠校验里排除。
  final Coord? fromHead;
  final int grabOffset;

  bool get fromBoard => fromHead != null;

  /// [dropCell] 是手指松开的格子，返回这艘舰应该落在哪作船头。
  Coord headForDrop(Coord dropCell) => switch (direction) {
        Direction.down =>
          Coord(dropCell.row - grabOffset, dropCell.col),
        Direction.up =>
          Coord(dropCell.row + grabOffset, dropCell.col),
        Direction.right =>
          Coord(dropCell.row, dropCell.col - grabOffset),
        Direction.left =>
          Coord(dropCell.row, dropCell.col + grabOffset),
      };
}
