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
  volleyHit,
  sunk,
  selected,
  ghostOk,
  ghostBad,
}

/// 一格的绘制信息：画什么，以及「若这一格是船头，船体朝哪个方向延伸」。
/// 船头不是圆角方块，而是 Qt 版 ShipHead.png 里的「箭头」：
/// 短而宽的三角头 + 一段与船身同宽的矩形柄，尖端指向船体延伸方向的反方向。
class CellVisual {
  const CellVisual(this.kind, {this.headDirection});

  final CellKind kind;

  /// 非空 = 这一格是船头；值为该舰的 Direction（船体自船头延伸的方向）。
  final Direction? headDirection;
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
        break;
      case CellKind.miss:
        canvas.drawCircle(rect.center, cell * 0.13, fill..color = AppColors.muted);
        break;
      case CellKind.hit:
        canvas.drawCircle(
            rect.center, cell * 0.22, fill..color = AppColors.sealRed);
        break;
      case CellKind.volleyHit:
        // 齐射命中只给通用爆点，不暴露舰型。
        final Path diamond = Path()
          ..moveTo(rect.center.dx, rect.top + cell * 0.18)
          ..lineTo(rect.right - cell * 0.18, rect.center.dy)
          ..lineTo(rect.center.dx, rect.bottom - cell * 0.18)
          ..lineTo(rect.left + cell * 0.18, rect.center.dy)
          ..close();
        canvas.drawPath(diamond, fill..color = AppColors.sealRed);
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
