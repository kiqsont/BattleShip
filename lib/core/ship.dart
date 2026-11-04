/// 单艘舰。船体不存格子数组，而由「船头 + 朝向 + 长度」现算。
/// 对应 Qt 版 src/core/Ship.h/.cpp。
import 'types.dart';

class Ship {
  final ShipType type;
  final Coord head;
  final Direction direction;
  int hitCount = 0;

  Ship(this.type, this.head, this.direction);

  int get length => lengthOf(type);
  bool get isSunk => hitCount >= length;

  List<Coord> cells() =>
      List<Coord>.generate(length, (int i) => cellAt(i), growable: false);

  Coord cellAt(int offset) => head.step(direction, offset);

  bool occupies(Coord c) => cells().any((Coord x) => x == c);

  /// 该格不属于本舰时返回 false；重复命中的拦截由 Board.isResolved 负责。
  bool registerHit(Coord c) {
    if (!occupies(c)) return false;
    hitCount++;
    return true;
  }

  void clearHits() => hitCount = 0;
}
