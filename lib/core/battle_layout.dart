/// 对战页的两种版式（模式 1 / 模式 2）。
///
/// 两种模式**共用同一套对局状态与射击规则**（GameSession、开火 / 齐射 / 换手），
/// 差别只在「棋盘怎么摆」：
/// - [BattleLayoutMode.alternating]：一次只显示一块棋盘，随换手自动切到新的攻击目标；
/// - [BattleLayoutMode.dual]：两块攻击记录盘同屏，**上 = Player 1 的攻击记录、
///   下 = Player 2 的攻击记录**，位置与数据源固定，换手只切换哪块盘可点，
///   绝不交换两块的显示内容。
///
/// 重要约定：**对战页不显示任何一方的黑色部署舰位**。双人同设备轮流递手机，
/// 若能看到自己的布局就会泄密；想看自己完整的黑色舰队，请返回主菜单点
/// Player 1 / Player 2（只读查看页）。
/// 模式 1 状态行的眼睛按钮只是把「攻击记录盘」从对方海域切到自己海域，两态
/// 都只画红色命中 / 灰色落空 / 已击沉的公开船型 / 带命中数的齐射灰圈，绝不显示黑色舰位。**只有
/// 长按（按住不放）才显示，松手即恢复，单击完全无效**。瞬时 UI 状态，
/// 不持久化、不写入对局数据。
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
      ? '单棋盘 · 长按眼睛看我方被攻击记录，松手回到攻击盘'
      : '双棋盘 · 上为 P1 攻击记录 / 下为 P2 攻击记录，位置固定不随换手交换';

  BattleLayoutMode get toggled => this == BattleLayoutMode.alternating
      ? BattleLayoutMode.dual
      : BattleLayoutMode.alternating;
}
