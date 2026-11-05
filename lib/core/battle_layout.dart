/// 对战页的两种版式（模式 1 / 模式 2）。
///
/// 两种模式**共用同一套对局状态与射击规则**（GameSession、开火 / 齐射 / 换手），
/// 差别只在「棋盘怎么摆」：
/// - [BattleLayoutMode.alternating]：一次只显示一块棋盘，随换手自动切到新的攻击目标；
/// - [BattleLayoutMode.dual]：两块攻击记录盘同时显示在屏幕上。
///
/// 重要约定：**对战页不显示任何一方的舰位**。双人同设备轮流递手机，若能看到
/// 自己的布局就会泄密；想查看自己的舰队，请返回主菜单点 Player 1 / Player 2。
///
/// 这个枚举刻意放在 core、不依赖 Flutter：后续无论在菜单、设置页还是对战页里
/// 选择模式，都可以直接复用，并作为 `BattlePage.initialMode` 传进去。
enum BattleLayoutMode { alternating, dual }

extension BattleLayoutModeInfo on BattleLayoutMode {
  /// 面向用户的模式编号，从 1 开始。
  int get number => index + 1;

  /// 切换按钮上的短标签（小屏要放得下图标 + 文字）。
  String get label => this == BattleLayoutMode.alternating
      ? '模式1 · 交替'
      : '模式2 · 同屏';

  /// 长按切换按钮时显示的说明。
  String get hint => this == BattleLayoutMode.alternating
      ? '单棋盘 · 只显示当前攻击目标，随换手自动交替'
      : '双棋盘 · 两位玩家的攻击记录同屏，均不显示舰位';

  BattleLayoutMode get toggled => this == BattleLayoutMode.alternating
      ? BattleLayoutMode.dual
      : BattleLayoutMode.alternating;
}
