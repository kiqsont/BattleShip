import 'package:flutter_test/flutter_test.dart';

import 'package:battleship_app/core/board.dart';
import 'package:battleship_app/core/types.dart';

void main() {
  group('Board 布置', () {
    test('整体落子成功，剩余数从编制表派生', () {
      final Board b = Board();
      expect(b.place(ShipType.battleship, const Coord(0, 0), Direction.right),
          isTrue);
      expect(b.ships.length, 1);
      expect(b.remainingToPlace(ShipType.battleship), 0);
      expect(b.remainingToPlace(ShipType.cruiser), 2);
    });

    test('越界被拒且不留下半截船体', () {
      final Board b = Board();
      expect(
          b.canPlace(
              ShipType.battleship, const Coord(0, 9), Direction.right),
          PlacementError.outOfBounds);
      expect(b.place(ShipType.battleship, const Coord(0, 9), Direction.right),
          isFalse);
      expect(b.ships.length, 0);
    });

    test('重叠被拒', () {
      final Board b = Board();
      b.place(ShipType.battleship, const Coord(0, 0), Direction.right);
      expect(
          b.canPlace(ShipType.cruiser, const Coord(0, 1), Direction.down),
          PlacementError.overlap);
    });

    test('移动已放置的舰时自己让开自己', () {
      final Board b = Board();
      b.place(ShipType.battleship, const Coord(0, 0), Direction.right);
      expect(
          b.canPlaceIgnoring(ShipType.battleship, const Coord(0, 1),
              Direction.right, const Coord(0, 0)),
          PlacementError.none);
    });

    test('整艘删除后可再放置', () {
      final Board b = Board();
      b.place(ShipType.battleship, const Coord(0, 0), Direction.right);
      expect(b.removeShipAt(const Coord(0, 2)), isTrue);
      expect(b.ships.length, 0);
      expect(b.hasShipAt(const Coord(0, 3)), isFalse);
      expect(b.place(ShipType.battleship, const Coord(5, 0), Direction.right),
          isTrue);
    });
  });

  group('Board 开火', () {
    test('miss / 重复点击 / hit / sunk', () {
      final Board b = Board();
      b.place(ShipType.destroyer, const Coord(5, 5), Direction.right);
      expect(b.shoot(const Coord(0, 0)), ShotResult.miss);
      expect(b.shoot(const Coord(0, 0)), ShotResult.alreadyResolved);
      expect(b.shoot(const Coord(5, 5)), ShotResult.hit);
      expect(b.shoot(const Coord(5, 6)), ShotResult.sunk);
      expect(b.allSunk(), isTrue);
      expect(b.sunkCount(), 1);
    });

    test('空棋盘不算全灭（修复 Qt 版无限换手问题）', () {
      expect(Board().allSunk(), isFalse);
    });

    test('clearResolutions 保留舰船并清空命中', () {
      final Board b = Board();
      b.place(ShipType.destroyer, const Coord(5, 5), Direction.right);
      b.shoot(const Coord(5, 5));
      b.clearResolutions();
      expect(b.ships.length, 1);
      expect(b.isResolved(const Coord(5, 5)), isFalse);
      expect(b.ships.first.hitCount, 0);
      expect(b.allSunk(), isFalse);
    });

    test('shootVolley 给命中与落空打同一个遮盖标记，单发不打', () {
      final Board b = Board();
      b.place(ShipType.destroyer, const Coord(5, 5), Direction.right);
      expect(b.shootVolley(const Coord(0, 0)), ShotResult.miss);
      expect(b.shootVolley(const Coord(5, 5)), ShotResult.hit);
      // 界面只读 volley 画灰圈：命中格 / 落空格看起来完全一样。
      expect(b.view(const Coord(0, 0)).volley, isTrue);
      expect(b.view(const Coord(5, 5)).volley, isTrue);
      expect(b.view(const Coord(0, 0)).occupied, isFalse);
      expect(b.view(const Coord(5, 5)).occupied, isTrue);
      expect(b.shoot(const Coord(1, 1)), ShotResult.miss);
      expect(b.view(const Coord(1, 1)).volley, isFalse);

      b.clearResolutions();
      expect(b.view(const Coord(0, 0)).volley, isFalse);
      expect(b.view(const Coord(5, 5)).volley, isFalse);
      b.clear();
      expect(b.view(const Coord(0, 0)).volley, isFalse);
    });

    test('markVolleyHits 逐轮记录命中总数，历史轮次互不覆盖', () {
      final Board b = Board();
      b.place(ShipType.destroyer, const Coord(5, 5), Direction.right);

      // 第一轮：1 格命中 + 1 格落空 → 两个灰圈里都写 1。
      final List<Coord> first = <Coord>[
        const Coord(5, 5),
        const Coord(0, 0),
      ];
      int hits = 0;
      for (final Coord c in first) {
        if (b.shootVolley(c) != ShotResult.miss) hits += 1;
      }
      b.markVolleyHits(first, hits);
      expect(hits, 1);
      expect(b.view(first[0]).volleyHits, 1);
      expect(b.view(first[1]).volleyHits, 1);

      // 第二轮：全落空 → 两个灰圈里写 0，第一轮的数字保持不变。
      final List<Coord> second = <Coord>[
        const Coord(1, 0),
        const Coord(1, 1),
      ];
      for (final Coord c in second) {
        b.shootVolley(c);
      }
      b.markVolleyHits(second, 0);
      expect(b.view(second[0]).volleyHits, 0);
      expect(b.view(second[1]).volleyHits, 0);
      expect(b.view(first[0]).volleyHits, 1);
      expect(b.view(first[1]).volleyHits, 1);

      // 单发格没有数字；重开一局后所有数字清空。
      b.shoot(const Coord(2, 2));
      expect(b.view(const Coord(2, 2)).volleyHits, -1);
      b.clearResolutions();
      expect(b.view(first[0]).volleyHits, -1);
      expect(b.view(first[0]).volley, isFalse);
    });
  });
}
