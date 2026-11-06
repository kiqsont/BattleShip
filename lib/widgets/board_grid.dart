import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/types.dart';
import '../theme/app_colors.dart';

/// 一个格子画什么。对应 Qt 版 CellVisual::Kind。
enum CellKind {
  empty,
  ship,
  miss,
  hit,
  /// 一同扫射打过的格子：统一画灰色圆圈，命中 / 落空 / 击沉一律不区分，
  /// 圈里只写本轮一共命中几格。
  volleyCover,
  sunk,
  selected,
  ghostOk,
  ghostBad,
}

/// 一格的绘制信息：画什么，以及「若这一格是船头，船体朝哪个方向延伸」。
/// 船头不是圆角方块，而是 Qt 版 ShipHead.png 里的「箭头」：
/// 短而宽的三角头 + 一段与船身同宽的矩形柄，尖端指向船体延伸方向的反方向。
class CellVisual {
  const CellVisual(this.kind,
      {this.headDirection, this.shipType, this.volleyHits});

  final CellKind kind;

  /// 非空 = 这一格是船头；值为该舰的 Direction（船体自船头延伸的方向）。
  final Direction? headDirection;

  /// 单发命中 / 已击沉格上要露出的舰型字母（B/C/D/S），对齐 Qt 版单发命中
  /// 直接贴 B.png / Cruiser.png / D.png / S.png 的做法。
  /// **一同扫射打过的格子走 volleyCover，永远不传**：它们统一用灰圈遮盖，
  /// 不显示命中也不暴露舰型。留空时命中格退回纯朱红圆角方块（无字母）。
  final ShipType? shipType;

  /// volleyCover 圈内的数字：这一轮一同扫射一共命中了几格。
  /// 只报总数，不报本格结果，因此不会泄露哪格命中。
  /// 为 null 时只画空圈（旧调用点或数据尚未定稿的兜底）。
  final int? volleyHits;
}

/// 船头三角形的尖端方向 = 船体延伸方向的反方向。
/// 与 Qt 版 Pixmaps::shipHead 的旋转约定完全一致：
/// Down→上、Up→下、Right→左、Left→右。
Direction headTipDirection(Direction bodyDirection) {
  switch (bodyDirection) {
    case Direction.up:
      return Direction.down;
    case Direction.down:
      return Direction.up;
    case Direction.left:
      return Direction.right;
    case Direction.right:
      return Direction.left;
  }
}

/// 复刻 Qt 版 `resources/Image/ShipHead.png` 的轮廓：**箭头**，不是细长三角形。
///
/// 逐行扫描原图（199×200 像素）得到的比例：尖端在 29% 高度，三角向两侧
/// 张开、在 77.5% 高度处达到满宽，剩下 22.5% 是与三角等宽的矩形柄。
/// 即三角头「高 / 宽 ≈ 0.49」，属于宽扁的箭头；早先按 1:1 画的等腰
/// 三角形又尖又长，和原版差别很大。
///
/// 这里把尖端提到 14%（手机上更贴格）、肩部 62%，保留 0.48 的三角
/// 高宽比，柄一直延伸到格子对侧，好和下一格的船身连成一条舰体。
/// [tip] 为尖端指向，柄自动落在对侧。
Path shipHeadPath(Rect r, Direction tip) {
  const double tipAt = 0.14;
  const double shoulderAt = tipAt + 0.48;
  final double left = r.left;
  final double right = r.right;
  final double top = r.top;
  final double bottom = r.bottom;
  final double w = r.width;
  final double h = r.height;

  switch (tip) {
    case Direction.up:
      return Path()
        ..moveTo(left + w / 2, top + h * tipAt)
        ..lineTo(right, top + h * shoulderAt)
        ..lineTo(right, bottom)
        ..lineTo(left, bottom)
        ..lineTo(left, top + h * shoulderAt)
        ..close();
    case Direction.down:
      return Path()
        ..moveTo(left + w / 2, bottom - h * tipAt)
        ..lineTo(left, bottom - h * shoulderAt)
        ..lineTo(left, top)
        ..lineTo(right, top)
        ..lineTo(right, bottom - h * shoulderAt)
        ..close();
    case Direction.left:
      return Path()
        ..moveTo(left + w * tipAt, top + h / 2)
        ..lineTo(left + w * shoulderAt, top)
        ..lineTo(right, top)
        ..lineTo(right, bottom)
        ..lineTo(left + w * shoulderAt, bottom)
        ..close();
    case Direction.right:
      return Path()
        ..moveTo(right - w * tipAt, top + h / 2)
        ..lineTo(right - w * shoulderAt, bottom)
        ..lineTo(left, bottom)
        ..lineTo(left, top)
        ..lineTo(right - w * shoulderAt, top)
        ..close();
  }
}

typedef CellVisualBuilder = CellVisual Function(Coord c);

/// 布舰页给每个格子盖一层交互控件（DragTarget + 点击/长按）。
/// 提供时不再由棋盘整体接管手势，避免和拖放冲突。
typedef CellOverlayBuilder = Widget Function(BuildContext context, Coord coord);

/// 10×10 棋盘。Qt 版是 QGridLayout + 100 个 CellButton，
/// 这里用一个 CustomPaint 画完，只有一个绘制 widget。
/// [cellOverlayBuilder] 用于布舰页：在画面之上精确叠 10×10 个透明落点区。
class BoardGrid extends StatelessWidget {
  const BoardGrid({
    super.key,
    required this.visualFor,
    this.onCellTap,
    this.onCellLongPress,
    // 棋盘四周不显示 1~10 坐标数字：格子全部靠点选，数字只占地方。
    this.showLabels = false,
    this.labelWidth = 20,
    this.cellOverlayBuilder,
  });

  final CellVisualBuilder visualFor;
  final ValueChanged<Coord>? onCellTap;
  final ValueChanged<Coord>? onCellLongPress;
  final bool showLabels;

  /// 坐标标签宽度，仅在 [showLabels] 为 true 时生效；默认关闭，棋盘满幅绘制。
  final double labelWidth;
  final CellOverlayBuilder? cellOverlayBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double label = showLabels ? labelWidth : 0.0;
        final double available = math.min(
          constraints.maxWidth - label,
          constraints.maxHeight - label,
        );
        final double size = math.max(0.0, available);
        final double cell = size / kBoardSize;

        final Widget painted = CustomPaint(
          painter: _BoardPainter(
            visualFor: visualFor,
            label: label,
            cell: cell,
            showLabels: showLabels,
          ),
        );

        final Widget grid;
        if (cellOverlayBuilder != null) {
          grid = Stack(
            children: <Widget>[
              painted,
              Positioned(
                left: label,
                top: label,
                width: size,
                height: size,
                child: Column(
                  children: <Widget>[
                    for (int r = 0; r < kBoardSize; r++)
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            for (int c = 0; c < kBoardSize; c++)
                              Expanded(
                                child: cellOverlayBuilder!(
                                    context, Coord(r, c)),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        } else {
          grid = GestureDetector(
            onTapDown: onCellTap == null
                ? null
                : (TapDownDetails d) {
                    final Coord? c = _coordAt(d.localPosition, label, cell);
                    if (c != null) onCellTap!(c);
                  },
            onLongPressStart: onCellLongPress == null
                ? null
                : (LongPressStartDetails d) {
                    final Coord? c = _coordAt(d.localPosition, label, cell);
                    if (c != null) onCellLongPress!(c);
                  },
            child: painted,
          );
        }

        return SizedBox(width: size + label, height: size + label, child: grid);
      },
    );
  }

  static Coord? _coordAt(Offset p, double label, double cell) {
    if (cell <= 0) return null;
    final double x = p.dx - label;
    final double y = p.dy - label;
    if (x < 0 || y < 0) return null;
    final Coord c = Coord((y / cell).floor(), (x / cell).floor());
    return c.isValid ? c : null;
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.visualFor,
    required this.label,
    required this.cell,
    required this.showLabels,
  });

  final CellVisualBuilder visualFor;
  final double label;
  final double cell;
  final bool showLabels;

  @override
  void paint(Canvas canvas, Size size) {
    if (cell <= 0) return;
    final double boardSize = cell * kBoardSize;

    final Paint bg = Paint()..color = const Color(0xFFFDFCF8);
    canvas.drawRect(Rect.fromLTWH(label, label, boardSize, boardSize), bg);

    if (showLabels) {
      final TextStyle style = TextStyle(
        color: AppColors.muted,
        fontSize: math.max(8.0, cell * 0.30),
      );
      for (int i = 0; i < kBoardSize; i++) {
        _drawText(canvas, '${i + 1}',
            Offset(label + i * cell + cell / 2, label / 2), style);
        _drawText(canvas, '${i + 1}',
            Offset(label / 2, label + i * cell + cell / 2), style);
      }
    }

    for (int r = 0; r < kBoardSize; r++) {
      for (int c = 0; c < kBoardSize; c++) {
        final Rect rect = Rect.fromLTWH(
            label + c * cell, label + r * cell, cell, cell);
        _drawCell(canvas, rect, visualFor(Coord(r, c)));
      }
    }

    final Paint grid = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    for (int i = 0; i <= kBoardSize; i++) {
      final double v = label + i * cell;
      canvas.drawLine(Offset(label, v), Offset(label + boardSize, v), grid);
      canvas.drawLine(Offset(v, label), Offset(v, label + boardSize), grid);
    }
  }

  void _drawText(Canvas canvas, String text, Offset center, TextStyle style) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawCell(Canvas canvas, Rect rect, CellVisual visual) {
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Rect inner = rect.deflate(cell * 0.12);
    final double radius = cell * 0.18;
    final Direction? head = visual.headDirection;

    switch (visual.kind) {
      case CellKind.empty:
        break;
      case CellKind.ship:
        _drawHull(canvas, inner, radius, head, AppColors.ink);
        break;
      case CellKind.sunk:
        _drawHull(canvas, inner, radius, head, AppColors.sealRed);
        // 击沉 = 船型公开：每格补一个白色舰型字母，与 Qt 版一致。
        if (visual.shipType != null) {
          _drawShipLetter(canvas, rect, visual.shipType!, cell * 0.40);
        }
        break;
      case CellKind.miss:
        // 未命中：灰色小圆点改成「小的灰色 ×」——两条短斜线交叉，
        // 总跨度约 0.30 格（与原来的圆点直径相近），线宽随格子缩放，
        // 圆头笔帽保证模式 2 的小棋盘上也不会细到看不清。
        _drawMissMark(canvas, rect);
        break;
      case CellKind.hit:
        _drawHitBadge(canvas, rect, visual.shipType, fill);
        break;
      case CellKind.volleyCover:
        // 一同扫射打过的格子：统一的灰色空心圆圈（「圈圈」）。
        // 不论这一格是命中、击沉还是落空，都画成同一个样子；
        // 圈内数字是这一轮一共命中几格，状态行 / 左列也有「击中 n」。
        _drawVolleyRing(canvas, rect, visual.volleyHits);
        break;
      case CellKind.selected:
        canvas.drawRect(rect, fill..color = const Color(0x33B0382A));
        canvas.drawRect(
          rect.deflate(1),
          Paint()
            ..color = AppColors.sealRed
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke,
        );
        break;
      case CellKind.ghostOk:
        _drawGhost(canvas, rect, head, const Color(0x6616130F),
            const Color(0x9916130F), null);
        break;
      case CellKind.ghostBad:
        _drawGhost(canvas, rect, head, const Color(0x66B0382A),
            const Color(0x99B0382A), AppColors.sealRed);
        break;
    }
  }

  /// 落空标记：格子正中一个小的灰色 ×（不是圆点）。
  void _drawMissMark(Canvas canvas, Rect rect) {
    final double arm = cell * 0.15;
    final Offset o = rect.center;
    final Paint cross = Paint()
      ..color = AppColors.muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, cell * 0.065)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(o - Offset(arm, arm), o + Offset(arm, arm), cross);
    canvas.drawLine(o + Offset(-arm, arm), o + Offset(arm, -arm), cross);
  }

  /// 一同扫射的遮盖图：灰色空心圆圈 + 圈内本轮命中总数。
  /// 直径从 0.54 格放大到 0.60 格，好让 0 或两位数的数字也放得下；
  /// 比落空的小 × 醒目，又不像朱红命中方块那样暗示「打中了」。
  /// 线宽、字号都随格子缩放，模式 2 的小棋盘也尽量可读；两位数会自动
  /// 按圈内可用宽度收缩字号，不会顶到圆周。
  void _drawVolleyRing(Canvas canvas, Rect rect, int? hits) {
    final Paint ring = Paint()
      ..color = AppColors.muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, cell * 0.075);
    canvas.drawCircle(rect.center, cell * 0.30, ring);
    if (hits == null || hits < 0) return;

    final String text = '$hits';
    final double maxWidth = cell * 0.48;
    // 下限 8px 是给模式 2 的小棋盘留的：那里格子只有约 20px，
    // 单纯按 0.34 格算出来的数字太细，看不清。
    double fontSize = math.max(8.0, cell * 0.40);
    TextPainter tp = _volleyNumberPainter(text, fontSize);
    if (tp.width > maxWidth) {
      fontSize *= maxWidth / tp.width;
      tp = _volleyNumberPainter(text, fontSize);
    }
    tp.paint(
      canvas,
      rect.center -
          Offset(tp.width / 2, tp.height / 2) +
          Offset(0, fontSize * 0.04),
    );
  }

  TextPainter _volleyNumberPainter(String text, double fontSize) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          // 比灰圈更深的墨灰，小棋盘上也能看清；不用朱红，避免暗示「这格命中」。
          color: AppColors.inkSoft,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// 单发命中：朱红**圆角正方形**（原先是朱红圆）+ 白色舰型字母。
  /// 边长沿用旧圆的直径（rect 内缩 0.12 格 → 0.76 格），四边与网格线留白；
  /// 圆角半径 0.20 格，与船体 / 已击沉的圆角块同一套视觉语言，
  /// 但比它们更圆一点，仍能和「整艘舰公开」的击沉块区分。
  /// PC 端是白底黑字贴图，移动端保持朱红命中语义，用白字反白。
  /// [type] 为空（例如旧调用点）时退回纯朱红圆角方块。
  void _drawHitBadge(
      Canvas canvas, Rect rect, ShipType? type, Paint fill) {
    final RRect badge = RRect.fromRectAndRadius(
      rect.deflate(cell * 0.12),
      Radius.circular(cell * 0.20),
    );
    canvas.drawRRect(badge, fill..color = AppColors.sealRed);
    if (type != null) _drawShipLetter(canvas, rect, type, cell * 0.46);
  }

  /// 在格子正中写 B / C / D / S。字号随格子缩放，模式 2 的小棋盘也尽量可读。
  void _drawShipLetter(
      Canvas canvas, Rect rect, ShipType type, double fontSize) {
    _drawText(
      canvas,
      shipTypeLetter(type),
      rect.center + Offset(0, fontSize * 0.06),
      TextStyle(
        color: AppColors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        height: 1.0,
      ),
    );
  }

  /// 船身仍是圆角方块；船头换成原版的短宽箭头（三角头 + 矩形柄）。
  void _drawHull(Canvas canvas, Rect inner, double radius, Direction? head,
      Color color) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    if (head == null) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(inner, Radius.circular(radius)), paint);
    } else {
      canvas.drawPath(shipHeadPath(inner, headTipDirection(head)), paint);
    }
  }

  /// 落点虚影：整格半透明底色 + 船头格再叠一层更深的箭头。
  void _drawGhost(Canvas canvas, Rect rect, Direction? head, Color background,
      Color headColor, Color? outline) {
    canvas.drawRect(
        rect,
        Paint()
          ..color = background
          ..style = PaintingStyle.fill);
    if (head != null) {
      canvas.drawPath(
        shipHeadPath(rect.deflate(rect.width * 0.12), headTipDirection(head)),
        Paint()
          ..color = headColor
          ..style = PaintingStyle.fill,
      );
    }
    if (outline != null) {
      canvas.drawRect(
        rect.deflate(1),
        Paint()
          ..color = outline
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}
