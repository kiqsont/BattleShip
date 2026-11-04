import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/board.dart';
import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import '../widgets/board_grid.dart';

/// 对应 Qt 版 BattleView + TurnBar。
/// 手机上一次只显示一块 10×10 棋盘，用「敌方 / 我方」切换，
/// 不显示交接遮罩 —— 轮到谁就把手机递给谁。
class BattlePage extends StatefulWidget {
  const BattlePage({super.key});

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> {
  int _view = 0; // 0 = 敌方海域，1 = 我方海域
  int _volleyCount = 1;
  bool _resultShown = false;

  @override
  Widget build(BuildContext context) {
    final GameSession s = context.watch<GameSession>();
    final Side attacker = s.current;
    final Side defender = otherSide(attacker);
    final Side owner = _view == 0 ? defender : attacker;
    final Board board = s.board(owner);
    final bool armed = s.isVolleyArmed(attacker);
    final bool battle = s.phase == Phase.battle;

    _maybeShowResult(context, s);

    return Scaffold(
      appBar: AppBar(
        title: const Text('对战'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            s.leaveBattle();
            Navigator.of(context).pop();
          },
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(
                  children: <Widget>[
                    Text(
                      '${sideTitle(attacker)} 行动',
                      style: const TextStyle(
                          color: AppColors.sealRed,
                          fontSize: 15,
                          fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    Text(
                      armed
                          ? '已选 ${s.selectedCount(attacker)}/${s.volleyTarget(attacker)}'
                          : '扫射 ${s.volleyCredits(attacker)} 次',
                      style: const TextStyle(
                          color: AppColors.inkSoft, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: <Widget>[
                    Expanded(child: _tabButton(0, '敌方海域 · 可点')),
                    const SizedBox(width: 8),
                    Expanded(child: _tabButton(1, '我方海域 · 只读')),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: BoardGrid(
                        visualFor: (Coord c) => _visual(s, owner, board, c),
                        onCellTap: (Coord c) => _onCellTap(context, s, owner, c),
                      ),
                    ),
                  ),
                ),
              ),
              _actionBar(context, s, attacker, armed, battle),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(int value, String label) {
    final bool active = _view == value;
    return active
        ? FilledButton(onPressed: () {}, child: Text(label))
        : OutlinedButton(
            onPressed: () => setState(() => _view = value),
            child: Text(label),
          );
  }

  Widget _actionBar(BuildContext context, GameSession s, Side attacker,
      bool armed, bool battle) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text('扫射次数',
                  style: TextStyle(fontSize: 13, color: AppColors.inkSoft)),
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                onPressed: _volleyCount > 1
                    ? () => setState(() => _volleyCount -= 1)
                    : null,
              ),
              Text('$_volleyCount', style: const TextStyle(fontSize: 16)),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => setState(() => _volleyCount += 1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '每次覆盖 $kCellsPerVolley 格 · 仅击沉才得次数',
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: battle &&
                          !armed &&
                          s.volleyCredits(attacker) > 0
                      ? () => s.armVolley(attacker, _volleyCount)
                      : null,
                  child: const Text('瞄准'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: battle && armed
                      ? () => _fireVolley(context, s, attacker)
                      : null,
                  child: const Text('开火'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: battle && armed
                      ? () => s.cancelVolley(attacker)
                      : null,
                  child: const Text('取消'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 未揭开的敌方格子一律隐藏；齐射命中未击沉时只给通用爆点。
  CellVisual _visual(GameSession s, Side owner, Board board, Coord c) {
    final CellView v = board.view(c);
    final bool enemyBoard = owner == otherSide(s.current);
    final Direction? head = v.isHead ? v.direction : null;
    if (!v.resolved) {
      if (enemyBoard && s.isSelected(s.current, c)) {
        return const CellVisual(CellKind.selected);
      }
      // 敌方未揭开的格子一律隐藏，绝不暴露船头形状。
      return v.occupied && !enemyBoard
          ? CellVisual(CellKind.ship, headDirection: head)
          : const CellVisual(CellKind.empty);
    }
    if (!v.occupied) return const CellVisual(CellKind.miss);
    if (s.isVolleyHit(owner, c) && !v.sunk) {
      return const CellVisual(CellKind.volleyHit);
    }
    if (v.sunk) return CellVisual(CellKind.sunk, headDirection: head);
    return const CellVisual(CellKind.hit);
  }

  void _onCellTap(BuildContext context, GameSession s, Side owner, Coord c) {
    if (s.phase != Phase.battle) return;
    if (owner != otherSide(s.current)) return; // 自己的海域不可点

    if (s.isVolleyArmed(s.current)) {
      if (!s.toggleSelection(s.current, c)) {
        _snack(context, '这一格不能再选了');
      }
    } else {
      final ShotResult r = s.fireAt(s.current, c);
      if (r == ShotResult.alreadyResolved) {
        _snack(context, '这一格已经打过了');
      }
    }
    _maybeShowResult(context, s);
  }

  void _fireVolley(BuildContext context, GameSession s, Side attacker) {
    final VolleyOutcome o = s.fireVolley(attacker);
    _snack(context, '齐射命中 ${o.hits} 格，消耗 ${o.cost} 次扫射');
    _maybeShowResult(context, s);
  }

  void _maybeShowResult(BuildContext context, GameSession s) {
    if (s.phase != Phase.finished || _resultShown) return;
    _resultShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dlg) => AlertDialog(
          title: const Text('对局结束'),
          content: Text('${sideTitle(s.winner ?? s.current)} 获胜！'),
          actions: <Widget>[
            FilledButton(
              onPressed: () {
                Navigator.of(dlg).pop();
                s.leaveBattle();
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('返回主菜单'),
            ),
          ],
        ),
      );
    });
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(milliseconds: 900)),
    );
  }
}
