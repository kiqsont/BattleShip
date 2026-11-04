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

  /// 纸面竖直三段渐变，对应 Qt 版 paintPaper。
  static const LinearGradient paperGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFFFDFCF8), paper, Color(0xFFF6F2EA)],
  );
}
