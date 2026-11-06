import 'package:flutter_test/flutter_test.dart';

import 'package:battleship_app/core/game_session.dart';
import 'package:battleship_app/core/types.dart';

/// 双方各放一艘潜艇，再给 Player2 加一艘战舰，便于测「击沉才得额度」。
GameSession _sessionWithFleets() {
  final GameSession s = GameSession();
  for (final Side side in Side.values) {
    s.board(side).place(ShipType.submarine, const Coord(0, 0), Direction.down);
  }
  return s;
}

/// 打沉 Player2 的战舰 → Player1 累积 1 次扫射额度，对局仍在进行。
GameSession _sessionWithOneCredit() {
  final GameSession s = _sessionWithFleets();
  s.board(Side.player2)
      .place(ShipType.battleship, const Coord(3, 0), Direction.right);
  s.beginBattle();
  for (int col = 0; col < 4; col++) {
    s.fireAt(Side.player1, Coord(3, col));
  }
  return s;
}

void main() {
  test('攻击的是对方棋盘，全灭判给攻击方', () {
    final GameSession s = _sessionWithFleets();
    s.beginBattle();
    expect(s.phase, Phase.battle);
    expect(s.current, Side.player1);
    expect(s.fireAt(Side.player1, const Coord(0, 0)), ShotResult.sunk);
    expect(s.board(Side.player2).isResolved(const Coord(0, 0)), isTrue);
    expect(s.board(Side.player1).isResolved(const Coord(0, 0)), isFalse);
    expect(s.phase, Phase.finished);
    expect(s.winner, Side.player1);
  });

  test('落空换手并清零额度', () {
    final GameSession s = _sessionWithFleets();
    s.beginBattle();
    expect(s.fireAt(Side.player1, const Coord(1, 1)), ShotResult.miss);
    expect(s.current, Side.player2);
    expect(s.volleyCredits(Side.player1), 0);
  });

  test('命中不换手不计数，击沉才 +1 额度', () {
    final GameSession s = _sessionWithOneCredit();
    expect(s.current, Side.player1);
    expect(s.volleyCredits(Side.player1), 1);
    expect(s.phase, Phase.battle);
  });

  test('1 次扫射 = 5 格；次数超过额度直接拒绝，不进入瞄准态', () {
    final GameSession s = _sessionWithOneCredit();
    expect(s.armVolley(Side.player1, 3), isFalse);
    expect(s.isVolleyArmed(Side.player1), isFalse);
    expect(s.volleyCredits(Side.player1), 1);

    expect(s.armVolley(Side.player1, 1), isTrue);
    expect(s.volleyTarget(Side.player1), 5);
    expect(s.volleyRemaining(Side.player1), 5);
    expect(s.volleyCost(Side.player1), 1);
  });

  test('次数为 0 或为负也不能瞄准，额度不变', () {
    final GameSession s = _sessionWithOneCredit();
    expect(s.armVolley(Side.player1, 0), isFalse);
    expect(s.armVolley(Side.player1, -1), isFalse);
    expect(s.isVolleyArmed(Side.player1), isFalse);
    expect(s.volleyCredits(Side.player1), 1);
  });

  test('选满 5 格后不能再选，可反选', () {
    final GameSession s = _sessionWithOneCredit();
    s.armVolley(Side.player1, 1);
    for (int col = 0; col < 5; col++) {
      expect(s.toggleSelection(Side.player1, Coord(4, col)), isTrue);
    }
    expect(s.selectedCount(Side.player1), 5);
    expect(s.toggleSelection(Side.player1, const Coord(5, 0)), isFalse);
    expect(s.toggleSelection(Side.player1, const Coord(4, 0)), isTrue);
    expect(s.selectedCount(Side.player1), 4);
  });

  test('齐射 0 命中 → 额度清零 + 换手', () {
    final GameSession s = _sessionWithOneCredit();
    s.armVolley(Side.player1, 1);
    for (int col = 0; col < 5; col++) {
      s.toggleSelection(Side.player1, Coord(4, col));
    }
    final VolleyOutcome o = s.fireVolley(Side.player1);
    expect(o.hits, 0);
    expect(o.cost, 1);
    expect(s.current, Side.player2);
    expect(s.volleyCredits(Side.player1), 0);
  });

  test('齐射打过的格子统一打遮盖标记，不暴露哪格命中', () {
    final GameSession s = _sessionWithOneCredit();
    s.armVolley(Side.player1, 1);
    s.toggleSelection(Side.player1, const Coord(0, 0)); // Player2 的潜艇：命中
    for (int col = 0; col < 4; col++) {
      s.toggleSelection(Side.player1, Coord(4, col)); // 四格落空
    }
    final VolleyOutcome o = s.fireVolley(Side.player1);
    expect(o.hits, 1); // 命中数只由 outcome / 界面 label 报出

    final p2 = s.board(Side.player2);
    // 命中格与落空格的 occupied 不同，但 volley 标记完全一致：
    // 界面只读 volley 画灰色圆圈，因此看不出哪格命中、也不暴露舰型。
    for (final Coord c in <Coord>[
      const Coord(0, 0),
      const Coord(4, 0),
      const Coord(4, 1),
      const Coord(4, 2),
      const Coord(4, 3),
    ]) {
      expect(p2.view(c).volley, isTrue, reason: '$c 应被齐射遮盖');
      expect(p2.view(c).volleyHits, 1, reason: '$c 圈内应写本轮命中数 1');
    }
    expect(p2.view(const Coord(0, 0)).occupied, isTrue);
    expect(p2.view(const Coord(4, 0)).occupied, isFalse);
    expect(p2.view(const Coord(5, 5)).volley, isFalse); // 没打过的格子不盖
    expect(p2.view(const Coord(5, 5)).volleyHits, -1);
    expect(s.phase, Phase.finished);
    expect(s.winner, Side.player1);
  });

  test('重开一局清空揭开状态、额度与齐射遮盖标记', () {
    final GameSession s = _sessionWithOneCredit();
    s.armVolley(Side.player1, 1);
    for (int col = 0; col < 5; col++) {
      s.toggleSelection(Side.player1, Coord(4, col));
    }
    s.fireVolley(Side.player1); // 5 格全落空 → 打上遮盖标记并换手
    expect(s.board(Side.player2).view(const Coord(4, 0)).volley, isTrue);
    expect(s.board(Side.player2).view(const Coord(4, 0)).volleyHits, 0);
    s.beginBattle();
    expect(s.phase, Phase.battle);
    expect(s.current, Side.player1);
    expect(s.winner, isNull);
    expect(s.volleyCredits(Side.player1), 0);
    expect(s.board(Side.player2).isResolved(const Coord(3, 0)), isFalse);
    expect(s.board(Side.player2).view(const Coord(4, 0)).volley, isFalse);
    expect(s.board(Side.player2).view(const Coord(4, 0)).volleyHits, -1);
  });

  test('leaveBattle 回到布置阶段并保留舰船', () {
    final GameSession s = _sessionWithFleets();
    s.beginBattle();
    s.fireAt(Side.player1, const Coord(0, 0));
    s.leaveBattle();
    expect(s.phase, Phase.placement);
    expect(s.board(Side.player2).ships.length, 1);
  });
}
