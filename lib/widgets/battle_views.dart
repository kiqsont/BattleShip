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

String _shortSide(Side side) => side == Side.player1 ? 'P1' : 'P2';

/// ---------------------------------------------------------------------------
/// 模式切换：只保留一个尽可能小的胶囊按钮，点击在模式 1 / 模式 2 间循环。
/// 嵌在状态行右侧，模式说明改由 tooltip 承载，不额外占棋盘高度。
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
/// 模式 1：交替。只显示「当前行动方要攻击的那一块海域」，换手时棋盘自然
/// 切到对方的盘 —— 这就是「交替」的含义。
///
/// 这里**不再有敌方 / 我方切换按钮**：双人同设备轮流递手机，对战页一旦能
/// 看到自己的舰位就会泄密。自己的布局请回主菜单点 Player 1 / Player 2 查看。
/// 去掉按钮后棋盘区不需要任何额外控件，只剩一行 10px 的小标签。
/// ---------------------------------------------------------------------------
class AlternatingBoardView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final Side target = otherSide(attacker);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '攻击目标 · ${sideTitle(target)} 海域',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: AppColors.muted),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: Padding(
            // 左右留白收到 8，坐标标签也收窄，棋盘边长尽量贴满屏宽。
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: BoardGrid(
                  labelWidth: 14,
                  visualFor: (Coord c) => visualFor(target, c),
                  onCellTap: (Coord c) => onCellTap(target, c),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 2：同屏。两块棋盘都是「攻击记录盘」——一块是 P1 打 P2 海域的结果，
/// 另一块是 P2 打 P1 海域的结果，各自只显示已揭开的落空 / 命中 / 击沉。
///
/// 因此既保留了「双方地图同屏」的版式，又彻底不显示任何一方的舰位：
/// 未揭开的格子一律隐藏舰位，任何一位玩家都看不到对方的布阵。
/// 当前行动方对应的那块盘可开火，另一块只读。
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
        final Side target = otherSide(attacker);
        // 当前可点的盘放前面（竖屏在上、横屏在左），顺手。
        final Widget active = _panel(
          title: '${_shortSide(attacker)} 攻击 · ${_shortSide(target)} 海域',
          owner: target,
          interactive: true,
        );
        final Widget passive = _panel(
          title: '${_shortSide(target)} 攻击 · ${_shortSide(attacker)} 海域',
          owner: attacker,
          interactive: false,
        );

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: useSideBySideDual(constraints.maxWidth, constraints.maxHeight)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: active),
                    const SizedBox(width: 8),
                    Expanded(child: passive),
                  ],
                )
              : Column(
                  children: <Widget>[
                    Expanded(child: active),
                    const SizedBox(height: 8),
                    Expanded(child: passive),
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
          Text(
            interactive ? '可开火' : '只读',
            style: TextStyle(
              color: interactive ? AppColors.sealRed : AppColors.muted,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
