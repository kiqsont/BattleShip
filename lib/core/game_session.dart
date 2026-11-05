/// 对局状态机。对应 Qt 版 src/core/GameSession.h/.cpp：
/// QObject 的 5 个 signal 在这里收敛为 ChangeNotifier.notifyListeners()。
///
/// 规则（Battle Ship.docx）：
/// - 每回合攻击的是「对方」海域；
/// - 击沉才累积扫射次数，命中不算；
/// - 一次「一同扫射」覆盖 5 格，命中后不显示具体船型，除非该舰被击沉。
import 'package:flutter/foundation.dart';

import 'board.dart';
import 'rules.dart';
import 'types.dart';

enum Phase { placement, battle, finished }

class VolleyOutcome {
  final int hits;
  final int cost;
  const VolleyOutcome({this.hits = 0, this.cost = 0});
}

class GameSession extends ChangeNotifier {
  final List<Board> _boards = <Board>[Board(), Board()];
  final List<int> _credits = List<int>.filled(kSideCount, 0);
  final List<bool> _armed = List<bool>.filled(kSideCount, false);
  final List<int> _target = List<int>.filled(kSideCount, 0);
  final List<int> _remaining = List<int>.filled(kSideCount, 0);
  final List<List<Coord>> _selected = <List<Coord>>[<Coord>[], <Coord>[]];

  /// 整局中被齐射命中过的格子（按棋盘归属方索引）。
  /// 规则要求：齐射命中只显示通用爆点，不暴露舰型；只有该舰被击沉才显示船型。
  final List<Set<int>> _volleyHits = <Set<int>>[<int>{}, <int>{}];

  Phase phase = Phase.placement;
  Side current = Side.player1;
  Side? winner;

  Board board(Side side) => _boards[sideIndex(side)];

  /// Board 是纯数据、不是 ChangeNotifier；布舰页改动棋盘后调用它通知界面刷新。
  void boardChanged() => notifyListeners();

  /// 双方都至少布置了一艘舰才允许开战，避免空棋盘无限换手。
  bool get bothFleetsReady => _boards.every((Board b) => b.ships.isNotEmpty);

  bool isVolleyHit(Side boardOwner, Coord c) =>
      _volleyHits[sideIndex(boardOwner)].contains(c.flatIndex);

  void _resetRuntime(Side side) {
    final int i = sideIndex(side);
    _credits[i] = 0;
    _armed[i] = false;
    _target[i] = 0;
    _remaining[i] = 0;
    _selected[i] = <Coord>[];
  }

  void _resetAllRuntime() {
    for (int i = 0; i < kSideCount; i++) {
      _resetRuntime(sideOf(i));
    }
  }

  void beginBattle() {
    for (int i = 0; i < kSideCount; i++) {
      _boards[i].clearResolutions();
      _resetRuntime(sideOf(i));
      _volleyHits[i].clear();
    }
    winner = null;
    current = Side.player1;
    phase = Phase.battle;
    notifyListeners();
  }

  void leaveBattle() {
    _resetAllRuntime();
    winner = null;
    phase = Phase.placement;
    notifyListeners();
  }

  /// 重置游戏（纯内存）：两块棋盘、射击记录、扫射额度与胜负全部清空，
  /// 回到刚打开 App 的状态。进度不做持久化，退出 App 本来就是全新一局。
  void resetGame() {
    for (final Side side in Side.values) {
      board(side).clear();
    }
    _resetAllRuntime();
    for (final Set<int> hits in _volleyHits) {
      hits.clear();
    }
    winner = null;
    current = Side.player1;
    phase = Phase.placement;
    notifyListeners();
  }

  int volleyCredits(Side side) => _credits[sideIndex(side)];
  bool isVolleyArmed(Side side) => _armed[sideIndex(side)];
  int volleyTarget(Side side) => _target[sideIndex(side)];
  int volleyRemaining(Side side) => _remaining[sideIndex(side)];
  int volleyCost(Side side) => _target[sideIndex(side)] ~/ kCellsPerVolley;
  int selectedCount(Side side) => _selected[sideIndex(side)].length;
  List<Coord> selectedCells(Side side) =>
      List<Coord>.unmodifiable(_selected[sideIndex(side)]);

  bool isSelected(Side side, Coord c) => _selected[sideIndex(side)].contains(c);

  bool isSelectable(Side attacker, Coord c) {
    final int i = sideIndex(attacker);
    if (phase != Phase.battle || attacker != current || !_armed[i]) return false;
    final Board target = _boards[sideIndex(otherSide(attacker))];
    if (!c.isValid || target.isResolved(c)) return false;
    if (isSelected(attacker, c)) return true;
    return _target[i] <= 0 || _remaining[i] > 0;
  }

  /// 单发：落空换手且额度清零，命中继续进攻，击沉 +1 次扫射。
  ShotResult fireAt(Side attacker, Coord c) {
    if (phase != Phase.battle || attacker != current || !c.isValid) {
      return ShotResult.alreadyResolved;
    }
    final Side defender = otherSide(attacker);
    final Board target = _boards[sideIndex(defender)];
    if (target.isResolved(c)) return ShotResult.alreadyResolved;

    final ShotResult result = target.shoot(c);
    final int i = sideIndex(attacker);
    if (result == ShotResult.miss) {
      _credits[i] = 0;
      current = defender;
    } else if (result == ShotResult.sunk) {
      _credits[i] += 1;
    }
    _checkVictory(attacker);
    notifyListeners();
    return result;
  }

  /// 瞄准：volleys 为要使用的扫射次数，内部按 kCellsPerVolley 换算格数。
  bool armVolley(Side attacker, int volleys) {
    final int i = sideIndex(attacker);
    if (phase != Phase.battle || attacker != current) return false;
    if (_credits[i] <= 0 || volleys <= 0) return false;

    int target = volleys * kCellsPerVolley;
    final int maxCells = _credits[i] * kCellsPerVolley;
    if (target > maxCells) target = maxCells;

    _armed[i] = true;
    _target[i] = target;
    _remaining[i] = target;
    _selected[i] = <Coord>[];
    notifyListeners();
    return true;
  }

  bool toggleSelection(Side attacker, Coord c) {
    final int i = sideIndex(attacker);
    if (phase != Phase.battle || attacker != current || !_armed[i]) return false;
    final Board target = _boards[sideIndex(otherSide(attacker))];
    if (!c.isValid || target.isResolved(c)) return false;

    final List<Coord> selected = _selected[i];
    final int existing = selected.indexOf(c);
    if (existing >= 0) {
      selected.removeAt(existing);
      _remaining[i] += 1;
    } else {
      if (!isSelectable(attacker, c)) return false;
      selected.add(c);
      _remaining[i] -= 1;
    }
    notifyListeners();
    return true;
  }

  void cancelVolley(Side attacker) {
    final int i = sideIndex(attacker);
    if (!_armed[i]) return;
    _armed[i] = false;
    _target[i] = 0;
    _remaining[i] = 0;
    _selected[i] = <Coord>[];
    notifyListeners();
  }

  VolleyOutcome fireVolley(Side attacker) {
    final int i = sideIndex(attacker);
    if (phase != Phase.battle || attacker != current || !_armed[i]) {
      return const VolleyOutcome();
    }
    final Side defender = otherSide(attacker);
    final int cost = volleyCost(attacker);
    _credits[i] -= cost;

    final Board target = _boards[sideIndex(defender)];
    final List<Coord> selected = List<Coord>.from(_selected[i]);
    int hits = 0;
    for (final Coord c in selected) {
      if (target.shoot(c) != ShotResult.miss) {
        hits += 1;
        _volleyHits[sideIndex(defender)].add(c.flatIndex);
      }
    }

    _armed[i] = false;
    _target[i] = 0;
    _remaining[i] = 0;
    _selected[i] = <Coord>[];

    if (hits == 0) {
      _credits[i] = 0;
      current = defender;
    }
    // 沿用 Qt 版：齐射过程中击沉的舰不额外累积额度（设计文档未明确）。
    _checkVictory(attacker);
    notifyListeners();
    return VolleyOutcome(hits: hits, cost: cost);
  }

  void _checkVictory(Side attacker) {
    if (phase != Phase.battle) return;
    if (!_boards[sideIndex(otherSide(attacker))].allSunk()) return;
    phase = Phase.finished;
    winner = attacker;
  }
}
