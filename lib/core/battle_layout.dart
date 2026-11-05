/// 对战页的两种版式（模式 1 / 模式 2）。
///
/// 两种模式**共用同一套对局状态与射击规则**（GameSession、开火 / 齐射 / 换手），
/// 差别只在「棋盘怎么摆、怎么给两位玩家看」：
/// - [BattleLayoutMode.alternating]：一次只显示一块棋盘，用「敌方 / 我方」标签切换；
/// - [BattleLayoutMode.dual]：两块棋盘同时显示在屏幕上。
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

  /// 切换条下方的一行说明。
  String get hint => this == BattleLayoutMode.alternating
      ? '单棋盘 · 敌方 / 我方切换，轮流递手机'
      : '双棋盘 · 双方海域同屏，舰位彼此可见';

  BattleLayoutMode get toggled => this == BattleLayoutMode.alternating
      ? BattleLayoutMode.dual
      : BattleLayoutMode.alternating;
}

/// 模式 1 中，当前那块棋盘显示谁的海域。
/// 这是「交替」模式内部的视图状态，与对局状态无关。
enum BattleBoardView { enemy, own }

extension BattleBoardViewInfo on BattleBoardView {
  String get label => this == BattleBoardView.enemy
      ? '敌方海域 · 可点'
      : '我方海域 · 只读';
}
