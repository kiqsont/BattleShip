import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'battle_page.dart';
import 'placement_page.dart';
import 'rules_page.dart';

/// 对应 Qt 版 MenuPage 的竖排版式（src/ui/MenuPage.cpp::paintEvent）：
/// 封面按宽度等比贴顶铺满、完整保留画面，多出来的部分渐隐进墨色，
/// 按钮压在底部暗场上。
///
/// 注意：StartBackground.png 是 460x740 的竖版海报。旧实现把它塞进
/// height=120/180 的横条并用 BoxFit.cover，竖图铺满宽度后垂直方向被
/// 裁掉大半，只剩中间一小节，标题也被切断。这里改为按原始比例还原，
/// 不做任何裁切。
class MenuPage extends StatelessWidget {
  const MenuPage({super.key});

  static const String _artAsset = 'assets/images/StartBackground.png';
  static const double _artWidth = 460;
  static const double _artHeight = 740;

  // 深色封面上的文字与玻璃按钮层级。
  static const Color _textSoft = Color(0xCCFAF8F2);
  static const Color _textFaint = Color(0x8CFAF8F2);
  static const Color _glassEdge = Color(0x59FFFFFF);
  static const Color _glassFill = Color(0x14FFFFFF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints view) {
          final bool compact = view.maxHeight < 620;
          // 接近方形或横屏时按高度容纳整张海报，避免竖版比例被拉得过高。
          final bool wide = view.maxWidth > view.maxHeight * 0.85;
          final double artHeight = view.maxWidth * _artHeight / _artWidth;
          final double bottomPad = compact ? 16 : 28;

          final ButtonStyle glass = OutlinedButton.styleFrom(
            foregroundColor: AppColors.white,
            backgroundColor: _glassFill,
            side: const BorderSide(color: _glassEdge),
            minimumSize: Size(0, compact ? 44 : 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            textStyle:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          );
          final ButtonStyle start = FilledButton.styleFrom(
            backgroundColor: AppColors.sealRed,
            foregroundColor: AppColors.white,
            disabledBackgroundColor: const Color(0x80B0382A),
            disabledForegroundColor: const Color(0xB3FFFFFF),
            minimumSize: Size(0, compact ? 46 : 52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2),
          );
          final ButtonStyle reset = OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFE08A76),
            backgroundColor: const Color(0x10FFFFFF),
            side: const BorderSide(color: Color(0x66E08A76)),
            minimumSize: Size(0, compact ? 44 : 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            textStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          );

          return Stack(
            children: <Widget>[
              // 1) 封面：竖屏按宽度等比完整显示，宽屏则整张容纳，均不裁切。
              if (wide)
                Positioned.fill(
                  child: Image.asset(
                    _artAsset,
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                  ),
                )
              else
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: artHeight,
                  child: Image.asset(
                    _artAsset,
                    width: view.maxWidth,
                    height: artHeight,
                    // 容器比例已按原图计算，fill 既不形变也不裁切。
                    fit: BoxFit.fill,
                    alignment: Alignment.topCenter,
                  ),
                ),

              // 2) 上半部保留插画，下半部渐隐到墨色，形成可读的暗场。
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const <double>[0.0, 0.38, 0.58, 0.78, 1.0],
                        colors: const <Color>[
                          Color(0x0016130F),
                          Color(0x0016130F),
                          Color(0xB316130F),
                          Color(0xF516130F),
                          AppColors.ink,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3) 内容贴底排布，上方自然留给封面；小屏超高时仍可滚动。
              Positioned.fill(
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: SingleChildScrollView(
                        padding:
                            EdgeInsets.fromLTRB(24, 0, 24, bottomPad),
                        child: Container(
                          // 再叠一层自透明到墨色的过渡，内容区与插画柔和衔接。
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: <double>[0.0, 0.28],
                              colors: <Color>[
                                Color(0x0016130F),
                                Color(0xE616130F),
                              ],
                            ),
                          ),
                          padding: const EdgeInsets.only(top: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              // 封面自带「BATTLE SHIP / 海戰遊戲」美术字，
                              // 这里只做带底的题签；半透明墨色底把它与亮浪花分开。
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xA616130F),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Container(
                                        width: 28,
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: AppColors.sealRed,
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        '海 战 棋',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 6,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(height: compact ? 16 : 24),
                              Consumer<GameSession>(
                                builder: (BuildContext context,
                                    GameSession s, Widget? _) {
                                  final bool ready = s.bothFleetsReady;
                                  final bool inBattle =
                                      s.phase == Phase.battle;
                                  final bool finished =
                                      s.phase == Phase.finished;
                                  final String startLabel = finished
                                      ? '查看战果'
                                      : inBattle
                                          ? '继续对战'
                                          : '开始对战';
                                  // 对局已在内存中：直接回到对战页，绝不重新
                                  // beginBattle，否则会把射击记录清空。
                                  final VoidCallback? startAction =
                                      finished || inBattle
                                          ? () => _openBattle(context)
                                          : (ready
                                              ? () {
                                                  s.beginBattle();
                                                  _openBattle(context);
                                                }
                                              : null);
                                  final String? hint = finished
                                      ? '本局已结束 · 可再来一局或重置游戏'
                                      : inBattle
                                          ? '对局进行中 · 进度已保留'
                                          : (ready
                                              ? null
                                              : '双方各至少布置一艘舰后即可开战');

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      FilledButton(
                                        style: start,
                                        onPressed: startAction,
                                        child: Text(startLabel),
                                      ),
                                      if (hint != null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 8),
                                          child: Text(
                                            hint,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                                color: _textFaint,
                                                fontSize: 11),
                                          ),
                                        ),
                                      SizedBox(height: compact ? 8 : 12),
                                      for (final Side side in Side.values)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 8),
                                          child: OutlinedButton(
                                            style: glass,
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      PlacementPage(
                                                          side: side),
                                                ),
                                              );
                                            },
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: <Widget>[
                                                Text('${sideTitle(side)} 布阵'),
                                                const SizedBox(width: 8),
                                                _ProgressBadge(
                                                  placed: s
                                                      .board(side)
                                                      .ships
                                                      .length,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: OutlinedButton(
                                              style: glass,
                                              onPressed: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        const RulesPage(),
                                                  ),
                                                );
                                              },
                                              child: const Text('规则说明'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton(
                                              style: reset,
                                              onPressed: () =>
                                                  _confirmReset(context, s),
                                              child: const Text('重置游戏'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                              SizedBox(height: compact ? 12 : 18),
                              const Text(
                                '双人同设备 · 对战页不显示己方舰位',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: _textFaint, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static void _openBattle(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BattlePage()),
    );
  }

  /// 重置游戏：清空内存中的双方布局与整局进度，回到刚打开 App 的状态。
  /// 不做磁盘存档，退出 App 本来就是全新一局。
  Future<void> _confirmReset(
      BuildContext context, GameSession session) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dlg) => AlertDialog(
        title: const Text('重置游戏'),
        content: const Text(
            '将清空双方棋盘布局、对局进度与所有射击记录，\n'
            '回到刚打开软件时的状态。此操作不可撤销。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dlg).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.sealRed),
            onPressed: () => Navigator.of(dlg).pop(true),
            child: const Text('确认重置'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    session.resetGame();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已重置：双方布局与对局进度已清空'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}

/// 布阵进度小胶囊，替代原来挤在按钮文字里的 "已放 x/9"。
class _ProgressBadge extends StatelessWidget {
  const _ProgressBadge({required this.placed});

  final int placed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0x26FFFFFF),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        '$placed/${totalShipCount()}',
        style: const TextStyle(
            color: MenuPage._textSoft,
            fontSize: 11,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
