import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/battle_layout.dart';
import '../core/board.dart';
import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import '../widgets/battle_views.dart';
import '../widgets/board_grid.dart';

/// 对战页外壳：持有「当前用哪种版式」与全部对局交互，棋盘区按模式委派给
/// 两个彼此独立的视图，方便后续分别优化：
/// - [BattleLayoutMode.alternating] → [AlternatingBoardView]：单盘，随换手交替；
/// - [BattleLayoutMode.dual] → [DualBoardView]：两块攻击记录盘同屏。
///
/// 两个视图共用同一套 `visualFor` / `onCellTap` 回调和同一个 [GameSession]，
/// 因此切换模式只改变布局，不会重置对局、选点或扫射状态。
/// 对战页一律不显示舰位，返回主菜单也不重置进度 —— 进度只在本次运行的
/// 内存里保留，退出 App 即清零；想看自己的布局请回主菜单点 Player 1 / Player 2。
class BattlePage extends StatefulWidget {
  const BattlePage({
    super.key,
    this.initialMode = BattleLayoutMode.alternating,
  });

  /// 进入对战时的初始模式。默认沿用原来的交替版式；后续若在菜单或设置页
  /// 增加模式选择，只需把选中的 [BattleLayoutMode] 传进来，无需改本页逻辑。
  final BattleLayoutMode initialMode;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> {
  late BattleLayoutMode _mode;
  int _volleyCount = 1;
  bool _resultShown = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  Widget build(BuildContext context) {
    final GameSession s = context.watch<GameSession>();
    final Side attacker = s.current;
    final bool armed = s.isVolleyArmed(attacker);
    final bool battle = s.phase == Phase.battle;

    _maybeShowResult(context, s);

    return Scaffold(
      appBar: AppBar(
        title: const Text('对战'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回主菜单（对局进度会保留）',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              // 模式切换已并入状态行，省下的整段高度全部留给棋盘。
              _statusRow(s, attacker, armed),
              Expanded(
                child: _mode == BattleLayoutMode.alternating
                    ? AlternatingBoardView(
                        key: const ValueKey<BattleLayoutMode>(
                            BattleLayoutMode.alternating),
                        attacker: attacker,
                        visualFor: _visualBuilder(s),
                        onCellTap: (Side owner, Coord c) =>
                            _onCellTap(context, s, owner, c),
                      )
                    : DualBoardView(
                        key: const ValueKey<BattleLayoutMode>(
                            BattleLayoutMode.dual),
                        attacker: attacker,
                        visualFor: _visualBuilder(s),
                        onCellTap: (Side owner, Coord c) =>
                            _onCellTap(context, s, owner, c),
                      ),
              ),
              _actionBar(context, s, attacker, armed, battle),
            ],
          ),
        ),
      ),
    );
  }

  /// 状态行同时承载唯一的模式切换小按钮，避免单独再占一行挤压棋盘。
  Widget _statusRow(GameSession s, Side attacker, bool armed) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: <Widget>[
          Text(
            '${sideTitle(attacker)} 行动',
            style: const TextStyle(
                color: AppColors.sealRed,
                fontSize: 14,
                fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Text(
            armed
                ? '已选 ${s.selectedCount(attacker)}/${s.volleyTarget(attacker)}'
                : '扫射 ${s.volleyCredits(attacker)} 次',
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 12),
          ),
          const SizedBox(width: 8),
          BattleModeSwitch(
            mode: _mode,
            onChanged: (BattleLayoutMode m) => setState(() => _mode = m),
          ),
        ],
      ),
    );
  }

  /// 底部操作栏：把原先两行（次数调节 + 三个大按钮）压成一行 30px 高的小按钮，
  /// 说明文字改由 tooltip 承载，省下的约 70px 全部让给棋盘。
  Widget _actionBar(BuildContext context, GameSession s, Side attacker,
      bool armed, bool battle) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 7),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Tooltip(
            message: '扫射次数 · 每次覆盖 $kCellsPerVolley 格 · 仅击沉才得次数',
            child: SizedBox(
              width: 68,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _stepper(Icons.remove, _volleyCount > 1
                      ? () => setState(() => _volleyCount -= 1)
                      : null),
                  SizedBox(
                    width: 20,
                    child: Text('$_volleyCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13)),
                  ),
                  _stepper(
                      Icons.add, () => setState(() => _volleyCount += 1)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _actionButton(
              '瞄准',
              onPressed: battle && !armed && s.volleyCredits(attacker) > 0
                  ? () => s.armVolley(attacker, _volleyCount)
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _actionButton(
              '开火',
              filled: true,
              onPressed: battle && armed
                  ? () => _fireVolley(context, s, attacker)
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _actionButton(
              '取消',
              onPressed: battle && armed
                  ? () => s.cancelVolley(attacker)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper(IconData icon, VoidCallback? onPressed) {
    return SizedBox(
      width: 24,
      height: 24,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
        icon: Icon(icon, size: 14),
        onPressed: onPressed,
      ),
    );
  }

  Widget _actionButton(String label,
      {required VoidCallback? onPressed, bool filled = false}) {
    const double h = 30;
    final RoundedRectangleBorder shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6));
    const TextStyle text =
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
    final ButtonStyle style = filled
        ? FilledButton.styleFrom(
            minimumSize: const Size(0, h),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: text,
            shape: shape,
          )
        : OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            minimumSize: const Size(0, h),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: const BorderSide(color: AppColors.hairline),
            textStyle: text,
            shape: shape,
          );
    return SizedBox(
      height: h,
      child: filled
          ? FilledButton(
              onPressed: onPressed, style: style, child: Text(label))
          : OutlinedButton(
              onPressed: onPressed, style: style, child: Text(label)),
    );
  }

  /// 格子绘制规则由页面统一提供，两种模式共用，且**只画攻击记录**：
  /// 未揭开的格子一律空白（无论这块盘归谁），绝不在对战页暴露任何舰位；
  /// 只有已打过的格子才显示落空 / 命中 / 击沉，击沉才公开船型。
  /// 想看自己的布局，请回主菜单点 Player 1 / Player 2。
  BattleVisualBuilder _visualBuilder(GameSession s) {
    return (Side owner, Coord c) {
      final Board board = s.board(owner);
      final CellView v = board.view(c);
      final Direction? head = v.isHead ? v.direction : null;
      final bool isTarget = owner == otherSide(s.current);
      if (!v.resolved) {
        // 齐射选点只可能落在当前行动方的目标盘上。
        if (isTarget && s.phase == Phase.battle && s.isSelected(s.current, c)) {
          return const CellVisual(CellKind.selected);
        }
        return const CellVisual(CellKind.empty);
      }
      if (!v.occupied) return const CellVisual(CellKind.miss);
      if (s.isVolleyHit(owner, c) && !v.sunk) {
        return const CellVisual(CellKind.volleyHit);
      }
      if (v.sunk) return CellVisual(CellKind.sunk, headDirection: head);
      return const CellVisual(CellKind.hit);
    };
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
            OutlinedButton(
              // 保留双方布局，清空射击记录再打一局。
              onPressed: () {
                s.beginBattle();
                if (context.mounted) setState(() => _resultShown = false);
                Navigator.of(dlg).pop();
              },
              child: const Text('再来一局'),
            ),
            FilledButton(
              // 不重置对局：主菜单会显示「查看战果」，进度仍被保存。
              onPressed: () {
                Navigator.of(dlg).pop();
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
