import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:battleship_app/core/battle_layout.dart';
import 'package:battleship_app/core/board.dart';
import 'package:battleship_app/core/game_session.dart';
import 'package:battleship_app/core/types.dart';
import 'package:battleship_app/pages/battle_page.dart';
import 'package:battleship_app/theme/app_theme.dart';
import 'package:battleship_app/widgets/fleet_status_card.dart';
import 'package:battleship_app/widgets/fleet_status_dialog.dart';

/// 「对局情况」入口与浮窗的交互回归：
/// 两个模式的入口都能点开浮窗、浮窗里是双方数据、轻点空白处 / 关闭按钮都能退出、
/// 退出后对局状态一字未改。
void main() {
  const List<Coord> battleship = <Coord>[
    Coord(0, 0),
    Coord(0, 1),
    Coord(0, 2),
    Coord(0, 3),
  ];

  /// 双方都摆满标准编制后开战，再把 P2 的战舰打掉 3 格，好让浮窗里有非零数据。
  GameSession battleReady() {
    final GameSession session = GameSession();
    for (final Side side in Side.values) {
      final Board board = session.board(side);
      board.place(ShipType.battleship, const Coord(0, 0), Direction.right);
      board.place(ShipType.cruiser, const Coord(2, 0), Direction.right);
      board.place(ShipType.cruiser, const Coord(2, 4), Direction.right);
      board.place(ShipType.destroyer, const Coord(4, 0), Direction.right);
      board.place(ShipType.destroyer, const Coord(4, 2), Direction.right);
      board.place(ShipType.destroyer, const Coord(4, 4), Direction.right);
      board.place(ShipType.destroyer, const Coord(4, 6), Direction.right);
      board.place(ShipType.submarine, const Coord(6, 0), Direction.down);
      board.place(ShipType.submarine, const Coord(6, 2), Direction.down);
    }
    session.beginBattle();
    for (int i = 0; i < 3; i++) {
      session.board(Side.player2).shoot(battleship[i]);
    }
    return session;
  }

  Future<void> pumpBattle(
    WidgetTester tester,
    GameSession session, {
    BattleLayoutMode mode = BattleLayoutMode.alternating,
  }) async {
    // 按设计稿的 390×844 竖屏跑，模式 1 的棋盘才能是 374 的正方形。
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<GameSession>(
        create: (_) => session,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: BattlePage(initialMode: mode),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('模式 1：条卡尺寸与预留高度一致，且点击能打开浮窗', (WidgetTester tester) async {
    final GameSession session = battleReady();
    await pumpBattle(tester, session);

    final Finder card = find.byType(FleetStatusCard);
    expect(card, findsOneWidget);
    // 条卡高度是模式 1 反算棋盘边长的依据，必须与常量一致，否则棋盘会被压小或整列溢出。
    expect(tester.getSize(card).height, FleetStatusCard.denseHeight);
    // 棋盘仍是满宽正方形（390 - 左右各 8）。
    expect(find.text('对局情况'), findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(find.byType(FleetStatusDialog), findsOneWidget);
    expect(find.text('FLEET STATUS'), findsOneWidget);
    // 浮窗里是双方数据：P2 的战舰中 3 格、P1 全须全尾。
    // 条卡还在浮窗背后，同样的文字会出现两处，所以按浮窗范围找。
    expect(
      find.descendant(
        of: find.byType(FleetStatusDialog),
        matching: find.text('沉 0 · 中弹 3 格'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(FleetStatusDialog),
        matching: find.text('沉 0 · 中弹 0 格'),
      ),
      findsOneWidget,
    );
    expect(find.text('剩余舰'), findsNWidgets(2));
  });

  testWidgets('模式 1：轻点浮窗外的空白处即关闭，对局状态不变', (WidgetTester tester) async {
    final GameSession session = battleReady();
    final Side before = session.current;
    final Phase phaseBefore = session.phase;

    await pumpBattle(tester, session);
    await tester.tap(find.byType(FleetStatusCard));
    await tester.pumpAndSettle();
    expect(find.byType(FleetStatusDialog), findsOneWidget);

    // (12, 300) 落在遮罩上：浮窗左右各留 25px 边，这个点在卡片外侧。
    await tester.tapAt(const Offset(10, 300));
    await tester.pumpAndSettle();

    expect(find.byType(FleetStatusDialog), findsNothing);
    expect(session.current, before);
    expect(session.phase, phaseBefore);
  });

  testWidgets('模式 1：「关闭」按钮同样能退出浮窗', (WidgetTester tester) async {
    await pumpBattle(tester, battleReady());
    await tester.tap(find.byType(FleetStatusCard));
    await tester.pumpAndSettle();

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(find.byType(FleetStatusDialog), findsNothing);
  });

  testWidgets('模式 2：数字面板在「取消」下方，点击同样打开浮窗', (WidgetTester tester) async {
    final GameSession session = battleReady();
    await pumpBattle(tester, session, mode: BattleLayoutMode.dual);

    final Finder mini = find.byType(FleetStatusMini);
    expect(mini, findsOneWidget);
    // 面板必须落在「取消」按钮下方，而不是贴着屏幕底边。
    final double cancelBottom = tester.getRect(find.text('取消')).bottom;
    expect(tester.getRect(mini).top, greaterThan(cancelBottom));
    expect(tester.getRect(mini).bottom, lessThan(844));

    await tester.tap(mini);
    await tester.pumpAndSettle();

    expect(find.byType(FleetStatusDialog), findsOneWidget);
    expect(find.text('FLEET STATUS'), findsOneWidget);

    await tester.tapAt(const Offset(10, 300));
    await tester.pumpAndSettle();
    expect(find.byType(FleetStatusDialog), findsNothing);
    expect(session.phase, Phase.battle);
  });
}
