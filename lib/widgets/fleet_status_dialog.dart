/// 「对局情况」放大浮窗。对应桌面版 `src/ui/FleetStatusDialog.cpp`，移动端改成
/// 一张 340px 宽的纸面卡片，版式与条卡同源（[FleetStatusTable] 的 `roomy` 密度），
/// 只是把条码格从 6×12 放大到 7×14、汇总数字从 13 放大到 16。
///
/// 关闭路径：右下「关闭」按钮，或**轻点遮罩空白处**（`barrierDismissible` 直接给到）。
/// 浮窗纯只读：打开时取一次快照，关掉不会推进回合、不会清空选格、不会改任何对局状态。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/fleet_summary.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';
import 'fleet_status_card.dart';

/// 打开放大浮窗。数据由调用方（对战页）用 `summarizeFleet` 算好传进来，
/// 因此 widget 层不需要认识 GameSession。
Future<void> showFleetStatusDialog(
  BuildContext context, {
  required SideFleet player1,
  required SideFleet player2,
  required Side current,
}) {
  return showDialog<void>(
    context: context,
    // 轻点遮罩（棋盘周围那片墨色空白）即关闭，与桌面版「点遮罩空白处」一致。
    barrierDismissible: true,
    // 45% 墨遮罩，比系统默认的黑色半透明更贴合纸面风格。
    barrierColor: const Color(0x7316130F),
    builder: (BuildContext context) => FleetStatusDialog(
      player1: player1,
      player2: player2,
      current: current,
    ),
  );
}

class FleetStatusDialog extends StatelessWidget {
  const FleetStatusDialog({
    super.key,
    required this.player1,
    required this.player2,
    required this.current,
  });

  /// 设计稿宽度：390 屏上约占 87%，小屏按「屏宽 - 24」封顶，不贴边。
  static const double maxWidth = 340;

  final SideFleet player1;
  final SideFleet player2;
  final Side current;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double width = math.min(maxWidth, math.max(0.0, screen.width - 24));
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width,
          maxHeight: screen.height * 0.86,
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: Container(
            decoration: BoxDecoration(
              gradient: AppColors.paperGradient,
              borderRadius: BorderRadius.circular(8),
            ),
            // 描边走 foregroundDecoration：不占内容宽度，304px 的表格不会被挤掉 2px。
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.overlayLine),
            ),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            // 矮屏 / 超大字号时内容区自己滚，卡片不会被压出 overflow。
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              '对局情况',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'FLEET STATUS',
                              style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 2.2,
                                height: 1.0,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: FleetStatusLiveTag(side: current, fontSize: 9),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _Rule(),
                  const SizedBox(height: 2),
                  FleetStatusTable(
                    player1: player1,
                    player2: player2,
                    density: FleetStatusDensity.roomy,
                  ),
                  const SizedBox(height: 13),
                  const _Rule(),
                  const SizedBox(height: 11),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          '只读 · 不显示未命中格位',
                          style: TextStyle(
                            fontSize: 9,
                            height: 1.2,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      _CloseButton(
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: AppColors.hairline);
  }
}

/// 关闭按钮：64 × 30，纸底 + 发丝线，与对战页动作栏的小按钮同一套样式。
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 30,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(0, 30),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          side: const BorderSide(color: AppColors.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        child: const Text('关闭'),
      ),
    );
  }
}
