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
/// 模式切换条：模式 1（交替）/ 模式 2（同屏）。
/// 放在对战页状态行下方，对局过程中随时可切换，切换只换布局、不重置对局。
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _segment(
                  BattleLayoutMode.alternating, Icons.swap_horiz),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _segment(BattleLayoutMode.dual, Icons.grid_view),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 2, right: 2),
          child: Text(
            mode.hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _segment(BattleLayoutMode value, IconData icon) {
    final bool active = mode == value;
    const TextStyle text = TextStyle(fontSize: 11, fontWeight: FontWeight.w600);
    final RoundedRectangleBorder shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6));
    final Widget label = Text(value.label, maxLines: 1,
        overflow: TextOverflow.ellipsis, style: text);

    if (active) {
      return FilledButton.icon(
        // 选中项仍保留按压反馈，但无需改变状态。
        onPressed: () {},
        icon: Icon(icon, size: 15),
        label: label,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.ink,
          foregroundColor: AppColors.white,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          textStyle: text,
          shape: shape,
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => onChanged(value),
      icon: Icon(icon, size: 15),
      label: label,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        side: const BorderSide(color: AppColors.hairline),
        textStyle: text,
        shape: shape,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: <Widget>[
              Expanded(child: _tab(BattleBoardView.enemy)),
              const SizedBox(width: 8),
              Expanded(child: _tab(BattleBoardView.own)),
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

  Widget _tab(BattleBoardView value) {
    final bool active = _view == value;
    return active
        ? FilledButton(onPressed: () {}, child: Text(value.label))
        : OutlinedButton(
            onPressed: () => setState(() => _view = value),
            child: Text(value.label),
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
