import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:battleship_app/core/board.dart';
import 'package:battleship_app/core/game_session.dart';
import 'package:battleship_app/core/ship.dart';
import 'package:battleship_app/core/types.dart';
import 'package:battleship_app/pages/placement_page.dart';
import 'package:battleship_app/widgets/board_grid.dart';
import 'package:battleship_app/widgets/ship_drag.dart';
import 'package:battleship_app/widgets/ship_palette.dart';

/// 布舰页交互回归：侧栏拖放、棋盘已有舰拖动、点选备用交互、方向旋转。
/// 这些覆盖 CustomPaint 棋盘 + 100 个 DragTarget 叠加层的命中判定，
/// 纯 core 单测覆盖不到。
void main() {
  Widget buildApp(GameSession session) => ChangeNotifierProvider<GameSession>(
        create: (_) => session,
        child: const MaterialApp(home: PlacementPage(side: Side.player1)),
      );

  // 棋盘覆盖层按行优先生成 100 个 DragTarget，可直接用 r*10+c 定位格子。
  Offset cellCenter(WidgetTester tester, int row, int col) => tester.getCenter(
      find.byType(DragTarget<ShipDrag>).at(row * kBoardSize + col));

  Future<void> dragFromTo(
      WidgetTester tester, Offset from, Offset to) async {
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    // 超过 kTouchSlop 才会真正启动拖拽；18px 卡在边界上不稳。
    await gesture.moveTo(from + const Offset(0, -28));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  test('船头箭头尖端指向船体延伸方向的反方向', () {
    // 与 Qt 版 Pixmaps::shipHead 的旋转约定一致。
    expect(headTipDirection(Direction.down), Direction.up);
    expect(headTipDirection(Direction.up), Direction.down);
    expect(headTipDirection(Direction.right), Direction.left);
    expect(headTipDirection(Direction.left), Direction.right);
  });

  test('船头复刻原版 ShipHead.png：短宽三角头 + 满宽矩形柄', () {
    const Rect r = Rect.fromLTWH(0, 0, 100, 100);
    final Path up = shipHeadPath(r, Direction.up);
    // 尖端在上边中央附近，顶边两角留白 => 不是顶到格边的细长三角形。
    expect(up.contains(const Offset(50, 16)), isTrue);
    expect(up.contains(const Offset(4, 20)), isFalse);
    // 三角头在 62% 高度就张开到满宽，剩下是矩形柄：
    // 旧版 1:1 等腰三角形在这些位置都还是空白，正是「太长太尖」的来源。
    expect(up.contains(const Offset(1, 60)), isFalse);
    expect(up.contains(const Offset(1, 63)), isTrue);
    expect(up.contains(const Offset(3, 70)), isTrue);
    expect(up.contains(const Offset(97, 70)), isTrue);
    expect(up.contains(const Offset(3, 96)), isTrue);

    // 四个方向都用同一套比例，旋转后形状不丢、也不越出格子。
    for (final Direction d in Direction.values) {
      final Rect bounds = shipHeadPath(r, d).getBounds();
      expect(bounds.width, greaterThan(r.width * 0.8));
      expect(bounds.height, greaterThan(r.height * 0.8));
      expect(bounds.left, greaterThanOrEqualTo(r.left - 0.01));
      expect(bounds.top, greaterThanOrEqualTo(r.top - 0.01));
      expect(bounds.right, lessThanOrEqualTo(r.right + 0.01));
      expect(bounds.bottom, lessThanOrEqualTo(r.bottom + 0.01));
    }
    // 左 / 右 / 下方向：尖端在对侧边中央，柄依旧贴满格边。
    expect(shipHeadPath(r, Direction.left).contains(const Offset(16, 50)),
        isTrue);
    expect(shipHeadPath(r, Direction.left).contains(const Offset(70, 3)),
        isTrue);
    expect(shipHeadPath(r, Direction.down).contains(const Offset(50, 84)),
        isTrue);
    expect(shipHeadPath(r, Direction.down).contains(const Offset(3, 30)),
        isTrue);
    expect(shipHeadPath(r, Direction.right).contains(const Offset(84, 50)),
        isTrue);
  });

  test('Board.view 只把船头格标记为船头并带出方向', () {
    final Board board = Board();
    expect(board.place(ShipType.battleship, const Coord(2, 3), Direction.right),
        isTrue);
    expect(board.view(const Coord(2, 3)).isHead, isTrue);
    expect(board.view(const Coord(2, 3)).direction, Direction.right);
    expect(board.view(const Coord(2, 4)).isHead, isFalse);
    expect(board.view(const Coord(2, 4)).direction, Direction.right);
    expect(const CellVisual(CellKind.ship).headDirection, isNull);
  });

  test('ShipDrag.headForDrop 按抓取偏移反推船头（Qt hullHeadForDrop 语义）', () {
    const Coord drop = Coord(5, 5);
    Coord head(Direction d) => ShipDrag(
          type: ShipType.battleship,
          direction: d,
          grabOffset: 2,
        ).headForDrop(drop);
    expect(head(Direction.down), const Coord(3, 5));
    expect(head(Direction.up), const Coord(7, 5));
    expect(head(Direction.right), const Coord(5, 3));
    expect(head(Direction.left), const Coord(5, 7));
  });

  test('从棋盘拖起时抓取偏移按舰体顺序计算', () {
    final Ship ship =
        Ship(ShipType.battleship, const Coord(2, 2), Direction.right);
    final ShipDrag drag = ShipDrag.fromShip(ship, const Coord(2, 4));
    expect(drag.fromBoard, isTrue);
    expect(drag.fromHead, const Coord(2, 2));
    expect(drag.grabOffset, 2);
    expect(drag.direction, Direction.right);
    expect(ShipDrag.fromShip(ship, const Coord(2, 2)).grabOffset, 0);
  });

  testWidgets('从左侧栏把战舰拖到棋盘即可落子', (WidgetTester tester) async {
    final GameSession session = GameSession();
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    final Offset start = tester.getCenter(find.text('战舰'));
    final Offset target =
        tester.getCenter(find.byType(DragTarget<ShipDrag>).first);

    final TestGesture gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(start + const Offset(0, -24));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(target);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(session.board(Side.player1).ships.length, 1);
    expect(session.board(Side.player1).ships.first.head, const Coord(0, 0));
    expect(find.textContaining('已放 1/9 艘'), findsOneWidget);
  });

  testWidgets('点选舰种再点棋盘也能落子（拖不动时的备用交互）',
      (WidgetTester tester) async {
    final GameSession session = GameSession();
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    await tester.tap(find.text('潜水艇'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DragTarget<ShipDrag>).at(55));
    await tester.pumpAndSettle();

    expect(session.board(Side.player1).ships.length, 1);
    expect(session.board(Side.player1).ships.first.type, ShipType.submarine);
  });

  // 方向文案按「船头（箭头）朝哪」标，而布舰页初始 Direction 是 down
  // （船体向下延伸 → 船头朝上），所以开局显示的是「↑ 向上」。
  // 点一下按 up → right → down → left 的顺序循环，四步刚好转回原点。
  testWidgets('方向按钮点按循环切换', (WidgetTester tester) async {
    final GameSession session = GameSession();
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // Direction 枚举顺序是 up / down / left / right，nextDirection 取下一个下标，
    // 所以按下标走一圈是 down → left → right → up，文案按船头方向再对调一次：
    // down=↑向上、left=→向右、right=←向左、up=↓向下。
    const List<String> labels = <String>[
      '↑ 向上', // 初始：Direction.down（船体向下延伸，船头朝上）
      '→ 向右', // Direction.left
      '← 向左', // Direction.right
      '↓ 向下', // Direction.up
      '↑ 向上', // 转回起点
    ];
    for (int i = 0; i < labels.length - 1; i++) {
      expect(find.text(labels[i]), findsOneWidget, reason: '第 $i 步应显示 ${labels[i]}');
      await tester.tap(find.text(labels[i]));
      await tester.pumpAndSettle();
    }
    expect(find.text(labels.last), findsOneWidget);
  });

  testWidgets('宽屏自动改用左侧竖栏（800x600 默认测试尺寸）',
      (WidgetTester tester) async {
    final GameSession session = GameSession();
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // 侧栏版「完成布阵」在左侧；底部栏版会在右下角。
    expect(tester.getCenter(find.text('完成布阵')).dx, lessThan(80));
    expect(tester.getSize(find.byType(BoardGrid)).width, greaterThan(450));
    // 侧栏吃掉富余宽度（旧版固定 76px），棋盘仍由高度决定、不缩水。
    expect(tester.getSize(find.byType(ShipPalette)).width, greaterThan(90));
  });

  testWidgets('窄屏自动改用底部按钮栏，把棋盘撑到接近整屏宽度',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final GameSession session = GameSession();
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // 侧栏版最多约 240px；底部栏版应接近 300px。
    final Size gridSize = tester.getSize(find.byType(BoardGrid));
    expect(gridSize.width, greaterThan(290));
    expect(gridSize.width, gridSize.height);

    // 棋盘边长不变的前提下，按钮栏吃掉棋盘上下的留白（旧版固定 53px）。
    expect(tester.getSize(find.byType(ShipPalette)).height, greaterThan(80));

    // 按钮仍全部可见、仍可拖动落子。
    expect(find.text('战舰'), findsOneWidget);
    expect(find.text('完成布阵'), findsOneWidget);
    final Offset start = tester.getCenter(find.text('战舰'));
    final Offset target =
        tester.getCenter(find.byType(DragTarget<ShipDrag>).first);
    final TestGesture gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(start + const Offset(0, -24));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(target);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(session.board(Side.player1).ships.length, 1);
  });

  testWidgets('拖动棋盘上已放好的战舰即可整艘换位', (WidgetTester tester) async {
    final GameSession session = GameSession();
    expect(
        session
            .board(Side.player1)
            .place(ShipType.battleship, const Coord(2, 2), Direction.right),
        isTrue);
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    await dragFromTo(
        tester, cellCenter(tester, 2, 2), cellCenter(tester, 4, 3));

    final Board board = session.board(Side.player1);
    expect(board.ships.length, 1);
    expect(board.ships.first.head, const Coord(4, 3));
    expect(board.ships.first.direction, Direction.right);
    expect(board.hasShipAt(const Coord(2, 2)), isFalse);
  });

  testWidgets('抓舰身中间格拖动时保持抓取点（grabOffset 生效）',
      (WidgetTester tester) async {
    final GameSession session = GameSession();
    session
        .board(Side.player1)
        .place(ShipType.battleship, const Coord(2, 2), Direction.right);
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // (2,4) 是 4 格舰的第 3 格（offset=2）；把它放到 (5,5)，
    // 新船头应是 (5,3)，而不是 (5,5)。
    await dragFromTo(
        tester, cellCenter(tester, 2, 4), cellCenter(tester, 5, 5));

    final Board board = session.board(Side.player1);
    expect(board.ships.length, 1);
    expect(board.ships.first.head, const Coord(5, 3));
    expect(board.ships.first.direction, Direction.right);
  });

  testWidgets('拖到重叠位置会被拒绝，原舰留在原处', (WidgetTester tester) async {
    final GameSession session = GameSession();
    final Board board = session.board(Side.player1);
    expect(
        board.place(ShipType.battleship, const Coord(0, 0), Direction.right),
        isTrue);
    expect(board.place(ShipType.cruiser, const Coord(5, 5), Direction.down),
        isTrue);
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // B 拖到 (0,1) 会压住 A 的第 2 格，应整艘留在原位。
    await dragFromTo(
        tester, cellCenter(tester, 5, 5), cellCenter(tester, 0, 1));

    expect(board.ships.length, 2);
    expect(board.shipAt(const Coord(5, 5))?.type, ShipType.cruiser);
    expect(board.shipAt(const Coord(0, 0))?.type, ShipType.battleship);
  });

  testWidgets('棋盘拖动源不挡住点选移动与长按收回',
      (WidgetTester tester) async {
    final GameSession session = GameSession();
    session
        .board(Side.player1)
        .place(ShipType.cruiser, const Coord(3, 3), Direction.down);
    await tester.pumpWidget(buildApp(session));
    await tester.pumpAndSettle();

    // 点已有舰 → 仍是原来的「点一下选中、再点新位置」备用交互。
    await tester.tapAt(cellCenter(tester, 3, 3));
    await tester.pumpAndSettle();
    expect(find.textContaining('已选中一艘'), findsOneWidget);

    // 长按舰体 → 整艘收回（Draggable 不能吞掉长按手势）。
    await tester.longPressAt(cellCenter(tester, 3, 3));
    await tester.pumpAndSettle();
    expect(session.board(Side.player1).ships, isEmpty);
  });
}
