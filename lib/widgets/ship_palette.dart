import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/board.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'board_grid.dart';
import 'ship_drag.dart';

/// 布舰按钮的两种排布。由布舰页按「哪种能让棋盘更大」自动选择。
enum PaletteLayout { sidebar, bottom }

/// 布舰按钮组：方向 + 4 种可拖动战舰 + 随机 / 清空 / 收回 / 完成。
/// 按钮尺寸由布舰页分配的「侧栏宽 / 底部栏高」决定：棋盘先拿满它能达到的
/// 最大边长，剩下的空间全部给按钮，因此按钮变大不会挤掉任何一格棋盘。
/// 舰种按钮既是 Draggable 源，也可以点按选中后再点棋盘（单手 / 拖不动时的备用交互）。
class ShipPalette extends StatelessWidget {
  const ShipPalette({
    super.key,
    required this.board,
    required this.selectedType,
    required this.direction,
    required this.layout,
    required this.compact,
    required this.moving,
    required this.onRotate,
    required this.onSelect,
    required this.onDragStarted,
    required this.onDragEnd,
    required this.onAutoPlace,
    required this.onClear,
    required this.onSave,
    required this.onRecall,
  });

  final Board board;
  final ShipType? selectedType;
  final Direction direction;
  final PaletteLayout layout;
  final bool compact;
  final bool moving;

  final VoidCallback onRotate;
  final ValueChanged<ShipType> onSelect;
  final ValueChanged<ShipDrag> onDragStarted;
  final VoidCallback onDragEnd;
  final VoidCallback onAutoPlace;
  final VoidCallback onClear;
  final VoidCallback onSave;
  final VoidCallback onRecall;

  /// 按钮组的**最小**占位。布舰页用它估算「棋盘最多能有多大」——
  /// 只有按最小占位算出来的棋盘边长才会被锁定，富余部分再还给按钮组。
  static double widthFor(bool compact) => compact ? 76.0 : 96.0;

  static double heightFor(bool compact) =>
      2 * _buttonHeight(compact) + _gap(compact) + 2 * _pad(compact);

  /// 按钮组最多吃掉多少空间，避免极端比例下按钮栏过高 / 侧栏过宽。
  static double maxWidthFor(bool compact) => compact ? 96.0 : 132.0;

  static double maxHeightFor(bool compact) => compact ? 100.0 : 140.0;

  static double _pad(bool compact) => compact ? 3.0 : 5.0;
  static double _gap(bool compact) => compact ? 3.0 : 5.0;
  static double _buttonHeight(bool compact) => compact ? 30.0 : 38.0;

  double get _font => compact ? 12.0 : 15.0;
  double get _tiny => compact ? 9.5 : 11.5;

  @override
  Widget build(BuildContext context) {
    final bool side = layout == PaletteLayout.sidebar;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1ECE2),
        border: Border(
          right: side
              ? const BorderSide(color: AppColors.hairline)
              : BorderSide.none,
          top: side
              ? BorderSide.none
              : const BorderSide(color: AppColors.hairline),
        ),
      ),
      padding: EdgeInsets.symmetric(
          horizontal: _pad(compact), vertical: _pad(compact)),
      child: side ? _sidebar() : _bottomBar(),
    );
  }

  /// 左侧竖栏：所有按钮等分整个可用高度，宽度由布舰页分配。
  /// 全用 Expanded，任何屏幕高度下都不会溢出。
  Widget _sidebar() {
    final List<Widget> buttons = <Widget>[
      _directionButton(),
      for (final ShipType type in kAllShipTypes) _shipButton(type),
      for (final _Action action in _actions()) _actionButton(action),
      _saveButton(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Widget button in buttons)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 1.5 : 2.5),
              child: button,
            ),
          ),
      ],
    );
  }

  /// 棋盘下方横栏：第一行方向 + 4 种舰，第二行快捷操作。
  /// 两行用 Expanded 均分高度，分配到的高度越大按钮就越大。
  Widget _bottomBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                  width: compact ? 56 : 80, child: _directionButton()),
              SizedBox(width: _gap(compact)),
              for (final ShipType type in kAllShipTypes)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 2),
                    child: _shipButton(type),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: _gap(compact)),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final _Action action in _actions())
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 2),
                    child: _actionButton(action),
                  ),
                ),
              SizedBox(width: _gap(compact)),
              Expanded(child: _saveButton()),
            ],
          ),
        ),
      ],
    );
  }

  List<_Action> _actions() => <_Action>[
        _Action(compact ? '随机' : '随机布阵', onAutoPlace),
        _Action('清空', onClear),
        if (moving) _Action('收回', onRecall),
      ];

  Widget _directionButton() {
    return OutlinedButton(
      style: _outline,
      onPressed: onRotate,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(directionLabel(direction),
                style: TextStyle(
                    fontSize: _font, fontWeight: FontWeight.w700)),
            Text('方向·点按',
                style: TextStyle(fontSize: _tiny, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }

  Widget _shipButton(ShipType type) {
    final int remaining = board.remainingToPlace(type);
    final bool usable = remaining > 0;
    final bool selected = selectedType == type;
    final Color fg = selected
        ? AppColors.white
        : (usable ? AppColors.ink : AppColors.muted);

    final Widget chip = Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.sealRed
            : (usable ? AppColors.white : const Color(0xFFE4DED2)),
        border: Border.all(
            color: usable ? AppColors.ink : AppColors.paperDeep, width: 0.8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(shipTypeName(type),
                style: TextStyle(
                    fontSize: _font, fontWeight: FontWeight.w700, color: fg)),
            Text('${lengthOf(type)}格·剩$remaining',
                style: TextStyle(fontSize: _tiny, color: fg)),
          ],
        ),
      ),
    );

    if (!usable) return Opacity(opacity: 0.55, child: chip);

    final ShipDrag payload = ShipDrag(type: type, direction: direction);
    return Draggable<ShipDrag>(
      data: payload,
      // 以手指为锚点：落点判定就是手指所在格；虚影另用 Transform 上移避免遮挡。
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: const Offset(-28, -66),
        child: ShipDragFeedback(type: type, direction: direction),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: chip),
      onDragStarted: () => onDragStarted(payload),
      onDragEnd: (DraggableDetails _) => onDragEnd(),
      onDraggableCanceled: (Velocity _, Offset __) => onDragEnd(),
      onDragCompleted: onDragEnd,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => onSelect(type),
        child: chip,
      ),
    );
  }

  Widget _actionButton(_Action action) => OutlinedButton(
        style: _outline,
        onPressed: action.onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(action.label,
              style: TextStyle(fontSize: _font), textAlign: TextAlign.center),
        ),
      );

  Widget _saveButton() => FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 0),
          padding: EdgeInsets.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        onPressed: onSave,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('完成布阵',
              style: TextStyle(fontSize: _font), textAlign: TextAlign.center),
        ),
      );

  ButtonStyle get _outline => OutlinedButton.styleFrom(
        minimumSize: const Size(0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.ink, width: 0.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      );
}

class _Action {
  final String label;
  final VoidCallback onPressed;
  const _Action(this.label, this.onPressed);
}

/// 拖动时跟手的半透明船体预览。侧栏拖新舰、棋盘拖已有舰共用这一张卡片。
class ShipDragFeedback extends StatelessWidget {
  const ShipDragFeedback(
      {super.key, required this.type, required this.direction});

  final ShipType type;
  final Direction direction;

  @override
  Widget build(BuildContext context) {
    final bool vertical =
        direction == Direction.up || direction == Direction.down;
    // 第 0 块是船头：原版那种短宽箭头；其余是圆角方块船身。
    final List<Widget> blocks = <Widget>[
      for (int i = 0; i < lengthOf(type); i++)
        i == 0 ? _ArrowBlock(direction: direction) : _bodyBlock(),
    ];
    // Up / Left 时船体朝反方向延伸，船头落在预览条末端。
    final List<Widget> ordered =
        direction == Direction.up || direction == Direction.left
            ? blocks.reversed.toList()
            : blocks;
    return Material(
      type: MaterialType.transparency,
      child: Opacity(
        opacity: 0.82,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.ink, width: 1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(shipTypeName(type),
                  style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.ink,
                      decoration: TextDecoration.none)),
              const SizedBox(height: 3),
              if (vertical)
                Column(mainAxisSize: MainAxisSize.min, children: ordered)
              else
                Row(mainAxisSize: MainAxisSize.min, children: ordered),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _bodyBlock() => Container(
      width: 17,
      height: 17,
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(3),
      ),
    );

/// 跟手预览里的船头箭头：和棋盘一样用 `shipHeadPath` 画，形状不会走样。
/// 原图尖端朝上，按船体延伸方向旋转，旋转角度与 Qt 版 Pixmaps::shipHead
/// 一致：Down 0°、Left 90°、Up 180°、Right 270°。
class _ArrowBlock extends StatelessWidget {
  const _ArrowBlock({required this.direction});

  final Direction direction;

  @override
  Widget build(BuildContext context) {
    final double turns = switch (direction) {
      Direction.down => 0.0,
      Direction.left => 0.25,
      Direction.up => 0.5,
      Direction.right => 0.75,
    };
    return Container(
      width: 17,
      height: 17,
      margin: const EdgeInsets.all(1),
      child: Transform.rotate(
        angle: turns * 2 * math.pi,
        child: CustomPaint(
          size: const Size(17, 17),
          painter: const _ArrowPainter(),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      shipHeadPath(Offset.zero & size, Direction.up),
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) => false;
}
