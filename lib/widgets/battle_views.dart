import 'package:flutter/material.dart';

import '../core/battle_layout.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'board_grid.dart';

/// 两种版式共用的契约：视图只负责「把哪块棋盘摆在哪」，
/// 格子画什么、点了做什么都由 BattlePage 提供，模式切换不会碰对局状态。
typedef BattleVisualBuilder = CellVisual Function(Side owner, Coord c);
typedef BattleCellTap = void Function(Side owner, Coord c);

/// 模式 2 的排布判定：宽屏 / 横屏左右并排，窄高的手机竖屏上下堆叠。
/// 抽成纯函数便于后续单独调整与单测，不影响对局逻辑。
bool useSideBySideDual(double width, double height) => width > height * 1.10;

/// ---------------------------------------------------------------------------
/// 模式切换：只保留一个尽可能小的胶囊按钮，点击在模式 1 / 模式 2 间循环。
/// 原先两个分段按钮 + 一行说明要占约 50px 高度，直接挤压棋盘；现在嵌进
/// 状态行右侧，模式说明（含模式 2 的可见性提示）改由 tooltip 承载。
/// ---------------------------------------------------------------------------
class BattleModeSwitch extends StatelessWidget {
  const BattleModeSwitch({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final BattleLayoutMode mode;
  final ValueChanged<BattleLayoutMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool alternating = mode == BattleLayoutMode.alternating;
    return Tooltip(
      message: '切换到 ${mode.toggled.label}\n${mode.hint}',
      child: SizedBox(
        height: 24,
        child: OutlinedButton(
          onPressed: () => onChanged(mode.toggled),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.inkSoft,
            minimumSize: const Size(0, 24),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: const BorderSide(color: AppColors.hairline),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(
                fontSize: 10, fontWeight: FontWeight.w600),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(alternating ? Icons.swap_horiz : Icons.grid_view, size: 12),
              const SizedBox(width: 3),
              Text(alternating ? '模式1' : '模式2'),
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 1：交替。一次只显示一块 10×10 棋盘，用「敌方 / 我方」标签切换。
/// 这是移植自 Qt 版 BattleView + TurnBar 的原始版式，后续要优化它只改这个类。
/// ---------------------------------------------------------------------------
class AlternatingBoardView extends StatefulWidget {
  const AlternatingBoardView({
    super.key,
    required this.attacker,
    required this.visualFor,
    required this.onCellTap,
  });

  final Side attacker;
  final BattleVisualBuilder visualFor;
  final BattleCellTap onCellTap;

  @override
  State<AlternatingBoardView> createState() => _AlternatingBoardViewState();
}

class _AlternatingBoardViewState extends State<AlternatingBoardView> {
  BattleBoardView _view = BattleBoardView.enemy;

  @override
  Widget build(BuildContext context) {
    final Side defender = otherSide(widget.attacker);
    final Side owner =
        _view == BattleBoardView.enemy ? defender : widget.attacker;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 只用一个小按钮显示 / 切换当前海域，把省下的高度全留给棋盘。
        Center(child: _viewToggle()),
        const SizedBox(height: 4),
        Expanded(
          child: Padding(
            // 左右留白收到 8，坐标标签也收窄，棋盘边长尽量贴满屏宽。
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: BoardGrid(
                  labelWidth: 14,
                  visualFor: (Coord c) => widget.visualFor(owner, c),
                  onCellTap: (Coord c) => widget.onCellTap(owner, c),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 显示当前看的是谁的海域，点一下切到另一块。
  Widget _viewToggle() {
    final bool enemy = _view == BattleBoardView.enemy;
    return Tooltip(
      message: enemy
          ? '当前：敌方海域（可点）· 点击切换到我方海域'
          : '当前：我方海域（只读）· 点击切换到敌方海域',
      child: SizedBox(
        height: 24,
        child: OutlinedButton(
          onPressed: () => setState(() => _view = enemy
              ? BattleBoardView.own
              : BattleBoardView.enemy),
          style: OutlinedButton.styleFrom(
            foregroundColor: enemy ? AppColors.sealRed : AppColors.inkSoft,
            minimumSize: const Size(0, 24),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: const BorderSide(color: AppColors.hairline),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(
                fontSize: 10, fontWeight: FontWeight.w600),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(enemy ? Icons.gps_fixed : Icons.lock_outline, size: 12),
              const SizedBox(width: 4),
              Text(enemy ? '敌方海域' : '我方海域'),
              const SizedBox(width: 2),
              const Icon(Icons.swap_horiz, size: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 2：同屏。敌方海域（可点）与我方海域（只读）两块棋盘同时显示。
/// 沿用模式 1 完全相同的 `_visual` 规则：敌方未揭开的格子一律隐藏，
/// 我方显示自己的舰位 —— 因此同屏时双方舰位彼此可见，后续优化可在此
/// 单独加遮挡 / 交接等机制，不影响模式 1。
/// ---------------------------------------------------------------------------
class DualBoardView extends StatelessWidget {
  const DualBoardView({
    super.key,
    required this.attacker,
    required this.visualFor,
    required this.onCellTap,
  });

  final Side attacker;
  final BattleVisualBuilder visualFor;
  final BattleCellTap onCellTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Side defender = otherSide(attacker);
        final Widget enemy = _panel(
          title: '${sideTitle(defender)} 海域 · 可点',
          owner: defender,
          interactive: true,
        );
        final Widget own = _panel(
          title: '${sideTitle(attacker)} 海域 · 只读',
          owner: attacker,
          interactive: false,
        );

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: useSideBySideDual(constraints.maxWidth, constraints.maxHeight)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: enemy),
                    const SizedBox(width: 8),
                    Expanded(child: own),
                  ],
                )
              : Column(
                  children: <Widget>[
                    Expanded(child: enemy),
                    const SizedBox(height: 8),
                    Expanded(child: own),
                  ],
                ),
        );
      },
    );
  }

  Widget _panel({
    required String title,
    required Side owner,
    required bool interactive,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.hairline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titleBar(title, interactive: interactive),
          const SizedBox(height: 4),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: BoardGrid(
                  labelWidth: 12,
                  visualFor: (Coord c) => visualFor(owner, c),
                  // 只读盘不接管手势，点上去不会有任何反馈。
                  onCellTap: interactive
                      ? (Coord c) => onCellTap(owner, c)
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleBar(String title, {required bool interactive}) {
    return SizedBox(
      height: 22,
      child: Row(
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: interactive ? AppColors.sealRed : AppColors.muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
