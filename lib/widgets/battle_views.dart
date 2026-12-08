import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/battle_layout.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'board_grid.dart';

/// 两种版式共用的契约：视图只负责「把哪块棋盘摆在哪」，
/// 格子画什么、点了做什么都由 BattlePage 提供，模式切换不会碰对局状态。
typedef BattleVisualBuilder = CellVisual Function(Side owner, Coord c);
typedef BattleCellTap = void Function(Side owner, Coord c);

/// 模式 2 的排布计划：两块正方形棋盘紧贴，中间只有一条黑色分割线。
/// 分别算出「左右并」和「上下叠」时单块棋盘能达到的最大边长，取更大的那种
/// —— 这就是「棋盘尽可能大」的直接实现：窄高竖屏自然上下叠，宽屏自然左右并。
/// 抽成纯函数便于后续单独调整与单测，不影响对局逻辑。
class DualLayoutPlan {
  const DualLayoutPlan({
    required this.sideBySide,
    required this.boardSize,
    required this.lineWidth,
  });

  /// true = 左右并排（竖向黑线）；false = 上下堆叠（横向黑线）。
  final bool sideBySide;

  /// 单块正方形棋盘的边长，已保证两块 + 分割线不超出可用区域。
  final double boardSize;
  final double lineWidth;
}

DualLayoutPlan planDualLayout(double width, double height) {
  const double line = 2.0;
  final double sideBySide = math.min((width - line) / 2, height);
  final double stacked = math.min(width, (height - line) / 2);
  final bool horizontal = sideBySide >= stacked;
  return DualLayoutPlan(
    sideBySide: horizontal,
    boardSize: math.max(0.0, horizontal ? sideBySide : stacked),
    lineWidth: line,
  );
}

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
/// 看到自己的黑色部署舰位就会泄密。
/// 棋盘区不放任何标题、标签或坐标数字，整块区域全部留给棋盘本体。
///
/// 状态行里的**眼睛按钮**只是把这块「攻击记录盘」从对方海域切到自己海域：
/// 只有**长按**时 [peek] 为 true，松手立刻回到可开火的目标盘，单击没有任何
/// 效果。两态仍然走**同一套攻击记录绘制规则**——只画红色命中 / 灰色落空 /
/// 已击沉的公开船型 / 一同扫射的灰色圆圈（圈内是本轮命中总数），
/// 所有未揭开的黑色舰位一律留白。
/// 想看自己完整的黑色舰队，请回主菜单点 Player 1 / Player 2（只读查看页）。
///
/// 棋盘下方可以挂一块 [footer]（对战页放的是「对局情况」条卡）。挂上后本视图
/// **先把 footer 的高度从可用高度里扣掉，再让棋盘长成正方形**，两者之间只留
/// [footerGap]：条卡紧贴棋盘下沿、棋盘尺寸由「高度减条卡」反算，390×844 上仍是
/// 满宽 374，不会因为多了一张卡就缩水。
/// ---------------------------------------------------------------------------
class AlternatingBoardView extends StatelessWidget {
  const AlternatingBoardView({
    super.key,
    required this.attacker,
    required this.visualFor,
    required this.onCellTap,
    required this.peek,
    this.footer,
    this.footerExtent = 0,
    this.footerGap = 8,
  });

  final Side attacker;
  final BattleVisualBuilder visualFor;
  final BattleCellTap onCellTap;

  /// 长按眼睛按钮时为 true：切到「自己海域的攻击记录」。
  final bool peek;

  /// 挂在棋盘正下方的常驻卡片（对战页传「对局情况」条卡）；为空则维持原样。
  final Widget? footer;

  /// [footer] 的高度上限，用来反算棋盘边长。必须与 footer 的真实高度一致，
  /// 否则要么棋盘被压小、要么整列溢出。
  final double footerExtent;

  /// 棋盘与 [footer] 之间的间距。
  final double footerGap;

  @override
  Widget build(BuildContext context) {
    final Side target = otherSide(attacker);
    // 两态共用 visualFor：眼睛只换「看哪块盘」，绝不换绘制规则。
    final Side shown = peek ? attacker : target;
    return Padding(
      // 左右只留 8，去掉标签与坐标数字后，正方形棋盘贴着可用区域铺满。
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double reserved =
              footer == null ? 0 : footerExtent + footerGap;
          final double side = math.max(
            0.0,
            math.min(constraints.maxWidth, constraints.maxHeight - reserved),
          );
          // 查看态给棋盘一圈朱红细描边，提示「此刻不是攻击盘」；
          // 描边画在边框内侧，不占布局尺寸，棋盘不会缩水。
          final Widget board = SizedBox(
            width: side,
            height: side,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              decoration: BoxDecoration(
                border: Border.all(
                  color: peek ? AppColors.sealRed : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: BoardGrid(
                visualFor: (Coord c) => visualFor(shown, c),
                // 查看态点棋盘没有任何反应，回到目标盘才恢复开火。
                onCellTap: peek ? null : (Coord c) => onCellTap(target, c),
              ),
            ),
          );
          if (footer == null) return Center(child: board);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                board,
                SizedBox(height: footerGap),
                // 条卡与棋盘同宽铺满整行（条卡是表格，不比棋盘窄）。
                SizedBox(width: constraints.maxWidth, child: footer),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 2：同屏。两块棋盘都是「攻击记录盘」，各自只显示已揭开的落空 / 命中 /
/// 击沉 / 齐射灰圈（圈内写该轮命中总数），都不显示任何一方的黑色部署舰位。
///
/// **位置与归属永久固定，绝不随换手交换**：
/// - 前（竖屏上 / 横屏左）= Player 1 的攻击记录，即 `Side.player2` 海域上
///   由 P1 打出来的痕迹；
/// - 后（竖屏下 / 横屏右）= Player 2 的攻击记录，即 `Side.player1` 海域上
///   由 P2 打出来的痕迹。
///
/// 旧实现把「当前可开火的那块盘」永远摆前面，换手时两块盘的 owner 整个对调，
/// 于是点上面开火后下面那块会突然变成另一组数据。现在换手只改变「哪块盘可点」，
/// 数据源与位置都不动：点上面只会改变上面，下面始终保持原样。
///
/// 版式上**没有任何标题、标签、外框、留白**：两块正方形棋盘直接贴在一起，
/// 中间只画一条墨黑细线分割；整块可用区域全部让给棋盘（由 [planDualLayout]
/// 自动挑让棋盘边长更大的拼法）。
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

  /// 前（上 / 左）：Player 1 的攻击记录盘 = Player 2 的海域。
  static const Side _firstOwner = Side.player2;

  /// 后（下 / 右）：Player 2 的攻击记录盘 = Player 1 的海域。
  static const Side _secondOwner = Side.player1;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final DualLayoutPlan plan = planDualLayout(
            constraints.maxWidth, constraints.maxHeight);
        // 只有「当前行动方的目标海域」那块盘可点；owner 恒定，换手时
        // 可点盘从一块切到另一块，但两块盘显示的数据源绝不交换。
        final Side target = otherSide(attacker);
        final Widget first =
            _board(_firstOwner, _firstOwner == target, plan.boardSize);
        final Widget second =
            _board(_secondOwner, _secondOwner == target, plan.boardSize);

        // 分割线宽度与棋盘等长，两块棋盘之间除了这条线没有任何间隙。
        final Widget divider = plan.sideBySide
            ? Container(
                width: plan.lineWidth,
                height: plan.boardSize,
                color: AppColors.ink,
              )
            : Container(
                width: plan.boardSize,
                height: plan.lineWidth,
                color: AppColors.ink,
              );

        return Center(
          child: plan.sideBySide
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[first, divider, second],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[first, divider, second],
                ),
        );
      },
    );
  }

  Widget _board(Side owner, bool interactive, double size) {
    return SizedBox(
      width: size,
      height: size,
      child: BoardGrid(
        visualFor: (Coord c) => visualFor(owner, c),
        // 只读盘不接管手势，点上去不会有任何反馈。
        onCellTap: interactive ? (Coord c) => onCellTap(owner, c) : null,
      ),
    );
  }
}
