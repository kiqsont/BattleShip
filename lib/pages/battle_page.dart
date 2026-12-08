import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/battle_layout.dart';
import '../core/board.dart';
import '../core/fleet_summary.dart';
import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import '../widgets/battle_views.dart';
import '../widgets/board_grid.dart';
import '../widgets/fleet_status_card.dart';
import '../widgets/fleet_status_dialog.dart';

/// 对战页外壳：持有「当前用哪种版式」与全部对局交互，棋盘区按模式委派给
/// 两个彼此独立的视图，方便后续分别优化：
/// - [BattleLayoutMode.alternating] → [AlternatingBoardView]：单盘，随换手交替；
/// - [BattleLayoutMode.dual] → [DualBoardView]：两块攻击记录盘同屏，
///   上 = P1 / 下 = P2 固定绑定，换手只切换哪块可点，不交换显示内容。
///
/// 两个视图共用同一套 `visualFor` / `onCellTap` 回调和同一个 [GameSession]，
/// 因此切换模式只改变布局，不会重置对局、选点或扫射状态。
/// 状态信息的排布按模式区分：
/// - 模式 1：棋盘受屏幕**宽度**限制，状态行横放在顶部最省地方（含眼睛按钮、
///   齐射后的「击中 n」）；
/// - 模式 2：两块棋盘受**高度**限制，把「谁行动 / 模式 / 扫射次数 / 击中 n /
///   次数步进 / 瞄准 / 开火 / 取消」全部收成**左侧一竖列**与棋盘并排；顶部
///   状态行和底部动作栏都不渲染，两整行的高度全部让给棋盘，棋盘因此达到最大。
/// 对战页一律不显示未揭开的黑色舰位。模式 1 的「眼睛按钮」**只有长按（按住
/// 不放）才生效**，把攻击记录盘从「对方海域」切到「当前行动方自己的海域」，
/// 松手立刻恢复；单击没有任何效果。两态都只画红色命中（带 B/C/D/S 舰型字母）/
/// 灰色落空 / 已击沉的公开船型；想看自己完整的黑色舰队，请回主菜单
/// Player 1 / Player 2。一同扫射打过的格子一律盖成灰色圆圈，看不出哪格命中；
/// 本轮命中总数写在圈里，状态行 / 左竖列同步显示「击中 n」（对齐 Qt 版 TurnBar）。
/// 查看态不写入任何对局数据；返回主菜单也不重置进度 —— 进度只在本次运行的
/// 内存里保留，退出 App 即清零。
/// 「一同扫射」次数步进器的上限恒等于当前行动方已累积的额度：不能调到超过
/// 可用次数，次数超额时「瞄准 / 开火」都不可用，状态机里也会二次拒绝。
class BattlePage extends StatefulWidget {
  const BattlePage({
    super.key,
    this.initialMode = BattleLayoutMode.alternating,
  });

  /// 进入对战时的初始模式。默认沿用原来的交替版式；后续若在菜单或设置页
  /// 增加模式选择，只需把选中的 [BattleLayoutMode] 传进来，无需改本页逻辑。
  final BattleLayoutMode initialMode;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage>
    with WidgetsBindingObserver {
  late BattleLayoutMode _mode;

  /// 用户填的「本次用几次扫射」。它只是期望值，真正显示 / 提交时用
  /// [_volleyCountFor] 夹到当前额度以内 —— 换手、额度清零或消耗后会自动收敛。
  int _volleyCount = 1;
  bool _resultShown = false;

  /// 最近一次「一同扫射」的命中格数与发起方。对应 Qt 版 TurnBar::setHits：
  /// 这个常驻 label 与棋盘上本轮每个灰圈里的数字是同一个值。
  /// 下次点格子 / 瞄准 / 取消就清掉；换手后由 [_volleyHitsSide] 兜底隐藏。
  int? _volleyHits;
  Side? _volleyHitsSide;

  bool _showVolleyHits(Side attacker, bool armed) =>
      _volleyHits != null && _volleyHitsSide == attacker && !armed;

  void _clearVolleyHits() {
    if (_volleyHits == null && _volleyHitsSide == null) return;
    setState(() {
      _volleyHits = null;
      _volleyHitsSide = null;
    });
  }

  /// 模式 1 的眼睛按钮：**只有长按**才显示己方海域的攻击记录，松手立刻恢复。
  /// 单击完全不生效 —— 按下时只启动一个计时器，没到阈值就抬起不会有任何变化。
  /// 状态只存在内存里，绝不进 GameSession。
  static const Duration _peekHoldDelay = Duration(milliseconds: 300);
  bool _peek = false;
  Timer? _peekHoldTimer;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    // 按住期间若切到后台 / 锁屏，pointer up 可能永远不来，必须兜底复位，
    // 否则回到 App 会一直停留在「查看己方海域」而非攻击盘。
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _cancelPeekHold();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 长按期间若切到后台 / 锁屏，pointer up 可能永远不来，必须兜底复位，
    // 否则回到 App 会一直停留在「查看己方海域」而非攻击盘。
    if (state != AppLifecycleState.resumed &&
        (_peek || _peekHoldTimer != null)) {
      _cancelPeekHold();
      _setPeek(false);
    }
  }

  void _setPeek(bool value) {
    if (_peek != value) setState(() => _peek = value);
  }

  void _cancelPeekHold() {
    _peekHoldTimer?.cancel();
    _peekHoldTimer = null;
  }

  void _onPeekDown() {
    _cancelPeekHold();
    // 到达长按阈值才显示：单击（含稍慢的点击）不会有任何一帧闪现。
    _peekHoldTimer = Timer(_peekHoldDelay, () {
      _peekHoldTimer = null;
      if (mounted) _setPeek(true);
    });
  }

  void _onPeekUp() {
    _cancelPeekHold();
    _setPeek(false);
  }

  void _onPeekCancel() {
    _cancelPeekHold();
    _setPeek(false);
  }

  @override
  Widget build(BuildContext context) {
    final GameSession s = context.watch<GameSession>();
    final Side attacker = s.current;
    final bool armed = s.isVolleyArmed(attacker);
    final bool battle = s.phase == Phase.battle;

    _maybeShowResult(context, s);

    return Scaffold(
      appBar: AppBar(
        title: const Text('对战'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回主菜单（对局进度会保留）',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              // 模式 1 保留顶部状态行 + 底部动作栏；模式 2 把两者全部收进
              // 左侧竖列，省下两整行高度，让受高度限制的双棋盘达到最大。
              if (_mode == BattleLayoutMode.alternating)
                _statusRow(s, attacker, armed),
              Expanded(
                child: _mode == BattleLayoutMode.alternating
                    ? AlternatingBoardView(
                        key: const ValueKey<BattleLayoutMode>(
                            BattleLayoutMode.alternating),
                        attacker: attacker,
                        visualFor: _visualBuilder(s),
                        onCellTap: (Side owner, Coord c) =>
                            _onCellTap(context, s, owner, c),
                        peek: _peek,
                        // 条卡常驻在棋盘正下方，点它看放大浮窗（见 _fleetCard）。
                        footer: _fleetCard(context, s),
                        footerExtent: FleetStatusCard.denseHeight,
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // 全部状态与操作固定在左边，棋盘区占右侧全部宽度。
                          _sideToolbar(
                              context, s, attacker, armed, battle),
                          Expanded(
                            child: DualBoardView(
                              key: const ValueKey<BattleLayoutMode>(
                                  BattleLayoutMode.dual),
                              attacker: attacker,
                              visualFor: _visualBuilder(s),
                              onCellTap: (Side owner, Coord c) =>
                                  _onCellTap(context, s, owner, c),
                            ),
                          ),
                        ],
                      ),
              ),
              // 模式 2 的动作按钮已并入左侧竖列，底部不再占一行。
              if (_mode == BattleLayoutMode.alternating)
                _actionBar(context, s, attacker, armed, battle),
            ],
          ),
        ),
      ),
    );
  }

  void _onModeChanged(BattleLayoutMode m) {
    setState(() {
      _mode = m;
      // 切模式时收起查看态，并取消尚未触发的长按计时器。
      _cancelPeekHold();
      _peek = false;
    });
  }

  /// 模式 1 的顶部横排状态行：棋盘宽度受限，这行只占 24px 高度最划算。
  /// 一同扫射发射后在这里常驻显示「击中 n」，不占棋盘任何空间。
  Widget _statusRow(GameSession s, Side attacker, bool armed) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: <Widget>[
          Text(
            '${sideTitle(attacker)} 行动',
            style: const TextStyle(
                color: AppColors.sealRed,
                fontSize: 14,
                fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          // 一同扫射的命中数在这里和灰圈里同时报出，棋盘上不显示命中位置。
          if (_showVolleyHits(attacker, armed))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '击中 ${_volleyHits!}',
                style: const TextStyle(
                    color: AppColors.sealRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w700),
              ),
            ),
          Text(
            armed
                ? '已选 ${s.selectedCount(attacker)}/${s.volleyTarget(attacker)}'
                : '扫射 ${s.volleyCredits(attacker)} 次',
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 12),
          ),
          const SizedBox(width: 8),
          // 眼睛按钮只属于模式 1，且不额外占一行，棋盘高度完全不变。
          if (_mode == BattleLayoutMode.alternating) ...<Widget>[
            _peekButton(),
            const SizedBox(width: 6),
          ],
          BattleModeSwitch(mode: _mode, onChanged: _onModeChanged),
        ],
      ),
    );
  }

  /// 模式 2 的左侧竖列：从上往下依次是「谁行动 / 模式 / 扫射次数 /（齐射后）
  /// 击中 n / - 1 + / 瞄准 / 开火 / 取消」。顶部状态行与底部动作栏都不渲染，省下的两整行高度
  /// 全部变成棋盘边长；76px 窄列落在棋盘区原有的留白里，不会遮挡棋盘。
  /// 外层滚动只作小屏 / 字体放大 / 齐射选点多行文本时的兜底，正常不滚动。
  Widget _sideToolbar(BuildContext context, GameSession s, Side attacker,
      bool armed, bool battle) {
    return SizedBox(
      width: 76,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const SizedBox(height: 6),
            // 1. 当前行动方
            Text(
              '${sideTitle(attacker)}\n行动',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.sealRed,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.2),
            ),
            const SizedBox(height: 8),
            // 2. 模式切换
            BattleModeSwitch(mode: _mode, onChanged: _onModeChanged),
            const SizedBox(height: 8),
            // 3. 扫射次数（齐射选点时额外补一行已选进度）
            Text(
              '扫射 ${s.volleyCredits(attacker)} 次',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 11),
            ),
            if (_showVolleyHits(attacker, armed))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '击中 ${_volleyHits!}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.sealRed,
                      fontSize: 11,
                      fontWeight: FontWeight.w700),
                ),
              ),
            if (armed)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '已选 ${s.selectedCount(attacker)}/${s.volleyTarget(attacker)}',
                  style:
                      const TextStyle(color: AppColors.sealRed, fontSize: 10),
                ),
              ),
            const SizedBox(height: 8),
            // 4. 次数步进
            _volleyStepper(s, attacker, armed, battle),
            const SizedBox(height: 10),
            // 5~7. 三个动作按钮，与模式 1 底部动作栏共用同一套回调
            SizedBox(
                width: 68, child: _aimButton(s, attacker, armed, battle)),
            const SizedBox(height: 6),
            SizedBox(
                width: 68,
                child: _fireButton(context, s, attacker, armed, battle)),
            const SizedBox(height: 6),
            SizedBox(
                width: 68,
                child: _cancelButton(s, attacker, armed, battle)),
            // 以下属于「战况区」：一条比按钮窄的细横线隔开，间距合计 ≈ 一个
            // 「瞄准」按钮的高度（16 + 1 + 15 = 32），读起来是操作区的收尾。
            const SizedBox(height: 16),
            Container(width: 56, height: 1, color: AppColors.hairline),
            const SizedBox(height: 15),
            _fleetMini(context, s),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  /// 模式 1 的「对局情况」条卡：常驻在棋盘正下方，整张卡都是点击热区。
  /// 只读快照，取数不触发任何状态变更。
  Widget _fleetCard(BuildContext context, GameSession s) {
    return FleetStatusCard(
      player1: summarizeFleet(s.board(Side.player1)),
      player2: summarizeFleet(s.board(Side.player2)),
      current: s.current,
      onTap: () => _showFleetStatus(context, s),
    );
  }

  /// 模式 2 左竖列底部的数字面板：76px 宽画不出条码，只报每方剩余 / 已沉 / 中弹。
  Widget _fleetMini(BuildContext context, GameSession s) {
    return FleetStatusMini(
      player1: summarizeFleet(s.board(Side.player1)),
      player2: summarizeFleet(s.board(Side.player2)),
      current: s.current,
      onTap: () => _showFleetStatus(context, s),
    );
  }

  /// 打开「对局情况」放大浮窗。两种模式共用同一份浮窗：轻点遮罩空白处、
  /// 或浮窗里的「关闭」都能退出，期间棋盘不可点、对局状态一律不动。
  void _showFleetStatus(BuildContext context, GameSession s) {
    showFleetStatusDialog(
      context,
      player1: summarizeFleet(s.board(Side.player1)),
      player2: summarizeFleet(s.board(Side.player2)),
      current: s.current,
    );
  }

  /// 眼睛按钮只支持**长按**：按住超过 [_peekHoldDelay] 才切到「我方海域的
  /// 攻击记录盘」，松手立刻回到可攻击的目标盘；单击完全无效果。
  ///
  /// 眼睛只切换「看哪块盘」，绘制规则始终隐藏未揭开的黑色舰位：
  /// 只显示红色命中 / 灰色落空 / 已击沉的公开船型。
  /// 接原始指针而不是 onTap：长短按由计时器判定，松手也没有点击判定的延迟。
  /// 不加 Tooltip（长按弹出的提示会遮住棋盘），用 Semantics 承担可访问性。
  Widget _peekButton() {
    return Semantics(
      button: true,
      label: '长按查看我方被攻击记录，松开返回攻击盘',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _onPeekDown(),
        onPointerUp: (_) => _onPeekUp(),
        onPointerCancel: (_) => _onPeekCancel(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: 28,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
                color: _peek ? AppColors.sealRed : AppColors.hairline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _peek ? Icons.visibility : Icons.visibility_off,
            size: 14,
            color: _peek ? AppColors.sealRed : AppColors.inkSoft,
          ),
        ),
      ),
    );
  }

  /// 模式 1 的底部操作栏：把原先两行（次数调节 + 三个大按钮）压成一行
  /// 30px 高的小按钮，说明文字改由 tooltip 承载。模式 2 不渲染这一行，
  /// 同样的控件按竖列摆在 [_sideToolbar] 里。
  Widget _actionBar(BuildContext context, GameSession s, Side attacker,
      bool armed, bool battle) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 7),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: <Widget>[
          _volleyStepper(s, attacker, armed, battle),
          const SizedBox(width: 6),
          Expanded(child: _aimButton(s, attacker, armed, battle)),
          const SizedBox(width: 6),
          Expanded(
              child: _fireButton(context, s, attacker, armed, battle)),
          const SizedBox(width: 6),
          Expanded(child: _cancelButton(s, attacker, armed, battle)),
        ],
      ),
    );
  }

  /// 本次实际生效的扫射次数：上限恒等于当前可用额度，下限 0（额度为 0 时
  /// 显示 0）。换手、额度清零或消耗后，不必额外 setState 就会自动收敛，
  /// 因此界面上永远不可能出现「数值大于扫射次数」。
  int _volleyCountFor(GameSession s, Side attacker) {
    final int credits = s.volleyCredits(attacker);
    return _volleyCount > credits ? credits : _volleyCount;
  }

  /// 「- 1 +」次数步进器，底部栏与左侧竖列共用。
  /// 只能在「对战中、未瞄准、还有额度」时调整，且 [-] 不低于 1、[+] 不高于
  /// 当前额度；一旦瞄准就锁住，避免显示值与实际目标格数不一致。
  Widget _volleyStepper(
      GameSession s, Side attacker, bool armed, bool battle) {
    final int credits = s.volleyCredits(attacker);
    final int count = _volleyCountFor(s, attacker);
    final bool editable = battle && !armed && credits > 0;
    return Tooltip(
      message: credits > 0
          ? '扫射次数 · 每次覆盖 $kCellsPerVolley 格 · 最多 $credits 次'
          : '扫射次数 · 每次覆盖 $kCellsPerVolley 格 · 仅击沉才得次数',
      child: SizedBox(
        width: 68,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _stepper(Icons.remove, editable && count > 1
                ? () => setState(() => _volleyCount = count - 1)
                : null),
            SizedBox(
              width: 20,
              child: Text('$count',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      color: credits > 0 ? AppColors.ink : AppColors.muted)),
            ),
            _stepper(Icons.add, editable && count < credits
                ? () => setState(() => _volleyCount = count + 1)
                : null),
          ],
        ),
      ),
    );
  }

  /// 三个动作按钮抽成方法，保证模式 1 底部栏与模式 2 左侧竖列的启用条件
  /// 完全一致（含查看态与次数上限拦截），不会两处逻辑走偏。
  Widget _aimButton(GameSession s, Side attacker, bool armed, bool battle) {
    final int credits = s.volleyCredits(attacker);
    final int count = _volleyCountFor(s, attacker);
    final bool withinCredits = count > 0 && count <= credits;
    return _actionButton(
      '瞄准',
      onPressed: battle && !armed && !_peek && withinCredits
          ? () {
              _clearVolleyHits();
              s.armVolley(attacker, count);
            }
          : null,
    );
  }

  Widget _fireButton(BuildContext context, GameSession s, Side attacker,
      bool armed, bool battle) {
    final int credits = s.volleyCredits(attacker);
    final int count = _volleyCountFor(s, attacker);
    // 次数大于可用扫射额度时不允许开火（正常路径下步进器已经锁死上限，
    // 这里与 GameSession.fireVolley 的守卫一起构成第二、第三道保险）。
    final bool withinCredits = count > 0 && count <= credits;
    return _actionButton(
      '开火',
      filled: true,
      onPressed: battle && armed && !_peek && withinCredits
          ? () => _fireVolley(context, s, attacker)
          : null,
    );
  }

  Widget _cancelButton(
      GameSession s, Side attacker, bool armed, bool battle) {
    return _actionButton(
      '取消',
      onPressed: battle && armed
          ? () {
              _clearVolleyHits();
              s.cancelVolley(attacker);
            }
          : null,
    );
  }

  Widget _stepper(IconData icon, VoidCallback? onPressed) {
    return SizedBox(
      width: 24,
      height: 24,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
        icon: Icon(icon, size: 14),
        onPressed: onPressed,
      ),
    );
  }

  Widget _actionButton(String label,
      {required VoidCallback? onPressed, bool filled = false}) {
    const double h = 30;
    final RoundedRectangleBorder shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6));
    const TextStyle text =
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
    final ButtonStyle style = filled
        ? FilledButton.styleFrom(
            minimumSize: const Size(0, h),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: text,
            shape: shape,
          )
        : OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            minimumSize: const Size(0, h),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: const BorderSide(color: AppColors.hairline),
            textStyle: text,
            shape: shape,
          );
    return SizedBox(
      height: h,
      child: filled
          ? FilledButton(
              onPressed: onPressed, style: style, child: Text(label))
          : OutlinedButton(
              onPressed: onPressed, style: style, child: Text(label)),
    );
  }

  /// 格子绘制规则由页面统一提供，两种模式共用，且**只画攻击记录**：
  /// 未揭开的格子一律空白（无论这块盘归谁），绝不在对战页暴露任何舰位；
  /// 只有已打过的格子才显示落空 / 命中 / 击沉。
  /// 单发命中与击沉都标出 B/C/D/S 舰型字母（对齐 Qt 版 Hit 贴图）；
  /// **一同扫射打过的格子整片盖成灰色圆圈**，看不出哪格命中、也不显示舰型；
  /// 圈里的数字是该轮命中总数，「击中 n」label 报的是同一个数（VolleyCover）。
  /// 想看自己的布局，请回主菜单点 Player 1 / Player 2。
  BattleVisualBuilder _visualBuilder(GameSession s) {
    return (Side owner, Coord c) {
      final Board board = s.board(owner);
      final CellView v = board.view(c);
      final Direction? head = v.isHead ? v.direction : null;
      final bool isTarget = owner == otherSide(s.current);
      if (!v.resolved) {
        // 齐射选点只可能落在当前行动方的目标盘上。
        if (isTarget && s.phase == Phase.battle && s.isSelected(s.current, c)) {
          return const CellVisual(CellKind.selected);
        }
        return const CellVisual(CellKind.empty);
      }
      // 齐射遮盖优先于一切：命中 / 落空 / 击沉一律画成同一个灰圈，
      // 圈里只写本轮一共命中几格。
      if (v.volley) {
        return CellVisual(CellKind.volleyCover,
            volleyHits: v.volleyHits >= 0 ? v.volleyHits : null);
      }
      if (!v.occupied) return const CellVisual(CellKind.miss);
      if (v.sunk) {
        return CellVisual(CellKind.sunk,
            headDirection: head, shipType: v.type);
      }
      return CellVisual(CellKind.hit, shipType: v.type);
    };
  }

  void _onCellTap(BuildContext context, GameSession s, Side owner, Coord c) {
    if (_peek || s.phase != Phase.battle) return;
    if (owner != otherSide(s.current)) return; // 自己的海域不可点
    // 和 Qt 版 onCellActivated 一样：下一次点格子就撤掉上次的「击中 n」。
    _clearVolleyHits();

    if (s.isVolleyArmed(s.current)) {
      if (!s.toggleSelection(s.current, c)) {
        _snack(context, '这一格不能再选了');
      }
    } else {
      final ShotResult r = s.fireAt(s.current, c);
      if (r == ShotResult.alreadyResolved) {
        _snack(context, '这一格已经打过了');
      }
    }
    _maybeShowResult(context, s);
  }

  void _fireVolley(BuildContext context, GameSession s, Side attacker) {
    if (_peek) return; // 临时查看态不允许顺手开火
    // 兜底：次数超过可用额度时直接拒绝开火，不给状态机任何机会扣额度。
    final int count = _volleyCountFor(s, attacker);
    if (count <= 0 || count > s.volleyCredits(attacker)) {
      _snack(context, '扫射次数超过可用额度，请重新选择');
      return;
    }
    final VolleyOutcome o = s.fireVolley(attacker);
    // 常驻 label（对应 Qt 版 TurnBar::setHits）+ 一次性 snack 都只报数字，
    // 棋盘上 5 格全部盖成带同样数字的灰色圆圈，绝不把命中位置画出来。
    setState(() {
      _volleyHits = o.hits;
      _volleyHitsSide = attacker;
    });
    _snack(context, '一同扫射：击中 ${o.hits} 格，消耗 ${o.cost} 次扫射');
    _maybeShowResult(context, s);
  }

  void _maybeShowResult(BuildContext context, GameSession s) {
    if (s.phase != Phase.finished || _resultShown) return;
    _resultShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dlg) => AlertDialog(
          title: const Text('对局结束'),
          content: Text('${sideTitle(s.winner ?? s.current)} 获胜！'),
          actions: <Widget>[
            OutlinedButton(
              // 保留双方布局，清空射击记录再打一局。
              onPressed: () {
                s.beginBattle();
                if (context.mounted) setState(() => _resultShown = false);
                Navigator.of(dlg).pop();
              },
              child: const Text('再来一局'),
            ),
            FilledButton(
              // 不重置对局：主菜单会显示「查看战果」，进度仍被保存。
              onPressed: () {
                Navigator.of(dlg).pop();
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('返回主菜单'),
            ),
          ],
        ),
      );
    });
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(milliseconds: 900)),
    );
  }
}
