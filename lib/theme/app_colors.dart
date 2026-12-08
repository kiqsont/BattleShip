/// 视觉常量的唯一来源，对应 Qt 版 src/ui/Theme.cpp。
/// 设计语言：黑白漫画素材，只保留墨 / 纸 / 朱红三色。
import 'package:flutter/material.dart';

class AppColors {
  static const Color ink = Color(0xFF16130F);
  static const Color inkSoft = Color(0xFF3F3932);
  static const Color muted = Color(0xFF8D857A);
  static const Color paper = Color(0xFFFAF8F2);
  static const Color paperDeep = Color(0xFFD8D1C2);
  static const Color sealRed = Color(0xFFB0382A);
  static const Color hairline = Color(0x2616130F);
  static const Color white = Color(0xFFFFFFFF);

  /// 条码格描边：55% 墨。比发丝线重，好让 6px 宽的小格在浅底上也看得出边界。
  static const Color pipLine = Color(0x8C16130F);

  /// 放大浮窗的卡片描边：32% 墨（比发丝线重一档，压得住 45% 墨遮罩）。
  static const Color overlayLine = Color(0x5216130F);

  /// 纸面竖直三段渐变，对应 Qt 版 paintPaper。
  static const LinearGradient paperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFFFDFCF8), paper, Color(0xFFF6F2EA)],
  );
}
