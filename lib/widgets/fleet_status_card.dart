/// 「对局情况」的三种呈递，同一套信息、同一套条码画法：
/// - [FleetStatusCard]：模式 1 棋盘正下方的常驻条卡（拦截点击 → 放大浮窗）；
/// - [FleetStatusMini]：模式 2 左竖列「取消」下方的数字面板（拦截点击 → 放大浮窗）；
/// - [FleetStatusTable]：表格本体，`dense` 给条卡、`roomy` 给浮窗，两处共用，
///   只有行高 / 条码格 / 字号三档差异，避免两份表格样式各改各的。
///
/// 条码语义与桌面版一致：一艘舰 = 若干格（1/2/3/4），**实心 = 已被命中、
/// 空心 = 未被击中、整艘朱红斜杠 = 已沉**。这里只读 [SideFleet]，不碰 GameSession。
import 'package:flutter/material.dart';

import '../core/fleet_summary.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';

/// 表格密度：`dense` 给模式 1 的常驻条卡（行高 21、条码格 6×12），
/// `roomy` 给放大浮窗（行高 27、条码格 7×14）。
enum FleetStatusDensity { dense, roomy }

/// 一档尺寸。条卡与浮窗的差异全部收敛在这里，表格绘制逻辑只有一份。
class _Dims {
  const _Dims({
    required this.typeCol,
    required this.sideCol,
    required this.headerH,
    required this.rowH,
    required this.footerH,
    required this.pipW,
    required this.pipH,
    required this.badge,
    required this.nameSize,
    required this.lenSize,
    required this.numSize,
    required this.smallSize,
    required this.stackSummary,
  });

  factory _Dims.of(FleetStatusDensity density) => density ==
          FleetStatusDensity.dense
      ? const _Dims(
          typeCol: 96,
          sideCol: 129,
          headerH: 12,
          rowH: 21,
          footerH: 20,
          pipW: 6,
          pipH: 12,
          badge: 16,
          nameSize: 11,
          lenSize: 8.5,
          numSize: 13,
          smallSize: 9,
          stackSummary: false,
        )
      : const _Dims(
          typeCol: 92,
          sideCol: 106,
          headerH: 14,
          rowH: 27,
          footerH: 38,
          pipW: 7,
          pipH: 14,
          badge: 18,
          nameSize: 12,
          lenSize: 9,
          numSize: 16,
          smallSize: 9,
          stackSummary: true,
        );

  final double typeCol;
  final double sideCol;
  final double headerH;
  final double rowH;
  final double footerH;
  final double pipW;
  final double pipH;
  final double badge;
  final double nameSize;
  final double lenSize;
  final double numSize;
  final double smallSize;

  /// 汇总行的「沉 n · 中弹 m 格」是否另起一行（浮窗宽裕，条卡挤一行）。
  final bool stackSummary;

  double get tableWidth => typeCol + sideCol * 2;
}

TextStyle _labelStyle(double size, {Color color = AppColors.muted}) => TextStyle(
      color: color,
      fontSize: size,
      letterSpacing: 1.4,
      height: 1.0,
      fontWeight: FontWeight.w600,
    );

/// 数字统一用等宽数字（tabular figures），比换字体稳。
const TextStyle _numBase = TextStyle(
  fontWeight: FontWeight.w700,
  height: 1.0,
  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
);

/// ---------------------------------------------------------------------------
/// 表格本体：表头 + 四行舰种 + 汇总行。宽度由 [density] 决定，调用方负责给约束。
/// 空盘（一艘舰都没放）时四行仍然画出来，只是条码区为空 —— 与桌面版一致，
/// 免得开局前打开就只剩一张空卡。
/// ---------------------------------------------------------------------------
class FleetStatusTable extends StatelessWidget {
  const FleetStatusTable({
    super.key,
    required this.player1,
    required this.player2,
    this.density = FleetStatusDensity.dense,
  });

  final SideFleet player1;
  final SideFleet player2;
  final FleetStatusDensity density;

  @override
  Widget build(BuildContext context) {
    final _Dims d = _Dims.of(density);
    // 三列按 96 : 129 : 129（浮窗 92 : 106 : 106）的比例分配可用宽度，
    // 不做定宽 —— 卡片外框、内边距、屏宽怎么变都不会挤出 2px 的溢出。
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _header(d),
        for (final ShipType type in kAllShipTypes) _row(d, type),
        _footer(d),
      ],
    );
  }

  Widget _header(_Dims d) {
    return SizedBox(
      height: d.headerH,
      child: Row(
        children: <Widget>[
          Expanded(
            flex: d.typeCol.round(),
            child: Text('舰型', style: _labelStyle(d.smallSize - 0.5)),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _headCell(d, 'PLAYER 1'),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _headCell(d, 'PLAYER 2'),
          ),
        ],
      ),
    );
  }

  Widget _headCell(_Dims d, String label) {
    return Container(
      height: double.infinity,
      padding: const EdgeInsets.only(left: 8),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.hairline)),
      ),
      alignment: Alignment.centerLeft,
      child: Text(label, style: _labelStyle(d.smallSize - 0.5)),
    );
  }

  Widget _row(_Dims d, ShipType type) {
    return Container(
      height: d.rowH,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: d.typeCol.round(),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _Badge(letter: shipTypeLetter(type), size: d.badge),
                  const SizedBox(width: 5),
                  Text(
                    shipTypeName(type),
                    style: TextStyle(
                      fontSize: d.nameSize,
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${lengthOf(type)}×${initialCount(type)}',
                    style: TextStyle(
                      fontSize: d.lenSize,
                      height: 1.0,
                      color: AppColors.muted,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _sideCell(d, player1.ofType(type)),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _sideCell(d, player2.ofType(type)),
          ),
        ],
      ),
    );
  }

  Widget _sideCell(_Dims d, List<ShipLine> ships) {
    return Container(
      height: double.infinity,
      padding: const EdgeInsets.only(left: 8),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.hairline)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final ShipLine line in ships)
              _ShipBar(line: line, dims: d),
          ],
        ),
      ),
    );
  }

  Widget _footer(_Dims d) {
    return Container(
      height: d.footerH,
      padding: const EdgeInsets.only(top: 5),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: d.typeCol.round(),
            child: Text('剩余舰', style: _labelStyle(d.smallSize + 0.5)),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _footCell(d, player1),
          ),
          Expanded(
            flex: d.sideCol.round(),
            child: _footCell(d, player2),
          ),
        ],
      ),
    );
  }

  Widget _footCell(_Dims d, SideFleet fleet) {
    final Widget numbers = Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          '${fleet.remaining}',
          style: _numBase.copyWith(fontSize: d.numSize, color: AppColors.ink),
        ),
        Text(
          '/${fleet.complement}',
          style: _numBase.copyWith(
            fontSize: d.numSize * 0.75,
            color: AppColors.muted,
          ),
        ),
        if (!d.stackSummary) ...<Widget>[
          const SizedBox(width: 5),
          // 不给换行：宁可用 FittedBox 整体缩一点，也不要「格」字掉到第二行。
          Text(
            '沉 ${fleet.sunk} · 中弹 ${fleet.hitCells} 格',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: d.smallSize,
              height: 1.0,
              color: AppColors.muted,
            ),
          ),
        ],
      ],
    );
    return Container(
      height: double.infinity,
      padding: const EdgeInsets.only(left: 8),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.hairline)),
      ),
      alignment: Alignment.topLeft,
      // 两档密度都过一层 FittedBox：列宽随卡片变化时整体收缩，绝不折行。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: d.stackSummary
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  numbers,
                  const SizedBox(height: 3),
                  Text(
                    '沉 ${fleet.sunk} · 中弹 ${fleet.hitCells} 格',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: d.smallSize,
                      height: 1.0,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              )
            : numbers,
      ),
    );
  }
}

/// 单艘舰的条码：长度个格子，前 `hits` 个实心；整艘沉没时压一道朱红斜杠。
class _ShipBar extends StatelessWidget {
  const _ShipBar({required this.line, required this.dims});

  final ShipLine line;
  final _Dims dims;

  @override
  Widget build(BuildContext context) {
    final bool sunk = line.isSunk;
    final List<Widget> pips = <Widget>[];
    for (int i = 0; i < line.length; i++) {
      final bool on = i < line.hits;
      final Color color = !on
          ? Colors.transparent
          : (sunk ? AppColors.muted : AppColors.ink);
      pips.add(Container(
        width: dims.pipW,
        height: dims.pipH,
        margin: EdgeInsets.only(right: i == line.length - 1 ? 0 : 1),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1.5),
          border: Border.all(
            color: on ? color : AppColors.pipLine,
            width: 1,
          ),
        ),
      ));
    }

    final Widget bar = Row(mainAxisSize: MainAxisSize.min, children: pips);
    if (!sunk) {
      return Padding(padding: const EdgeInsets.only(right: 4), child: bar);
    }
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Opacity(opacity: 0.62, child: bar),
          Positioned.fill(
            child: CustomPaint(painter: const _SlashPainter()),
          ),
        ],
      ),
    );
  }
}

/// 沉没斜杠：从右下往左上的朱红细线，两端各溢出 1px，与桌面版 `paintEvent` 的
/// 「整艘划一道」一致。
class _SlashPainter extends CustomPainter {
  const _SlashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppColors.sealRed
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-1, size.height * 0.88),
      Offset(size.width + 1, size.height * 0.12),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SlashPainter oldDelegate) => false;
}

/// 字母标：B / C / D / S 的 16（18）×16（18）小方块，沿用桌面版的浅纸底 + 描边。
class _Badge extends StatelessWidget {
  const _Badge({required this.letter, required this.size});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF2EDE2),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: AppColors.pipLine),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.58,
          fontWeight: FontWeight.w700,
          height: 1.0,
          color: AppColors.ink,
        ),
      ),
    );
  }
}

/// 行动方标记：「● PLAYER n 行动中」。
class FleetStatusLiveTag extends StatelessWidget {
  const FleetStatusLiveTag({super.key, required this.side, this.fontSize = 9.5});

  final Side side;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: AppColors.sealRed,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '${sideTitle(side)} 行动中'.toUpperCase(),
          style: TextStyle(
            color: AppColors.sealRed,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 1 的常驻条卡。整张卡都是点击热区（374×153，远大于 44px 下限），
/// 点击后由 [onTap] 打开放大浮窗；卡内没有任何独立控件，不会误触。
/// 高度是常量 [denseHeight]，模式 1 的棋盘边长要靠它反算，改动须同步更新。
/// ---------------------------------------------------------------------------
class FleetStatusCard extends StatelessWidget {
  const FleetStatusCard({
    super.key,
    required this.player1,
    required this.player2,
    required this.current,
    this.onTap,
  });

  /// 卡高：边框 2 + 上下内边距 15 + 标题 16 + 间距 4 + 表头 12 + 4 行 ×21 + 汇总 20。
  static const double denseHeight = 153;

  final SideFleet player1;
  final SideFleet player2;
  final Side current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 数据卡行高固定，字号放大到 1.1 倍以上会把 21px 的行挤爆，这里限幅。
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: SizedBox(
        height: denseHeight,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFFFDFCF8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.hairline),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      height: 16,
                      child: Row(
                        children: <Widget>[
                          const Text(
                            '对局情况',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Text(
                            '›',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.0,
                              color: AppColors.inkSoft,
                            ),
                          ),
                          const Spacer(),
                          FleetStatusLiveTag(side: current),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    FleetStatusTable(
                      player1: player1,
                      player2: player2,
                      density: FleetStatusDensity.dense,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 模式 2 左竖列底部的数字面板：76px 宽放不下一行 8 格条码（48px）+ 舰型字母，
/// 所以这里只报每方「剩余 / 已沉 / 中弹格数」，逐舰细节交给点击后的放大浮窗。
/// ---------------------------------------------------------------------------
class FleetStatusMini extends StatelessWidget {
  const FleetStatusMini({
    super.key,
    required this.player1,
    required this.player2,
    required this.current,
    this.onTap,
  });

  static const double width = 68;

  final SideFleet player1;
  final SideFleet player2;
  final Side current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: SizedBox(
        width: width,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFFFDFCF8),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: AppColors.hairline),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(5),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 5, 4, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            '对局情况',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              height: 1.0,
                            ),
                          ),
                        ),
                        const Text(
                          '›',
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.0,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Divider(height: 1, thickness: 1),
                    const SizedBox(height: 3),
                    _miniSide(player1, Side.player1),
                    const SizedBox(height: 3),
                    const Divider(height: 1, thickness: 1),
                    const SizedBox(height: 4),
                    _miniSide(player2, Side.player2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniSide(SideFleet fleet, Side side) {
    final bool on = side == current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              side == Side.player1 ? 'P1' : 'P2',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1.0,
                color: on ? AppColors.sealRed : AppColors.ink,
              ),
            ),
            const Spacer(),
            Text(
              '${fleet.remaining}',
              style: _numBase.copyWith(fontSize: 10, color: AppColors.ink),
            ),
            Text(
              '/${fleet.complement}',
              style: _numBase.copyWith(fontSize: 8, color: AppColors.muted),
            ),
          ],
        ),
        Text(
          '沉 ${fleet.sunk}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 7.5,
            height: 1.5,
            color: AppColors.muted,
          ),
        ),
        Text(
          '中弹 ${fleet.hitCells} 格',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 7.5,
            height: 1.5,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}
