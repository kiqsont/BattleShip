import 'package:flutter/material.dart';

import '../core/rules.dart';
import '../core/types.dart';
import '../theme/app_colors.dart';

/// 对应 Qt 版 RulesView。六个编号章节，编制表直接由 kFleet 派生。
class RulesPage extends StatelessWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('规则手册')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.paperGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '玩法说明',
                  style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w700),
                ),
                const Text(
                  '9 SHIPS · 100 CELLS',
                  style: TextStyle(
                      color: AppColors.muted, fontSize: 12, letterSpacing: 2),
                ),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 12),
                _section('01', '目标',
                    '双方各有一块 10×10 海域，轮流点击对方海域开火。先把对方 9 艘舰全部击沉的一方获胜。'),
                _section('02', '舰队编制',
                    '每方 9 艘舰、共占 20 格。改玩法只需要改 core/rules.dart 里的 kFleet，本页会自动跟着变。'),
                _fleetTable(),
                const SizedBox(height: 16),
                _section('03', '布置海域',
                    '先在下方选舰种，点方向按钮顺时针旋转，再点海域落子；点已放置的舰可以整艘移动，长按则整艘收回。越界或重叠会拒绝，不会留下半截船体。也可以点「随机布阵」快速开始。'),
                _section('04', '轮流进攻',
                    '只能点击对方海域。落空 → 该格标记为落空，立即换手，本回合累积的扫射次数清零；命中 → 该格露出舰型字母并继续进攻；击沉 → 整艘舰公开并继续进攻，同时获得 1 次「一同扫射」额度。'),
                _section('05', '一同扫射',
                    '每 1 次额度可以同时攻击 5 格，额度可累积、可一次用完。「- / +」选择的次数不能超过当前已累积的额度，超出时「瞄准」「开火」都不可用；点「瞄准」后次数会被锁定。依次点选 5×次数 个格子，再点「开火」。齐射 0 命中则额度清零并换手。一同扫射打过的每一格都统一盖成灰色圆圈，圆圈里的数字表示这一轮一共命中了几格（每一轮各自记录，互不覆盖）；看不出具体哪格命中、也不显示舰型，状态行 / 左竖列同步显示「击中 n」。'),
                _section('06', '版面图例',
                    '深色块 = 我方舰体；灰色 × = 落空；朱红圆角方块 + 白字 = 命中（B 战舰 / C 巡洋舰 / D 驱逐舰 / S 潜水艇）；灰色圆圈 + 数字 = 一同扫射打过的格子（数字 = 该轮命中格数，不显示命中位置 / 舰型）；朱红块 + 白字 = 已击沉（公开舰型）；朱红边框 = 已选中的齐射目标。'),
                const SizedBox(height: 12),
                const Center(
                  child: Text('— END —',
                      style: TextStyle(color: AppColors.muted, fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String no, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(no,
                  style: const TextStyle(
                      color: AppColors.paperDeep,
                      fontSize: 30,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 12),
              Text(title,
                  style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          Text(body,
              style: const TextStyle(
                  color: AppColors.inkSoft, fontSize: 14, height: 1.7)),
        ],
      ),
    );
  }

  Widget _fleetTable() {
    return Column(
      children: <Widget>[
        for (final FleetEntry e in kFleet)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 100,
                  child: Text('${shipTypeLetter(e.type)} · ${shipTypeName(e.type)}',
                      style: const TextStyle(color: AppColors.ink)),
                ),
                Text('长 ${lengthOf(e.type)} 格',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const Spacer(),
                Text('× ${e.count}',
                    style: const TextStyle(color: AppColors.ink, fontSize: 14)),
              ],
            ),
          ),
      ],
    );
  }
}
