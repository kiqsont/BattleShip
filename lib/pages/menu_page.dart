import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/game_session.dart';
import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'battle_page.dart';
import 'placement_page.dart';
import 'rules_page.dart';

/// 对应 Qt 版 MenuPage。桌面版的「竖排 / 分栏两套版式」在手机上收敛为单列。
/// 小屏（如 320x480 模拟器）改走可滚动布局，避免 Column 底部溢出。
class MenuPage extends StatelessWidget {
  const MenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool compact = constraints.maxHeight < 620;
              final double imageHeight = compact ? 120 : 180;
              final double gap = compact ? 12 : 22;
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/images/StartBackground.png',
                        height: imageHeight,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    SizedBox(height: gap),
                    const Text(
                      '海 战 棋',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '9 SHIPS · 100 CELLS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          letterSpacing: 2),
                    ),
                    SizedBox(height: compact ? 14 : 26),
                    Consumer<GameSession>(
                      builder: (BuildContext context, GameSession s, Widget? _) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            FilledButton(
                              onPressed: s.bothFleetsReady
                                  ? () {
                                      s.beginBattle();
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => const BattlePage(),
                                        ),
                                      );
                                    }
                                  : null,
                              child: const Text('开始对战'),
                            ),
                            if (!s.bothFleetsReady)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  '双方各至少布置一艘舰后即可开战',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: AppColors.muted, fontSize: 12),
                                ),
                              ),
                            const SizedBox(height: 10),
                            for (final Side side in Side.values)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            PlacementPage(side: side),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    '${sideTitle(side)} 布阵 · 已放 '
                                    '${s.board(side).ships.length}/${totalShipCount()}',
                                  ),
                                ),
                              ),
                            OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const RulesPage(),
                                  ),
                                );
                              },
                              child: const Text('规则说明'),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      '双人同设备 · 轮流把手机递给对方',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
