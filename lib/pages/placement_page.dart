import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/board.dart';
import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/ship.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import '../widgets/board_grid.dart';
import '../widgets/ship_drag.dart';
import '../widgets/ship_palette.dart';

/// 一次布局计算的结果：用哪种版式、棋盘边长、按钮组能分到的宽 / 高。
class _LayoutPlan {
  const _LayoutPlan(this.layout, this.boardSize, this.extent);

  final PaletteLayout layout;
  final double boardSize;
  final double extent;
}

/// 对应 Qt 版 PlacementView + ShipPalette + ShipDrag。
///
/// 版式目标：**棋盘尽可能大**。同一套按钮按当前屏幕尺寸自动选排布——
/// 宽而矮的屏走「左侧竖栏」，窄而高的手机竖屏走「棋盘下方横栏」，
/// 由 [_plan] 分别估算两种版式的棋盘边长，取更大的那个。
/// 棋盘边长先按按钮组的「最小占位」锁定，之后所有剩余的宽 / 高都分给按钮，
/// 所以把按钮放大不会挤掉任何一格棋盘。整页不用任何滚动视图，返回固定在左上角。
///
/// 舰种按钮和棋盘上已放置的舰都是 Draggable 源，统一落到棋盘格子的 DragTarget；
/// 拖动时手指上方有跟手预览，棋盘上同时画出整艘舰的落点虚影
/// （可放=墨色，不可放=朱红）。从棋盘拖起时抓哪格放哪格、方向保持不变。
/// 备用交互：点按钮选舰 → 点棋盘落子；点已放置的舰 = 移动；长按 = 整艘收回。
class PlacementPage extends StatefulWidget {
  const PlacementPage({super.key, required this.side});

  final Side side;

  @override
  State<PlacementPage> createState() => _PlacementPageState();
}

class _PlacementPageState extends State<PlacementPage> {
  ShipType? _selected;
  Direction _direction = Direction.down;
  Coord? _movingHead;

  // 拖放期间的临时状态：载荷（新舰 / 已有舰）、手指所在格、算出的落点船头、
  // 该落点是否合法。已有舰的载荷带原船头与抓取偏移，见 ShipDrag。
  ShipDrag? _drag;
  Coord? _hover;
  Coord? _hoverHead;
  bool _hoverValid = false;

  /// 先按最小按钮占位算出两种版式各自能达到的棋盘边长，选更大的那个；
  /// 再把「棋盘拿完之后剩下的空间」全部分给按钮组（侧栏宽度 / 底部栏高度）。
  /// 这样按钮能长到多大就长到多大，而棋盘边长始终不变。
  static _LayoutPlan _plan(double width, double height, bool compact) {
    final double pad = compact ? 4.0 : 10.0;
    final double gap = compact ? 3.0 : 6.0;
    final double top = compact ? 28.0 : 36.0;

    // 棋盘外围固定占用：只剩四周 padding（坐标数字已去掉，不再预留标签带）。
    final double chrome = pad * 2;
    // 顶部条与间隔之后，留给「棋盘区 + 按钮组」的整体高度。
    final double body = math.max(0.0, height - top - gap);

    // 版式 A：按钮在棋盘下方，占的是高度。
    final double minBottom = ShipPalette.heightFor(compact);
    final double bottomBoard = math.max(
      0.0,
      math.min(width - chrome, body - chrome - minBottom),
    );
    final double bottomExtent = math.min(
      ShipPalette.maxHeightFor(compact),
      math.max(minBottom, body - chrome - bottomBoard),
    );

    // 版式 B：按钮在棋盘左侧，占的是宽度。
    final double minSide = ShipPalette.widthFor(compact);
    final double sideBoard = math.max(
      0.0,
      math.min(width - minSide - chrome, body - chrome),
    );
    final double sideExtent = math.min(
      ShipPalette.maxWidthFor(compact),
      math.max(minSide, width - chrome - sideBoard),
    );

    return bottomBoard >= sideBoard
        ? _LayoutPlan(PaletteLayout.bottom, bottomBoard, bottomExtent)
        : _LayoutPlan(PaletteLayout.sidebar, sideBoard, sideExtent);
  }

  @override
  Widget build(BuildContext context) {
    final GameSession session = context.watch<GameSession>();
    final Board board = session.board(widget.side);
    // 对局一旦开始，布局就是「只读查看」：双人同设备不能在对战中改舰位，
    // 也不能让对手借这个页面看到自己的布阵。返回主菜单可继续对战。
    final bool readOnly = session.phase != Phase.placement;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool compact = constraints.maxWidth < 380 ||
                  constraints.maxHeight < 560;
              final double pad = compact ? 4.0 : 10.0;
              final double gap = compact ? 3.0 : 6.0;
              final double top = compact ? 28.0 : 36.0;
              final _LayoutPlan plan = _plan(
                  constraints.maxWidth, constraints.maxHeight, compact);
              final PaletteLayout layout = plan.layout;

              final Widget grid = BoardGrid(
                visualFor: (Coord c) => _visualFor(board, c, readOnly),
                // 只读时不叠加任何 DragTarget / GestureDetector，棋盘完全不可点。
                cellOverlayBuilder: readOnly
                    ? null
                    : (BuildContext ctx, Coord c) =>
                        _cellOverlay(ctx, session, board, c),
              );
              final Widget palette = _palette(session, board, compact, layout);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _topBar(board, compact, top, readOnly),
                  SizedBox(height: gap),
                  // 只读查看不需要舰种面板：棋盘占满剩余空间，底部只留
                  // 一条固定 36px 的信息条，既不会溢出，棋盘也更大。
                  if (readOnly) ...<Widget>[
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(pad),
                        child: Center(child: grid),
                      ),
                    ),
                    SizedBox(height: 36, child: _readOnlyBar(board)),
                  ] else if (layout == PaletteLayout.sidebar)
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.all(pad),
                              child: Center(child: grid),
                            ),
                          ),
                          SizedBox(width: plan.extent, child: palette),
                        ],
                      ),
                    )
                  else ...<Widget>[
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(pad),
                        child: Center(child: grid),
                      ),
                    ),
                    SizedBox(height: plan.extent, child: palette),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar(Board board, bool compact, double height, bool readOnly) {
    return SizedBox(
      height: height,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: compact ? 26 : 32,
            height: height,
            child: IconButton(
              padding: EdgeInsets.zero,
              iconSize: compact ? 15 : 18,
              tooltip: '返回',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          SizedBox(width: compact ? 3 : 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${sideTitle(widget.side)} ${readOnly ? '布局' : '布阵'} · 已放 '
                    '${board.ships.length}/${totalShipCount()} 艘',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: compact ? 11 : 14,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    readOnly
                        ? '对局进行中 · 仅供查看，不能改动布局'
                        : (_movingHead != null
                            ? '已选中一艘：点新位置移动，或点「收回」'
                            : '方向 ${directionLabel(_direction)} · 拖按钮落子 / 拖舰体换位 · 长按收回'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: readOnly || _movingHead != null
                          ? AppColors.sealRed
                          : AppColors.muted,
                      fontSize: compact ? 9 : 11,
                      height: 1.05,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _palette(GameSession session, Board board, bool compact,
      PaletteLayout layout) {
    return ShipPalette(
      board: board,
      selectedType: _selected,
      direction: _direction,
      layout: layout,
      compact: compact,
      moving: _movingHead != null,
      onRotate: () => setState(() => _direction = nextDirection(_direction)),
      onSelect: (ShipType t) => setState(() {
        _selected = t;
        _movingHead = null;
      }),
      onDragStarted: _onDragStarted,
      onDragEnd: _endDrag,
      onAutoPlace: () => _autoPlace(session, board),
      onClear: () => _clear(session, board),
      onSave: () => Navigator.of(context).pop(),
      onRecall: () => _recall(session, board),
    );
  }

  /// 只读查看页底部的一条紧凑信息栏（固定 36px，绝不挤压棋盘或溢出）。
  /// 主菜单的 Player 1 / Player 2 入口是查看自己舰队的唯一位置。
  Widget _readOnlyBar(Board board) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.lock_outline,
                size: 14, color: AppColors.muted),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '布局已锁定 · 已放 ${board.ships.length}/${totalShipCount()} 艘 · '
                  '被击沉 ${board.sunkCount()} 艘',
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.muted),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 28,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 11),
                ),
                child: const Text('返回主菜单'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 每个格子的透明落点区：DragTarget 接住「新舰」和「棋盘上拖起的已有舰」，
  /// GestureDetector 负责点按放置 / 长按收回；已有舰的格子同时是拖动源。
  Widget _cellOverlay(
      BuildContext context, GameSession session, Board board, Coord c) {
    Widget gestures() => GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => _onCellTap(context, session, board, c),
          onLongPress: () => _onLongPress(context, session, board, c),
          child: const SizedBox.expand(),
        );

    return DragTarget<ShipDrag>(
      hitTestBehavior: HitTestBehavior.translucent,
      onWillAcceptWithDetails: (DragTargetDetails<ShipDrag> d) {
        _setHover(c, d.data, board);
        // 一律接住，合法性在 onAccept 里给出明确提示，避免静默取消拖动。
        return true;
      },
      onMove: (DragTargetDetails<ShipDrag> d) => _setHover(c, d.data, board),
      onLeave: (ShipDrag? _) {
        if (_hover == c) _endDrag();
      },
      onAcceptWithDetails: (DragTargetDetails<ShipDrag> d) =>
          _onDrop(context, session, board, c, d.data),
      builder: (BuildContext context, List<ShipDrag?> candidate,
          List<dynamic> rejected) {
        final Ship? ship = board.shipAt(c);
        if (ship == null) return gestures();

        // 按住已放好的舰体任意一格即可整艘拖走；方向沿用该舰自身方向，
        // 与 Qt 版 HullPayload 的 fromBoard / sourceHead / grabOffset 一致。
        final ShipDrag payload = ShipDrag.fromShip(ship, c);
        return Draggable<ShipDrag>(
          data: payload,
          // 格子本身是全透明的，默认 deferToChild 收不到指针，拖动不会启动。
          hitTestBehavior: HitTestBehavior.translucent,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Transform.translate(
            offset: const Offset(-28, -66),
            child:
                ShipDragFeedback(type: ship.type, direction: ship.direction),
          ),
          onDragStarted: () => _onDragStarted(payload),
          onDragEnd: (DraggableDetails _) => _endDrag(),
          onDraggableCanceled: (Velocity _, Offset __) => _endDrag(),
          onDragCompleted: _endDrag,
          childWhenDragging: const SizedBox.expand(),
          child: gestures(),
        );
      },
    );
  }

  CellVisual _visualFor(Board board, Coord c, bool readOnly) {
    if (readOnly) {
      // 查看态：显示自己的舰位，以及对方打过的痕迹（落空 / 命中 / 击沉）。
      // 只读不叠加落点区，因此不会有任何编辑手势。
      final CellView v = board.view(c);
      final Direction? head = v.isHead ? v.direction : null;
      if (!v.resolved) {
        return v.occupied
            ? CellVisual(CellKind.ship, headDirection: head)
            : const CellVisual(CellKind.empty);
      }
      // 对手用「一同扫射」打过的格子同样整片盖住：这里也不泄露哪格命中，
      // 圈里依旧只写本轮命中总数。
      if (v.volley) {
        return CellVisual(CellKind.volleyCover,
            volleyHits: v.volleyHits >= 0 ? v.volleyHits : null);
      }
      if (!v.occupied) return const CellVisual(CellKind.miss);
      // 只读页同样显示被打中格子的舰型字母，与对战页的绘制规则保持一致。
      if (v.sunk) {
        return CellVisual(CellKind.sunk,
            headDirection: head, shipType: v.type);
      }
      return CellVisual(CellKind.hit, shipType: v.type);
    }
    final ShipDrag? drag = _drag;
    // 拖动虚影优先于棋盘现状，让重叠 / 越界一眼可见。
    // 新舰用当前方向、已有舰用它自己的方向；落点船头由抓取偏移反推。
    if (drag != null && _hover != null && _hoverHead != null) {
      final Ship candidate = Ship(drag.type, _hoverHead!, drag.direction);
      final bool covered =
          candidate.cells().any((Coord x) => x.isValid && x == c);
      if (covered) {
        return CellVisual(
          _hoverValid ? CellKind.ghostOk : CellKind.ghostBad,
          headDirection: c == candidate.head ? candidate.direction : null,
        );
      }
    }

    // 拖起已有舰时原位留白：棋盘上只保留一份「正在放下的舰」，
    // 不会因为原位还画着实体而看成两艘。
    if (drag?.fromBoard == true) {
      final Ship? source = board.shipAt(drag!.fromHead!);
      if (source != null && source.occupies(c)) {
        return const CellVisual(CellKind.empty);
      }
    }

    final CellView v = board.view(c);
    if (!v.occupied) return const CellVisual(CellKind.empty);
    final Ship? ship = board.shipAt(c);
    if (_movingHead != null && ship?.head == _movingHead) {
      return const CellVisual(CellKind.selected);
    }
    return CellVisual(
      v.sunk ? CellKind.sunk : CellKind.ship,
      headDirection: v.isHead ? v.direction : null,
      // 布阵阶段只画黑色舰体；万一沿用上一局的已击沉痕迹才补舰型字母。
      shipType: v.sunk ? v.type : null,
    );
  }

  void _onDragStarted(ShipDrag drag) {
    setState(() {
      _drag = drag;
      // 保留当前 hover：从棋盘拖起时起点格的 DragTarget 已先算出虚影，
      // 清空会让舰在手指开始移动前凭空消失。
      _movingHead = null;
      _selected = null;
    });
  }

  void _setHover(Coord c, ShipDrag drag, Board board) {
    final Coord head = drag.headForDrop(c);
    final bool valid;
    if (drag.fromBoard) {
      // 移动已有舰：把它自己从重叠校验里排除，否则「自己挡住自己」。
      valid = board.canPlaceIgnoring(
              drag.type, head, drag.direction, drag.fromHead!) ==
          PlacementError.none;
    } else {
      valid = board.remainingToPlace(drag.type) > 0 &&
          board.canPlace(drag.type, head, drag.direction) ==
              PlacementError.none;
    }
    if (_hover == c &&
        _hoverHead == head &&
        _hoverValid == valid &&
        _drag?.type == drag.type &&
        _drag?.direction == drag.direction &&
        _drag?.fromHead == drag.fromHead &&
        _drag?.grabOffset == drag.grabOffset) {
      return;
    }
    setState(() {
      _hover = c;
      _hoverHead = head;
      _drag = drag;
      _hoverValid = valid;
    });
  }

  void _endDrag() {
    if (_hover == null && _drag == null) return;
    setState(() {
      _hover = null;
      _hoverHead = null;
      _drag = null;
      _hoverValid = false;
    });
  }

  void _onDrop(BuildContext context, GameSession session, Board board, Coord c,
      ShipDrag drag) {
    final Coord head = drag.headForDrop(c);
    _endDrag();

    if (drag.fromBoard) {
      // 整艘搬走：先校验（忽略自己），再移除 + 重新放置，方向不变。
      final Coord from = drag.fromHead!;
      final PlacementError err =
          board.canPlaceIgnoring(drag.type, head, drag.direction, from);
      if (err != PlacementError.none) {
        _snack(context, placementErrorMessage(err));
        return;
      }
      board.removeShipAt(from);
      board.place(drag.type, head, drag.direction);
      setState(() => _movingHead = null);
      session.boardChanged();
      return;
    }

    if (board.remainingToPlace(drag.type) <= 0) {
      _snack(context, '这种舰已经放完了');
      return;
    }
    final PlacementError err = board.canPlace(drag.type, head, drag.direction);
    if (err != PlacementError.none) {
      _snack(context, placementErrorMessage(err));
      return;
    }
    board.place(drag.type, head, drag.direction);
    setState(() {
      _movingHead = null;
      _selected = board.remainingToPlace(drag.type) > 0 ? drag.type : null;
    });
    session.boardChanged();
  }

  void _onCellTap(
      BuildContext context, GameSession session, Board board, Coord c) {
    // 移动模式：把整艘舰挪到点击的格子（点击格作为新船头）。
    if (_movingHead != null) {
      final Coord oldHead = _movingHead!;
      final Ship? ship = board.shipAt(oldHead);
      if (ship == null) {
        setState(() => _movingHead = null);
        return;
      }
      final PlacementError err = board.canPlaceIgnoring(
          ship.type, c, ship.direction, oldHead);
      if (err != PlacementError.none) {
        _snack(context, placementErrorMessage(err));
        return;
      }
      board.removeShipAt(oldHead);
      board.place(ship.type, c, ship.direction);
      setState(() => _movingHead = null);
      session.boardChanged();
      return;
    }

    // 点到已放置的舰 → 进入移动模式。
    final Ship? existing = board.shipAt(c);
    if (existing != null) {
      setState(() {
        _movingHead = existing.head;
        _direction = existing.direction;
        _selected = null;
      });
      return;
    }

    if (_selected == null) {
      _snack(context, '先点一种舰，或直接拖过来');
      return;
    }
    _onDrop(context, session, board, c,
        ShipDrag(type: _selected!, direction: _direction));
  }

  void _onLongPress(
      BuildContext context, GameSession session, Board board, Coord c) {
    if (board.removeShipAt(c)) {
      setState(() => _movingHead = null);
      session.boardChanged();
      _snack(context, '已收回整艘舰');
    }
  }

  void _recall(GameSession session, Board board) {
    final Coord? head = _movingHead;
    if (head == null) return;
    board.removeShipAt(head);
    setState(() => _movingHead = null);
    session.boardChanged();
  }

  void _clear(GameSession session, Board board) {
    board.clear();
    setState(() {
      _movingHead = null;
      _selected = null;
    });
    _endDrag();
    session.boardChanged();
  }

  void _autoPlace(GameSession session, Board board) {
    board.clear();
    final math.Random rng = math.Random();
    for (final FleetEntry e in kFleet) {
      for (int n = 0; n < e.count; n++) {
        for (int attempt = 0; attempt < 500; attempt++) {
          final Coord head =
              Coord(rng.nextInt(kBoardSize), rng.nextInt(kBoardSize));
          final Direction dir = Direction.values[rng.nextInt(4)];
          if (board.place(e.type, head, dir)) break;
        }
      }
    }
    setState(() {
      _movingHead = null;
      _selected = null;
    });
    _endDrag();
    session.boardChanged();
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(milliseconds: 900)),
    );
  }
}
