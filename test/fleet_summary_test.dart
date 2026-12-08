import 'package:flutter_test/flutter_test.dart';

import 'package:battleship_app/core/board.dart';
import 'package:battleship_app/core/fleet_summary.dart';
import 'package:battleship_app/core/types.dart';

/// 「对局情况」的取数口径回归。对齐 Qt 版 `tests/tst_fleet.cpp` 的六个用例：
/// 空盘 / 满编 / 排序 / 击沉 / 受创 / 全沉。
/// 这里只测 core 纯函数，不碰 UI，也不改任何对局状态。
void main() {
  // 标准编制：战舰 4×1、巡洋舰 3×2、驱逐舰 2×4、潜水艇 1×2 = 9 艘 / 20 格。
  const List<Coord> battleship = <Coord>[
    Coord(0, 0),
    Coord(0, 1),
    Coord(0, 2),
    Coord(0, 3),
  ];
  const List<Coord> cruiserA = <Coord>[Coord(2, 0), Coord(2, 1), Coord(2, 2)];
  const List<Coord> cruiserB = <Coord>[Coord(2, 4), Coord(2, 5), Coord(2, 6)];
  const List<Coord> destroyerA = <Coord>[Coord(4, 0), Coord(4, 1)];
  const List<Coord> destroyerB = <Coord>[Coord(4, 2), Coord(4, 3)];
  const List<Coord> destroyerC = <Coord>[Coord(4, 4), Coord(4, 5)];
  const List<Coord> destroyerD = <Coord>[Coord(4, 6), Coord(4, 7)];
  const List<Coord> submarineA = <Coord>[Coord(6, 0)];
  const List<Coord> submarineB = <Coord>[Coord(6, 2)];

  Board fullFleet() {
    final Board board = Board();
    board.place(ShipType.battleship, const Coord(0, 0), Direction.right);
    board.place(ShipType.cruiser, const Coord(2, 0), Direction.right);
    board.place(ShipType.cruiser, const Coord(2, 4), Direction.right);
    board.place(ShipType.destroyer, const Coord(4, 0), Direction.right);
    board.place(ShipType.destroyer, const Coord(4, 2), Direction.right);
    board.place(ShipType.destroyer, const Coord(4, 4), Direction.right);
    board.place(ShipType.destroyer, const Coord(4, 6), Direction.right);
    board.place(ShipType.submarine, const Coord(6, 0), Direction.down);
    board.place(ShipType.submarine, const Coord(6, 2), Direction.down);
    return board;
  }

  test('空盘：全是 0，一架条码都不画', () {
    final SideFleet fleet = summarizeFleet(Board());

    expect(fleet.ships, isEmpty);
    expect(fleet.total, 0);
    expect(fleet.remaining, 0);
    expect(fleet.sunk, 0);
    expect(fleet.hitCells, 0);
    expect(fleet.isEmpty, isTrue);
    // 分母仍然是编制 9：空盘也要能显示 0/9，而不是 0/0。
    expect(fleet.complement, 9);
  });

  test('满编未受创：9 艘齐全、0 沉、0 中弹', () {
    final SideFleet fleet = summarizeFleet(fullFleet());

    expect(fleet.total, 9);
    expect(fleet.remaining, 9);
    expect(fleet.sunk, 0);
    expect(fleet.hitCells, 0);
    expect(fleet.countOf(ShipType.battleship), 1);
    expect(fleet.countOf(ShipType.cruiser), 2);
    expect(fleet.countOf(ShipType.destroyer), 4);
    expect(fleet.countOf(ShipType.submarine), 2);
    for (final ShipLine line in fleet.ships) {
      expect(line.hits, 0, reason: '${line.type} 未受创');
      expect(line.isSunk, isFalse);
    }
  });

  test('排序：战舰 → 巡洋舰 → 驱逐舰 → 潜水艇，同型保持布舰顺序', () {
    final SideFleet fleet = summarizeFleet(fullFleet());

    expect(
      fleet.ships.map((ShipLine l) => l.type).toList(),
      <ShipType>[
        ShipType.battleship,
        ShipType.cruiser,
        ShipType.cruiser,
        ShipType.destroyer,
        ShipType.destroyer,
        ShipType.destroyer,
        ShipType.destroyer,
        ShipType.submarine,
        ShipType.submarine,
      ],
    );
    // 长度表：4 / 3 3 / 2 2 2 2 / 1 1
    expect(
      fleet.ships.map((ShipLine l) => l.length).toList(),
      <int>[4, 3, 3, 2, 2, 2, 2, 1, 1],
    );
  });

  test('击沉：打满战舰 4 格 → sunk 1、remaining 8、中弹 4', () {
    final Board board = fullFleet();
    for (final Coord c in battleship) {
      expect(board.shoot(c), isNot(ShotResult.alreadyResolved));
    }

    final SideFleet fleet = summarizeFleet(board);
    expect(fleet.total, 9);
    expect(fleet.sunk, 1);
    expect(fleet.remaining, 8);
    expect(fleet.hitCells, 4);

    final ShipLine first = fleet.ships.first;
    expect(first.type, ShipType.battleship);
    expect(first.hits, 4);
    expect(first.isSunk, isTrue);
    expect(first.intact, 0);
  });

  test('受创：巡洋舰只中 2 格 → 不算沉，中弹格数按实际命中累计', () {
    final Board board = fullFleet();
    board.shoot(cruiserA[0]);
    board.shoot(cruiserA[1]);

    final SideFleet fleet = summarizeFleet(board);
    expect(fleet.sunk, 0);
    expect(fleet.remaining, 9);
    expect(fleet.hitCells, 2);

    final List<ShipLine> cruisers = fleet.ofType(ShipType.cruiser);
    expect(cruisers.length, 2);
    expect(cruisers[0].hits, 2);
    expect(cruisers[0].isSunk, isFalse);
    expect(cruisers[0].intact, 1);
    // 另一艘完全没被打到。
    expect(cruisers[1].hits, 0);
  });

  test('全沉：20 格全部命中 → 9 沉、0 剩余、中弹 20', () {
    final Board board = fullFleet();
    final List<Coord> all = <Coord>[
      ...battleship,
      ...cruiserA,
      ...cruiserB,
      ...destroyerA,
      ...destroyerB,
      ...destroyerC,
      ...destroyerD,
      ...submarineA,
      ...submarineB,
    ];
    expect(all.length, 20, reason: '编制应占 20 格');
    for (final Coord c in all) {
      board.shoot(c);
    }

    final SideFleet fleet = summarizeFleet(board);
    expect(fleet.total, 9);
    expect(fleet.sunk, 9);
    expect(fleet.remaining, 0);
    expect(fleet.hitCells, 20);
    expect(fleet.ships.every((ShipLine l) => l.isSunk), isTrue);
  });

  test('汇总不写棋盘：取两次快照结果一致、揭开状态不变', () {
    final Board board = fullFleet();
    board.shoot(cruiserA[0]);

    final SideFleet a = summarizeFleet(board);
    final SideFleet b = summarizeFleet(board);

    expect(a.hitCells, b.hitCells);
    expect(a.sunk, b.sunk);
    expect(board.isResolved(cruiserA[0]), isTrue);
    expect(board.isResolved(cruiserA[1]), isFalse);
    // 只读：不该把相邻格也一起揭开。
    expect(board.sunkCount(), 0);
  });
}
